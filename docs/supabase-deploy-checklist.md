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
