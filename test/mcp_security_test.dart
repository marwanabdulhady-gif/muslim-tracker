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
    expect(block, contains('scopes_supported: SCOPES'));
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
    // "client_secret_basic" appears once, as an advertised auth method name.
    expect('client_secret'.allMatches(source).length, 1);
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
}
