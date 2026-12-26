import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final source = File('supabase/functions/mcp/index.ts').readAsStringSync();
  // Pure logic (scopes, day shaping) lives beside the entry point.
  final logic = File('supabase/functions/mcp/logic.ts').readAsStringSync();

  test('the MCP coach call uses the edge function contract', () {
    expect(source, contains('action: "chat"'));
    expect(source, contains('messages: [{ role: "user", content: msg }]'));
    expect(source, contains('data?.data?.reply'));
    expect(source, contains('typeof replyText !== "string"'));
  });

  test('RFC 8414 discovery points at Supabase Auth with PKCE S256 and the existing scopes', () {
    final start = source.indexOf('function authorizationServerMetadata');
    final end = source.indexOf('function unauthorized', start);
    expect(start, greaterThan(-1));
    expect(end, greaterThan(start));
    final block = source.substring(start, end);
    // Issuer and endpoints are derived from the public project URL only.
    expect(block, contains(r'const issuer = `${base}/auth/v1`;'));
    expect(block, contains(r'authorization_endpoint: `${issuer}/oauth/authorize`'));
    expect(block, contains(r'token_endpoint: `${issuer}/oauth/token`'));
    expect(block, contains(r'registration_endpoint: `${issuer}/oauth/clients/register`'));
    expect(block, contains(r'jwks_uri: `${issuer}/.well-known/jwks.json`'));
    // Auth grants only standard identity scopes today; advertising custom
    // scopes it cannot issue would break the authorize step.
    expect(block, contains('scopes_supported: IDENTITY_SCOPES'));
    expect(source, contains('const IDENTITY_SCOPES = ["openid", "email", "profile", "phone"];'));
    expect(source, contains('const RESOURCE_SCOPES = ["email"];'));
    expect(block, contains(r'userinfo_endpoint: `${issuer}/oauth/userinfo`'));
    expect(block, contains('"client_secret_post"'));
    expect(block, contains('code_challenge_methods_supported: ["S256"]'));
    expect(block, contains('response_types_supported: ["code"]'));
    // Discovery must never leak a credential.
    expect(block, isNot(contains('SUPABASE_ANON_KEY')));
    expect(block, isNot(contains('SERVICE_ROLE')));
    expect(block, isNot(contains('getUser')));
    // The route is a plain unauthenticated GET, like RFC 9728 discovery.
    expect(source, contains('req.method === "GET" && new URL(req.url).pathname.endsWith("/.well-known/oauth-authorization-server")'));
  });

  test('discovery did not change the existing auth gate', () {
    // tools/call still requires a verified Supabase JWT, and the 401 still
    // points clients at the RFC 9728 protected-resource metadata.
    expect(source, contains('const user = await getUser(req);'));
    expect(source, contains('if (!user) return unauthorized(req, id);'));
    expect(source, contains('Bearer resource_metadata='));
    expect(source, contains('authorization_servers: [`\${base}/auth/v1`]'));
  });

  test('RFC 7591 registration is advertised on Auth, never handled here, and off by default', () {
    // Health/discovery names the same registration endpoint the RFC 8414
    // metadata advertises — one source of truth, on Supabase Auth.
    expect(source, contains('oauth_registration: authorizationServerMetadata(req).registration_endpoint'));
    // This function must never mint clients or touch client secrets:
    // registration is Auth's job, gated by its own enable flag + consent.
    // "client_secret_basic"/"client_secret_post" appear only as advertised
    // auth method names in the RFC 8414 mirror, never as handled values.
    expect('client_secret'.allMatches(source).length, 2);
    expect(source, isNot(contains('registration_access_token')));
    // The register path appears exactly once: the advertised Auth URL.
    expect('oauth/clients/register'.allMatches(source).length, 1);
    // Safe default in config: OAuth server + dynamic registration stay off
    // until a consent UI exists (anyone can register once it is on).
    final config = File('supabase/config.toml').readAsStringSync();
    expect(config, contains('[auth.oauth_server]'));
    expect(config, contains('enabled = false'));
    expect(config, contains('allow_dynamic_registration = false'));
    expect(config, contains('authorization_url_path = "/oauth/consent"'));
  });

  test('read tools query the real daily_entries schema (date + content)', () {
    // The table is (user_id, date text, content jsonb); there are no
    // day/prayer_status columns, so the old queries errored on every call.
    expect(source, isNot(contains('.eq("day"')));
    expect(source, isNot(contains('prayer_status')));
    expect(source, contains('.eq("date"'));
    expect(source, contains('select("date, content")'));
    // The synced content carries the private reflection; a summary must
    // never surface it (same rule as log_reflection).
    expect(source, isNot(contains('content.reflection')));
    expect(source, isNot(contains('.reflection')));
    expect(logic, isNot(contains('.reflection')));
  });

  test('advertised scopes are enforced per tool, not just announced', () {
    expect(logic, contains('TOOL_SCOPES'));
    expect(logic, contains('get_today_summary: "today:read"'));
    expect(logic, contains('get_expenses_summary: "expenses:read"'));
    expect(logic, contains('propose_expense: "expenses:propose"'));
    expect(logic, contains('propose_task: "tasks:propose"'));
    expect(logic, contains('propose_health: "health:propose"'));
    expect(logic, contains('ask_coach: "coach:chat"'));
    expect(source, contains('insufficient scope'));
  });

  test('tool errors never leak internal messages to the client', () {
    expect(source, isNot(contains(r'Tool error: ${')));
    expect(source, isNot(contains(r'Coach unavailable: ${')));
    expect(source, contains('console.error'));
  });

  test('a private reflection can never be acknowledged as a cloud write', () {
    final start = source.indexOf('case "log_reflection"');
    final end = source.indexOf('case "ask_coach"', start);
    expect(start, greaterThan(-1));
    expect(end, greaterThan(start));
    final block = source.substring(start, end);
    expect(block, contains('isError: true'));
    expect(block, isNot(contains('saved: true')));
    expect(block, isNot(contains('.from("coach_notes")')));
  });

  test('every tool has a scope and scoped tokens are confined to theirs', () {
    for (final entry in [
      'get_today_summary: "today:read"',
      'get_streak: "today:read"',
      'get_last7: "today:read"',
      'log_reflection: null',
      'get_expenses_summary: "expenses:read"',
      'propose_expense: "expenses:propose"',
      'propose_task: "tasks:propose"',
      'propose_health: "health:propose"',
      'get_access_log: "access:read"',
      'ask_coach: "coach:chat"',
    ]) {
      expect(source, contains(entry), reason: entry);
    }
    // Enforcement happens before the handler, as a 403 step-up challenge.
    expect(source, contains('if (!scopeAllows(user, tool))'));
    expect(source, contains('return forbiddenScope(req, id, TOOL_SCOPES[tool] as string);'));
    expect(source, contains('status: 403'));
    expect(source, contains(r'Bearer error="insufficient_scope", scope="${requiredScope}"'));
    // Strict mode fails closed once custom scopes can be granted.
    expect(source, contains('Deno.env.get("MCP_REQUIRE_TOOL_SCOPES") === "true"'));
    // A scoped token only lists tools it may call.
    expect(source, contains('TOOLS.filter((t) => scopeAllows(user, t.name))'));
  });

  test('token claims are checked and never taken from user-editable metadata', () {
    expect(source, contains('claims.iss !== issuer'));
    expect(source, contains('claims.sub !== data.user.id'));
    expect(source, contains('aud.includes("authenticated")'));
    expect(source, contains('claims.role !== "authenticated"'));
    // Authorization reads scope/client_id claims only.
    expect(source, isNot(contains('user_metadata.')));
    expect(source, isNot(contains('app_metadata.')));
    expect(source, contains('claims.client_id'));
  });

  test('initialize and tools/list require auth so clients start OAuth', () {
    final authGate = source.indexOf('const user = await getUser(req);');
    final initialize = source.indexOf('method === "initialize"');
    expect(authGate, greaterThan(-1));
    expect(initialize, greaterThan(authGate));
    // The 401 challenge asks only for the least scope Auth can grant.
    expect(source, contains(r'scope="${RESOURCE_SCOPES.join(" ")}"'));
  });

  test('errors and the access log never leak internals or caller input', () {
    expect(source, isNot(contains(r'Tool error: ${')));
    expect(source, isNot(contains(r'Coach unavailable: ${')));
    expect(source, isNot(contains(r'Unknown tool: ${')));
    expect(source, isNot(contains(r'Method not found: ${')));
    expect(source, contains('"Tool failed. Try again later."'));
    // Log rows carry an allow-listed tool name, outcome and reason only.
    expect(source, contains('TOOL_SCOPES[tool] !== undefined ? tool : "unknown"'));
    expect(source, contains('"insufficient_scope"'));
    expect(source, contains('insert({ user_id: user.id, tool: safeTool, ok })'));
    expect(source, isNot(contains('arguments:')));
  });
}
