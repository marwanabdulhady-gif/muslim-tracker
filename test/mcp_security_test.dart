import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final source = File('supabase/functions/mcp/index.ts').readAsStringSync();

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
