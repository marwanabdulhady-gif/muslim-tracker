-- Checks what a link to an AI assistant can and cannot read.
-- Run on a local database with the migrations applied; it rolls everything back:
--   psql -v ON_ERROR_STOP=1 -f supabase/tests/assistant_links_test.sql
begin;

create function pg_temp.be(p_role text, p_user uuid default null) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user)::text, true);
  perform set_config('role', p_role, true);
end $$;

-- Runs a statement that must fail; returns its message.
create function pg_temp.fails(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return 'NO ERROR';
exception when others then return sqlerrm;
end $$;

insert into auth.users (id) values
  ('00000000-0000-4000-8000-00000000000a'), ('00000000-0000-4000-8000-00000000000b');

insert into public.daily_entries (user_id, date, content, updated_at) values
  ('00000000-0000-4000-8000-00000000000a', '2026-12-20_adultMale_00000000-0000-4000-8000-00000000000a',
   '{"prayerStatus":{"fajr":{"fard":true,"onTime":true},"isha":{"fard":true}},"azkar":{"morning":true},"quranPages":4,
     "mainTask":"A-task","waterIntake":5,"reflection":"SECRET-reflection","childMood":"SECRET-mood",
     "familyTiesName":"SECRET-relative","selfCareProgress":7,"roleSpecificTasks":{"SECRET-role":true}}', '2026-12-20 20:00+00'),
  ('00000000-0000-4000-8000-00000000000a', '2026-12-20_adultFemale_00000000-0000-4000-8000-00000000000a',
   '{"mainTask":"older page"}', '2026-12-20 08:00+00'),
  ('00000000-0000-4000-8000-00000000000a', '2026-12-21_child_00000000-0000-4000-8000-00000000000a',
   '{"mainTask":"SECRET-child"}', now()),
  ('00000000-0000-4000-8000-00000000000b', '2026-12-20_adultFemale_00000000-0000-4000-8000-00000000000b',
   '{"mainTask":"SECRET-other-person"}', now());
insert into public.user_docs (user_id, key, content) values
  ('00000000-0000-4000-8000-00000000000a', 'expenses',
   '{"currency":"EGP","monthlyBudget":1000,"items":[
      {"day":"2026-12-01","amount":10.5,"category":"food","note":"SECRET-shop"},
      {"day":"2026-12-01","amount":20,"category":"food"},
      {"day":"2026-12-02","amount":5,"category":"transport"},
      {"day":"2026-11-30","amount":99,"category":"food"}]}'),
  ('00000000-0000-4000-8000-00000000000a', 'heart', '{"x":"SECRET-heart"}');

create temp table t (name text primary key, secret text);
grant all on t to authenticated, service_role;

select pg_temp.be('authenticated', '00000000-0000-4000-8000-00000000000a');
insert into t values
  ('all', public.create_assistant_link('Claude', array['worship', 'tasks', 'body', 'money'])),
  ('water', public.create_assistant_link('ChatGPT', array['body', 'body']));

do $$
begin
  assert (select count(*) from t where secret ~ '^[0-9a-f]{64}$') = 2, 'secret shape';
  assert (select parts from (select id, parts, label from public.assistant_links) x where label = 'ChatGPT') = array['body'], 'repeated part';
  assert pg_temp.fails('select token_hash from public.assistant_links') like 'permission denied%', 'hash readable';
  assert pg_temp.fails($q$update public.assistant_links set parts = array['money']$q$) like 'permission denied%', 'parts widened';
  assert pg_temp.fails($q$insert into public.assistant_links (user_id, label, token_hash, parts) values (auth.uid(), 'x', 'x', array['money'])$q$) like 'permission denied%', 'insert';
  assert pg_temp.fails($q$select public.create_assistant_link('x', array['heart'])$q$) like '%check constraint%', 'unknown part';
  assert pg_temp.fails($q$select public.create_assistant_link('x', array[]::text[])$q$) like '%check constraint%', 'no part';
  assert pg_temp.fails($q$select public.assistant_days('x', '2026-12-20', '2026-12-20')$q$) like 'permission denied%', 'app role reads by link';
  perform public.create_assistant_link(n::text, array['body']) from generate_series(1, 3) n;
  assert pg_temp.fails($q$select public.create_assistant_link('x', array['body'])$q$) = 'too many links', 'limit';
end $$;

-- The other account sees none of it, and can't close it.
select pg_temp.be('authenticated', '00000000-0000-4000-8000-00000000000b');
do $$
declare n int;
begin
  assert (select count(id) from public.assistant_links) = 0, 'other account sees links';
  delete from public.assistant_links where label = 'Claude';
  get diagnostics n = row_count;
  assert n = 0, 'other account closed a link';
end $$;

select pg_temp.be('anon');
do $$
begin
  assert pg_temp.fails('select id from public.assistant_links') like 'permission denied%', 'anon table';
  assert pg_temp.fails($q$select public.create_assistant_link('x', array['body'])$q$) like 'permission denied%', 'anon create';
  assert pg_temp.fails($q$select public.assistant_parts('x')$q$) like 'permission denied%', 'anon parts';
  assert pg_temp.fails($q$select public.assistant_use('x')$q$) like 'permission denied%', 'anon use';
  assert pg_temp.fails($q$select public.assistant_days('x', '2026-12-20', '2026-12-20')$q$) like 'permission denied%', 'anon days';
  assert pg_temp.fails($q$select public.assistant_spending('x', '2026-12-01')$q$) like 'permission denied%', 'anon spending';
end $$;

select pg_temp.be('service_role');
do $$
declare
  every text := (select secret from t where name = 'all');
  water text := (select secret from t where name = 'water');
  days jsonb;
  spent jsonb;
begin
  days := public.assistant_days(every, '2026-12-01', '2026-12-31');
  assert jsonb_array_length(days) = 1, 'one adult page a day, own account only';
  assert days -> 0 ->> 'main_task' = 'A-task', 'latest page wins';
  assert days -> 0 -> 'prayers_ticked' = '["fajr", "isha"]', 'prayers';
  assert days -> 0 -> 'prayers_on_time' = '["fajr"]', 'on time';
  assert days::text not like '%SECRET%', 'private field in days: ' || days::text;

  spent := public.assistant_spending(every, '2026-12-01');
  assert (spent ->> 'total')::numeric = 35.5 and (spent ->> 'entries')::int = 3, 'total: ' || spent::text;
  assert (spent -> 'by_category' ->> 'food')::numeric = 30.5 and spent ->> 'currency' = 'EGP', 'categories';
  assert spent::text not like '%SECRET%', 'private field in spending';

  -- A narrower link gets only its part.
  days := public.assistant_days(water, '2026-12-20', '2026-12-20');
  assert (select array_agg(k order by k) from jsonb_object_keys(days -> 0) k)
    = array['day', 'exercise', 'exercise_minutes', 'water_glasses'], 'narrow link: ' || days::text;
  assert pg_temp.fails(format('select public.assistant_spending(%L, %L)', water, '2026-12-01')) = 'part closed', 'money closed';
  assert pg_temp.fails(format('select public.assistant_days(%L, %L, %L)', every, '2026-01-01', '2026-12-31')) = 'bad range', 'range';
  assert pg_temp.fails($q$select public.assistant_days('nope', '2026-12-20', '2026-12-20')$q$) = 'link closed', 'wrong secret';
  assert public.assistant_parts('nope') is null, 'wrong secret parts';
end $$;

reset role;
update public.assistant_links set used_count = 300 where label = 'ChatGPT';
update public.assistant_links set expires_at = now() where label = '1';
do $$
begin
  assert pg_temp.fails(format('select public.assistant_days(%L, %L, %L)', (select secret from t where name = 'water'), '2026-12-20', '2026-12-20')) = 'too many reads today', 'daily limit';
end $$;

-- Closing a link works at once; an expired one makes room.
select pg_temp.be('authenticated', '00000000-0000-4000-8000-00000000000a');
do $$
begin
  perform public.create_assistant_link('room', array['body']);
  delete from public.assistant_links where label = 'Claude';
end $$;
select pg_temp.be('service_role');
do $$
begin
  assert public.assistant_parts((select secret from t where name = 'all')) is null, 'closed link still opens';
  assert pg_temp.fails(format('select public.assistant_days(%L, %L, %L)', (select secret from t where name = 'all'), '2026-12-20', '2026-12-20')) = 'link closed', 'closed link reads';
end $$;

rollback;
\echo assistant links: all checks passed
