-- Checks the circle invites: one person, one day, asking only, the keeper
-- decides, tries are limited, the old code is closed. Rolls everything back:
--   psql -v ON_ERROR_STOP=1 -f supabase/tests/circle_invites_test.sql
begin;

create function pg_temp.be(p_user uuid) returns void language plpgsql as $$
begin
  perform set_config('role', 'postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
create function pg_temp.fails(p_sql text) returns text language plpgsql as $$
begin execute p_sql; return 'NO ERROR'; exception when others then return sqlerrm; end $$;
create function pg_temp.check(ok boolean, what text) returns void language plpgsql as $$
begin if not ok then raise exception 'FAILED: %', what; end if; raise notice 'ok: %', what; end $$;
grant execute on function pg_temp.check(boolean, text), pg_temp.fails(text), pg_temp.be(uuid) to authenticated;

insert into auth.users (id) values
  ('00000000-0000-4000-8000-0000000000a1'), ('00000000-0000-4000-8000-0000000000b2'),
  ('00000000-0000-4000-8000-0000000000c3'), ('00000000-0000-4000-8000-0000000000d4');

-- a: keeper. b: invited. c: a stranger who guesses. d: a member who invites.
select pg_temp.be('00000000-0000-4000-8000-0000000000a1');
create temp table t (k text primary key, v text);
grant all on t to authenticated;
insert into t select 'fam', (public.create_family('بيت', 'أبو أحمد', '👨')).id::text;
insert into t select 'oldcode', code from public.families where id = (select v::uuid from t where k = 'fam');
insert into t values ('inv', public.make_circle_invite((select v::uuid from t where k = 'fam')));
select pg_temp.check((select v from t where k = 'inv') ~ '^[A-HJ-NP-Z2-9]{4}(-[A-HJ-NP-Z2-9]{4}){3}$', 'invite is 16 clear letters in four groups');
select pg_temp.check(public.make_circle_invite((select v::uuid from t where k = 'fam')) <> (select v from t where k = 'inv'), 'each invite is new');

-- the old way in is closed, with a line the old app understands
select pg_temp.be('00000000-0000-4000-8000-0000000000b2');
select pg_temp.check(pg_temp.fails($$select public.join_family((select v from t where k = 'oldcode'), 'x')$$) like 'family code not found%', 'old join_family is closed');
select pg_temp.check((public.ask_to_join_circle((select v from t where k = 'oldcode'), 'ب'))->>'status' = 'old_code', 'an old code says so');

-- a stranger can't make an invite or see the circle's invites
select pg_temp.be('00000000-0000-4000-8000-0000000000c3');
select pg_temp.check(pg_temp.fails($$select public.make_circle_invite((select v::uuid from t where k = 'fam'))$$) = 'not in this circle', 'outsider cannot invite');
select pg_temp.check(pg_temp.fails('select * from public.circle_invites') like 'permission denied%', 'invites table closed');
select pg_temp.check(pg_temp.fails('select * from public.circle_code_tries') like 'permission denied%', 'tries table closed');

-- b asks with the invite: not in yet, only asking (dashes and spaces don't matter)
select pg_temp.be('00000000-0000-4000-8000-0000000000b2');
select pg_temp.check((public.ask_to_join_circle(lower(replace((select v from t where k = 'inv'), '-', ' ')), 'أم أحمد', '🧕'))->>'status' = 'asked', 'invite asks to join');
select pg_temp.check(not exists (select 1 from public.family_members where user_id = '00000000-0000-4000-8000-0000000000b2'), 'asking does not join');
select pg_temp.check((select count(*) from public.circle_requests) = 1, 'asker sees own request');
select pg_temp.check((public.ask_to_join_circle((select v from t where k = 'inv'), 'أم أحمد'))->>'status' = 'asked', 'asker can ask again with the same invite');

-- the same invite is spent for anyone else
select pg_temp.be('00000000-0000-4000-8000-0000000000c3');
select pg_temp.check((public.ask_to_join_circle((select v from t where k = 'inv'), 'غريب'))->>'status' = 'not_found', 'a used invite reads as not found');
select pg_temp.check((select count(*) from public.circle_requests) = 0, 'stranger sees no requests');
select pg_temp.check(pg_temp.fails($$select public.answer_circle_request((select v::uuid from t where k = 'fam'), '00000000-0000-4000-8000-0000000000c3', true)$$) = 'only the keeper can answer', 'stranger cannot let himself in');

-- guessing stops after 8 misses an hour
do $$ begin for i in 1..7 loop perform public.ask_to_join_circle('ZZZZ-ZZZZ-ZZZZ-ZZZ' || i, 'غريب'); end loop; end $$;
select pg_temp.check((public.ask_to_join_circle('AAAA-BBBB-CCCC-DDDD', 'غريب'))->>'status' = 'too_many', 'guesser is stopped');

-- the keeper sees the request and says yes
select pg_temp.be('00000000-0000-4000-8000-0000000000a1');
select pg_temp.check((select count(*) from public.circle_requests) = 1, 'keeper sees the request');
select public.answer_circle_request((select v::uuid from t where k = 'fam'), '00000000-0000-4000-8000-0000000000b2', true);
select pg_temp.check(exists (select 1 from public.family_members where user_id = '00000000-0000-4000-8000-0000000000b2'), 'yes lets them in');

-- b is in: sees everyone, can invite, but isn't the keeper
select pg_temp.be('00000000-0000-4000-8000-0000000000b2');
select pg_temp.check((select count(*) from public.family_members) = 2, 'members see who is in');
insert into t values ('inv2', public.make_circle_invite((select v::uuid from t where k = 'fam')));
select pg_temp.be('00000000-0000-4000-8000-0000000000d4');
select pg_temp.check((public.ask_to_join_circle((select v from t where k = 'inv2'), 'د'))->>'status' = 'asked', 'a member''s invite works');
select pg_temp.be('00000000-0000-4000-8000-0000000000b2');
select pg_temp.check((select count(*) from public.circle_requests) = 0, 'a member who is not the keeper sees no requests');
select pg_temp.check(pg_temp.fails($$select public.answer_circle_request((select v::uuid from t where k = 'fam'), '00000000-0000-4000-8000-0000000000d4', true)$$) = 'only the keeper can answer', 'only the keeper answers');

-- the keeper says no, then takes b out
select pg_temp.be('00000000-0000-4000-8000-0000000000a1');
select public.answer_circle_request((select v::uuid from t where k = 'fam'), '00000000-0000-4000-8000-0000000000d4', false);
select pg_temp.check(not exists (select 1 from public.family_members where user_id = '00000000-0000-4000-8000-0000000000d4'), 'no keeps them out');
select pg_temp.check((select count(*) from public.circle_requests) = 0, 'no drops the request');
select public.remove_circle_member((select v::uuid from t where k = 'fam'), '00000000-0000-4000-8000-0000000000b2');
select pg_temp.check((select count(*) from public.family_members) = 1, 'keeper can take someone out');

-- an invite older than a day is dead
set local role postgres;
update public.circle_invites set expires_at = now() - interval '1 minute' where made_by in ('00000000-0000-4000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000b2');
select pg_temp.be('00000000-0000-4000-8000-0000000000d4');
select pg_temp.check((public.ask_to_join_circle((select v from t where k = 'inv2'), 'د'))->>'status' = 'not_found', 'an expired invite reads as not found');

-- whoever made the circle keeps it
set local role postgres;
select pg_temp.check(public.circle_keeper((select v::uuid from t where k = 'fam')) = '00000000-0000-4000-8000-0000000000a1', 'maker is the keeper');

rollback;
