-- psql -v ON_ERROR_STOP=1 -f supabase/tests/assistant_invites_test.sql on a throwaway local
-- database with the migrations applied. Every line should start with "ok".
begin;
\set ON_ERROR_STOP on
\pset format unaligned
\pset tuples_only on
insert into auth.users(id,email) values ('00000000-0000-0000-0000-00000000000a','a@x'),('00000000-0000-0000-0000-00000000000b','b@x');
insert into public.daily_entries(user_id,date,content) values ('00000000-0000-0000-0000-00000000000a', to_char(current_date,'YYYY-MM-DD')||'_adultMale_a','{"prayerStatus":{"fajr":{"fard":true}},"mainTask":"t","waterIntake":4,"reflection":"SECRET"}');
create table public.t(k text primary key, v jsonb); grant all on public.t to public;
create function public.ck(label text, ok boolean) returns text language sql as $$ select case when ok then 'ok   ' else 'FAIL ' end || label $$;
create function public.fails(q text, want text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then return sqlerrm like '%'||want||'%'; end $$;
grant execute on function public.ck(text,boolean), public.fails(text,text) to public;
set role authenticated; set request.jwt.claims='{"sub":"00000000-0000-0000-0000-00000000000a"}';
insert into t values('inv', create_assistant_invite('Muse', array['worship','tasks'], true));
select v->>'code' from t;
select ck('the person cannot read code or key hashes', fails('select code_hash from assistant_invites','permission denied'));
select ck('the app cannot trade a code', fails('select assistant_knock(''x'')','permission denied'));
select ck('cannot open before anyone knocked', fails(format('select open_assistant(%L,array[''worship''],true)', v->>'id'),'nobody')) from t where k='inv';
set request.jwt.claims='{"sub":"00000000-0000-0000-0000-00000000000a","client_id":"evil"}';
select ck('an assistant token cannot make a code', fails('select create_assistant_invite(''x'',array[''worship''],true)','not allowed'));
reset role; set role service_role;
select ck('wrong code gets nothing', assistant_knock('0000-0000-0000') is null);
select ck('empty code gets nothing', assistant_knock('') is null and assistant_knock(null) is null);
insert into t select 'key', assistant_knock(lower(replace(v->>'code','-',' '))) from t where k='inv';
select ck('code works typed in small letters and spaces', (v->>'key') ~ '^wanas_[0-9a-f]{64}$' and (v->>'number')::int between 10 and 99) from t where k='key';
select ck('the same code again gets nothing', assistant_knock(v->>'code') is null) from t where k='inv';
select ck('the key opens nothing before the tap', assistant_key_who(v->>'key')='{"state":"waiting"}') from t where k='key';
reset role; set role authenticated; set request.jwt.claims='{"sub":"00000000-0000-0000-0000-00000000000b"}';
select ck('someone else cannot see it', (select count(*) from assistant_invites)=0);
select ck('someone else cannot open it', fails(format('select open_assistant(%L,array[''worship''],true)', v->>'id'),'nobody')) from t where k='inv';
set request.jwt.claims='{"sub":"00000000-0000-0000-0000-00000000000a"}';
select open_assistant((v->>'id')::uuid, array['worship','tasks'], true) from t where k='inv';
select ck('it shows in today''s list of assistants', (select count(*) from assistant_grants where name='Muse')=1);
reset role; set role service_role;
insert into t select 'who', assistant_key_who(v->>'key') from t where k='key';
select ck('after the tap the key is open', v->>'state'='open') from t where k='who';
insert into t select 'days', assistant_days_grant((v->>'user')::uuid, v->>'client', current_date-1, current_date) from t where k='who';
select ck('reads the ticked parts only, by the existing function', v::text like '%fajr%' and v::text not like '%water%' and v::text not like '%SECRET%') from t where k='days';
select ck('sends by the existing function', assistant_send((v->>'user')::uuid, v->>'client', jsonb_build_array(jsonb_build_object('key','1','kind','prayer','day',current_date,'prayer','fajr')))::text like '%received%') from t where k='who';
select ck('money stays shut', fails(format('select assistant_spending_grant(%L,%L,current_date)', v->>'user', v->>'client'),'part closed')) from t where k='who';
reset role; set role authenticated;
delete from assistant_grants where name='Muse';
reset role; set role service_role;
select ck('closing stops the key at once', assistant_key_who(v->>'key')='{"state":"closed"}') from t where k='key';
reset role; set role authenticated;
select open_assistant((v->>'id')::uuid, array['worship'], false) from t where k='inv';
reset role; set role service_role;
select ck('brought back within ten minutes', assistant_key_who(v->>'key')->>'state'='open') from t where k='key';
reset role; delete from assistant_grants; update assistant_invites set closed_at=now()-interval '11 minutes';
set role authenticated;
select ck('not after ten minutes', fails(format('select open_assistant(%L,array[''worship''],true)', v->>'id'),'nobody')) from t where k='inv';
insert into t values('late', create_assistant_invite('X', array['body'], false)), ('box', create_assistant_invite('Box', array['money'], false));
reset role; update assistant_invites set code_until=now()-interval '1 second' where name='X'; set role service_role;
select ck('a late code gets nothing', assistant_knock(v->>'code') is null) from t where k='late';
reset role; set role authenticated;
insert into t select 'boxkey', to_jsonb(assistant_key_for((v->>'id')::uuid)) from t where k='box';
reset role; set role service_role;
select ck('key for a safe box is open', assistant_key_who(v#>>'{}')->>'state'='open') from t where k='boxkey';
select ck('and its code is burnt', assistant_knock(v->>'code') is null) from t where k='box';
reset role; update assistant_grants set created_at=now()-interval '91 days'; set role service_role;
select ck('unused for 90 days closes by itself', assistant_key_who(v#>>'{}')->>'state'='closed') from t where k='boxkey';
reset role; delete from auth.users where email='a@x';
select ck('deleting the account leaves nothing', (select count(*) from assistant_invites)+(select count(*) from assistant_grants)=0);

rollback;
