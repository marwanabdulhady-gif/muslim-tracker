# Supabase deploy checklist — MCP + access log

Per supabase_agent_skills: verify against current Supabase docs/changelog
before deploying; RLS and GRANT are separate; test RLS with a real user
before production. Static audit lives in
`test/supabase_rls_audit_test.dart` (every table RLS-enabled, no anon
policies/grants, DEFINER pins search_path, no user_metadata authz).

## Before deploy
- [ ] `supabase db push` migrations incl. `20261225120000_mcp_access_log.sql`
- [ ] Deploy `supabase/functions/mcp` (OAuth discovery metadata + tools)
- [ ] Confirm no service_role/secret key in client code or function env leaks

## OAuth 2.1 + RFC 7591 dynamic registration (one-tap MCP connect)
State in code (2026-12-25): RFC 9728 + RFC 8414 discovery advertised by the
MCP function, `registration_endpoint` = `$SUPABASE_URL/auth/v1/oauth/clients/register`
(Supabase Auth — the function never mints clients or handles secrets), and
`supabase/config.toml` pins `[auth.oauth_server] enabled = false`,
`allow_dynamic_registration = false` as the explicit safe default.
**Nothing is enabled or deployed by that.** Enable only in this order:
- [ ] Build the consent UI at Site URL + `/oauth/consent`: authenticate,
      `getAuthorizationDetails(authorization_id)`, show client + redirect
      URI + scopes, `approveAuthorization` / `denyAuthorization`
- [ ] Verify the scopes the MCP metadata advertises (`today:read` …) are
      accepted by Supabase Auth for a dynamically registered client; if
      Auth only accepts its own scopes (e.g. `openid email profile`),
      align the metadata before enabling — **not yet verified live**
- [ ] Flip `enabled` + `allow_dynamic_registration` (dashboard
      Authentication → OAuth Server, or config push). Warning from
      Supabase's docs: with dynamic registration on, anyone who can reach
      the project can register a client; registration alone grants no
      data — consent + RLS gate every tool call
- [ ] Real connect test with an MCP client: DCR register (public client,
      `token_endpoint_auth_method: none`) → authorize with PKCE S256 →
      token → `tools/call` → row in `mcp_access_log`; wrong redirect URI
      must be rejected
- [ ] If one-tap connect is abandoned, turn dynamic registration back off

## Verification queries (run in SQL editor, expect 0 rows / true)
```sql
-- tables in public without RLS
select relname from pg_class
where relnamespace = 'public'::regnamespace and relkind = 'r'
  and not relrowsecurity;
-- policies open to anon/public
select policyname, tablename, roles from pg_policies
where 'anon' = any(roles) or 'public' = any(roles);
-- access log shape: tool + ok only, no arguments/content columns
select column_name from information_schema.columns
where table_schema = 'public' and table_name = 'mcp_access_log';
```

## Real-user RLS test (two accounts)
- [ ] User A calls an MCP tool → one row in mcp_access_log for A
- [ ] User B selects mcp_access_log → sees only B's rows, never A's
- [ ] User B deletes A's row by id → 0 rows affected
- [ ] Anon key selects mcp_access_log → permission denied / 0 rows
- [ ] propose_* tools return confirmation links and write nothing
