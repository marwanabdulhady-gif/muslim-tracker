-- Checks the signed-in assistants: what a grant opens, what sending does, and
-- that an assistant's own token opens nothing else.
-- Run on a local database with the migrations applied; it rolls everything back:
--   psql -v ON_ERROR_STOP=1 -f supabase/tests/assistant_sign_in_test.sql
begin;

create function pg_temp.be(p_role text, p_user uuid default null, p_client text default null) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'client_id', p_client)::text, true);
  perform set_config('role', p_role, true);
end $$;

create function pg_temp.fails(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return 'NO ERROR';
exception when others then return sqlerrm;
end $$;

create function pg_temp.check(ok boolean, what text) returns void language plpgsql as $$
begin
  if not coalesce(ok, false) then raise exception 'FAILED: %', what; end if;
end $$;

insert into auth.users (id) values
  ('00000000-0000-4000-8000-00000000000a'), ('00000000-0000-4000-8000-00000000000b');
insert into public.daily_entries (user_id, date, content, updated_at) values
  ('00000000-0000-4000-8000-00000000000a', to_char(current_date, 'YYYY-MM-DD') || '_adultMale_a',
   '{"prayerStatus":{"fajr":{"fard":true}},"mainTask":"A-task","reflection":"SECRET-reflection","waterIntake":3}', now()),
  ('00000000-0000-4000-8000-00000000000b', to_char(current_date, 'YYYY-MM-DD') || '_adultMale_b',
   '{"mainTask":"SECRET-other-person"}', now());

-- the token hook: an assistant's token gets the role with no privileges
select pg_temp.check(public.oauth_token_role('{"client_id":"c1","claims":{"role":"authenticated","sub":"x"}}') -> 'claims' ->> 'role' = 'mcp_client', 'hook gives assistants mcp_client');
select pg_temp.check(public.oauth_token_role('{"claims":{"role":"authenticated","sub":"x"}}') -> 'claims' ->> 'role' = 'authenticated', 'hook leaves the app alone');
select pg_temp.check(public.oauth_token_role('{"claims":{"role":"authenticated","client_id":"c1"}}') -> 'claims' ->> 'role' = 'mcp_client', 'hook reads client_id in the claims too');

-- connecting: the person, signed in, grants; an assistant's token can't
select pg_temp.be('authenticated', '00000000-0000-4000-8000-00000000000a');
select public.grant_assistant('claude-1', 'Claude', array['worship', 'tasks', 'nonsense'], true);
select pg_temp.check((select parts from public.assistant_grants where client_id = 'claude-1') = array['tasks', 'worship'], 'only known parts are kept');
select pg_temp.be('authenticated', '00000000-0000-4000-8000-00000000000a', 'claude-1');
select pg_temp.check(pg_temp.fails($$select public.grant_assistant('claude-1', 'x', array['money'], true)$$) like '%not allowed%', 'an assistant cannot widen itself');

-- an assistant's token reads no table
select pg_temp.check(not exists (
  select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and has_function_privilege('mcp_client', p.oid, 'execute')
), 'mcp_client runs no function');
select pg_temp.check(not exists (
  select 1 from pg_tables where schemaname = 'public' and has_table_privilege('mcp_client', schemaname || '.' || tablename, 'select')
), 'mcp_client reads no table at all');
select pg_temp.be('mcp_client', '00000000-0000-4000-8000-00000000000a', 'claude-1');
select pg_temp.check(pg_temp.fails('select * from public.daily_entries') like '%permission denied%', 'mcp_client reads no day');
select pg_temp.check(pg_temp.fails('select * from public.assistant_inbox') like '%permission denied%', 'mcp_client reads no inbox');
reset role;

-- reading through the grant: own days only, only open fields
select pg_temp.be('service_role');
select pg_temp.check(public.assistant_days_grant('00000000-0000-4000-8000-00000000000a', 'claude-1', current_date - 1, current_date)::text not like '%SECRET%', 'no secret leaves');
select pg_temp.check(public.assistant_days_grant('00000000-0000-4000-8000-00000000000a', 'claude-1', current_date - 1, current_date)::text like '%A-task%', 'tasks are read');
select pg_temp.check(public.assistant_days_grant('00000000-0000-4000-8000-00000000000a', 'claude-1', current_date - 1, current_date)::text not like '%water%', 'body is closed');
select pg_temp.check(pg_temp.fails($$select public.assistant_spending_grant('00000000-0000-4000-8000-00000000000a', 'claude-1', current_date)$$) like '%part closed%', 'money is closed');
select pg_temp.check(pg_temp.fails($$select public.assistant_days_grant('00000000-0000-4000-8000-00000000000b', 'claude-1', current_date, current_date)$$) like '%not connected%', 'another person stays closed');
select pg_temp.check((select count(*) from public.assistant_reads where user_id = '00000000-0000-4000-8000-00000000000a') = 3, 'each read is in the log');

-- sending: each item answers for itself
create temp table sent as select public.assistant_send('00000000-0000-4000-8000-00000000000a', 'claude-1', jsonb_build_array(
  jsonb_build_object('key', 'k1', 'kind', 'prayer', 'day', current_date, 'prayer', 'asr', 'said', 'prayed asr'),
  jsonb_build_object('key', 'k2', 'kind', 'task_done', 'day', current_date, 'text', 'A-task'),
  jsonb_build_object('key', 'k3', 'kind', 'water', 'day', current_date, 'glasses', 2),
  jsonb_build_object('key', 'k4', 'kind', 'launch', 'day', current_date),
  jsonb_build_object('key', 'k5', 'kind', 'note', 'day', '2020-01-01', 'text', 'old'),
  jsonb_build_object('kind', 'note', 'day', current_date, 'text', 'no key')
)) as r;
select pg_temp.check((select r -> 0 ->> 'status' from sent) = 'received', 'a prayer is received');
select pg_temp.check((select r -> 1 ->> 'status' from sent) = 'received', 'a task is received');
select pg_temp.check((select r -> 2 ->> 'why' from sent) like '%did not open%', 'body stays closed for sending');
select pg_temp.check((select r -> 3 ->> 'why' from sent) = 'unknown kind', 'unknown kinds are refused');
select pg_temp.check((select r -> 4 ->> 'why' from sent) like '%last week%', 'old days are refused');
select pg_temp.check((select r -> 5 ->> 'status' from sent) = 'refused', 'no key, no item');
select pg_temp.check((public.assistant_send('00000000-0000-4000-8000-00000000000a', 'claude-1', ('[{"key":"k1","kind":"prayer","day":"' || current_date || '","prayer":"asr"}]')::jsonb) -> 0 ->> 'status') = 'already', 'the same key is kept once');
select pg_temp.check((select count(*) from public.assistant_inbox) = 2, 'two items wait');
select pg_temp.check((select item ->> 'prayer' from public.assistant_inbox where item_key = 'k1') = 'asr', 'the item keeps its fields');
select pg_temp.check((select source from public.assistant_inbox where item_key = 'k1') = 'Claude', 'the item says who sent it');
reset role;

-- the inbox is the person's own; only its status can change
select pg_temp.be('authenticated', '00000000-0000-4000-8000-00000000000b');
select pg_temp.check((select count(*) from public.assistant_inbox) = 0, 'another person sees none');
select pg_temp.be('authenticated', '00000000-0000-4000-8000-00000000000a');
select pg_temp.check((select count(*) from public.assistant_inbox) = 2, 'the person sees theirs');
update public.assistant_inbox set status = 'applied' where item_key = 'k2';
select pg_temp.check((select status from public.assistant_inbox where item_key = 'k2') = 'applied', 'the phone marks it applied');
select pg_temp.check(pg_temp.fails($$update public.assistant_inbox set kind = 'note' where item_key = 'k1'$$) like '%permission denied%', 'nothing else can change');
-- taking the assistant back
delete from public.assistant_grants where client_id = 'claude-1';
reset role;
select pg_temp.be('service_role');
select pg_temp.check(pg_temp.fails($$select public.assistant_send('00000000-0000-4000-8000-00000000000a', 'claude-1', '[{"key":"k9","kind":"note","day":"2026-12-28"}]')$$) like '%not connected%', 'a removed assistant sends nothing');
reset role;

\echo 'assistant sign-in: all checks passed'
rollback;
