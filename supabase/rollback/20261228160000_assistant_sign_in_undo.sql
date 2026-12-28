-- Takes stage 1 of the assistants back out. Only what 20261228160000 added; nothing else is touched.
-- First switch off the access token hook in Authentication > Hooks, or sign-ins will fail.
drop function if exists public.assistant_send(uuid, text, jsonb);
drop function if exists public.assistant_spending_grant(uuid, text, date);
drop function if exists public.assistant_days_grant(uuid, text, date, date);
drop function if exists public.assistant_grant_parts(uuid, text);
drop function if exists public.assistant_grant_use(uuid, text, text);
drop function if exists public.assistant_spending_of(uuid, date);
drop function if exists public.assistant_days_of(uuid, text[], date, date);
drop function if exists public.grant_assistant(text, text, text[], boolean);
drop function if exists public.oauth_token_role(jsonb);
drop table if exists public.assistant_inbox;
drop table if exists public.assistant_reads;
drop table if exists public.assistant_grants;
revoke mcp_client from authenticator;
drop role if exists mcp_client;
