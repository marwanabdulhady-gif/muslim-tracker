-- Checks the halaqa's flags: only those who chose one, only on your page,
-- no names, hidden again with no flag, the old call still works. Rolls back:
--   psql -v ON_ERROR_STOP=1 -f supabase/tests/halaqa_flags_test.sql
begin;
create function pg_temp.be(p_user uuid) returns void language plpgsql as $$
begin
  perform set_config('role', 'postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
create function pg_temp.check(ok boolean, what text) returns void language plpgsql as $$
begin if not ok then raise exception 'FAILED: %', what; end if; raise notice 'ok: %', what; end $$;
create function pg_temp.fails(p_sql text) returns text language plpgsql as $$
begin execute p_sql; return 'NO ERROR'; exception when others then return sqlerrm; end $$;
grant execute on function pg_temp.check(boolean, text), pg_temp.be(uuid), pg_temp.fails(text) to authenticated;

insert into auth.users (id) values
  ('00000000-0000-4000-8000-0000000000e1'), ('00000000-0000-4000-8000-0000000000e2'),
  ('00000000-0000-4000-8000-0000000000e3'), ('00000000-0000-4000-8000-0000000000e4');

select pg_temp.be('00000000-0000-4000-8000-0000000000e1'); select * from public.halaqa_here(293, 'eg');
select pg_temp.be('00000000-0000-4000-8000-0000000000e2'); select * from public.halaqa_here(293, 'SA');
select pg_temp.be('00000000-0000-4000-8000-0000000000e3'); select * from public.halaqa_here(293, null);
select pg_temp.be('00000000-0000-4000-8000-0000000000e4'); select * from public.halaqa_here(10, 'ID');

select pg_temp.be('00000000-0000-4000-8000-0000000000e3');
select pg_temp.check((select here from public.halaqa_here(293, null)) = 2, 'two others on the page');
select pg_temp.check((select countries from public.halaqa_here(293, null)) @> array['EG', 'SA'] and cardinality((select countries from public.halaqa_here(293, null))) = 2, 'only the flags that were chosen, lowercase made upper');
select pg_temp.check(not ((select countries from public.halaqa_here(293, null)) @> array['ID']), 'a flag on another page is not shown');
select pg_temp.check((select everywhere from public.halaqa_here(293, null)) = 3, 'everywhere still counts everyone');

select pg_temp.be('00000000-0000-4000-8000-0000000000e1');
select pg_temp.check(not ((select countries from public.halaqa_here(293, 'EGY')) @> array['EG']), 'a bad code shows nothing of mine');
select pg_temp.check((select countries from public.halaqa_here(293, null)) = array['SA'], 'you never see your own flag back');
select pg_temp.be('00000000-0000-4000-8000-0000000000e3');
select pg_temp.check((select countries from public.halaqa_here(293, null)) = array['SA'], 'hiding the flag takes it away');

select pg_temp.be('00000000-0000-4000-8000-0000000000e2');
select pg_temp.check((select here from public.halaqa_here(293)) = 2, 'the old call still works');
select pg_temp.be('00000000-0000-4000-8000-0000000000e3');
select pg_temp.check((select countries from public.halaqa_here(293, null)) = array['SA'], 'the old call keeps the flag chosen before');

select pg_temp.check(pg_temp.fails('select * from public.halaqa_seen') like 'permission denied%', 'nobody reads the table itself');
select public.halaqa_here(0, null);
select pg_temp.check((select count(*) from public.halaqa_here(0, null)) = 1, 'leaving works');
rollback;
