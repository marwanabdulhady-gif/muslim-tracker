-- What a stranger, a member, a removed member and a held person can read, guess
-- or change, on a throwaway local database. Rolls everything back.
\set QUIET on
begin;
create function pg_temp.be(p uuid) returns void language plpgsql as $$
begin
  perform set_config('role', 'postgres', true);
  perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
create function pg_temp.says(q text) returns text language plpgsql as $$
declare r text; n int; begin execute q into r; get diagnostics n = row_count; return coalesce(r, n || ' rows'); exception when others then return 'NO: ' || sqlerrm; end $$;
create function pg_temp.does(q text) returns text language plpgsql as $$
declare n int; begin execute q; get diagnostics n = row_count; return n || ' rows'; exception when others then return 'NO: ' || sqlerrm; end $$;
create function pg_temp.ok(b boolean, what text) returns void language plpgsql as $$
begin if b is not true then raise exception 'FAILED: %', what; end if; raise notice 'ok: %', what; end $$;
grant execute on all functions in schema pg_temp to authenticated, anon;
\set k '''00000000-0000-4000-8000-00000000000a'''
\set m '''00000000-0000-4000-8000-00000000000b'''
\set s '''00000000-0000-4000-8000-00000000000c'''
\set x '''00000000-0000-4000-8000-00000000000d'''
\set y '''00000000-0000-4000-8000-00000000000e'''
\set w '''00000000-0000-4000-8000-0000000000aa'''
insert into auth.users (id) select unnest(array[:k, :m, :s, :x, :y, :w]::uuid[]);
insert into auth.users (id) select ('00000000-0000-4000-8000-0000000001' || lpad(i::text, 2, '0'))::uuid from generate_series(1, 20) i;

-- ------------------------------------------------ the family, by link
select pg_temp.be(:k);
select (public.create_circle('Home', 'Keeper', '🧔', 'family')).id as f \gset
select public.make_circle_invite(:'f') as c1 \gset
select pg_temp.be(:m);
select pg_temp.ok(public.peek_circle_invite(:'c1') @> '{"status":"open","name":"Home","by":"Keeper","kind":"family"}', 'the invited person sees who waits behind the door');
select pg_temp.ok((select count(*) = 0 from public.family_members) and (select count(*) = 0 from public.families), 'and nothing else of the circle');
select pg_temp.ok(public.ask_to_join_circle(:'c1', 'Member') ->> 'status' = 'asked', 'knocks');
select pg_temp.ok(public.peek_circle_invite(:'c1') ->> 'status' = 'waiting', 'the same link then says they are waiting');
select pg_temp.ok(pg_temp.does(format('select public.answer_circle_request(%L, %L, true)', :'f', :m)) = 'NO: only the keeper can answer', 'cannot open the door for themselves');
select pg_temp.be(:s);
select pg_temp.ok(public.peek_circle_invite(:'c1') = '{"status":"not_found"}' and public.ask_to_join_circle(:'c1', 'S') = '{"status":"not_found"}', 'a used invite tells a stranger nothing');
select pg_temp.ok(pg_temp.says(format('select public.make_circle_link(%L, true)', :'f')) = 'NO: not in this circle', 'a stranger makes no link');
select pg_temp.ok(pg_temp.says(format('select public.close_circle_links(%L)', :'f')) = '0', 'nor closes one');
select pg_temp.ok(pg_temp.does(format('select public.keep_out_of_circle(%L, %L)', :'f', :m)) like 'NO: only the keeper%', 'nor keeps anyone out');
select pg_temp.be(:k);
select pg_temp.ok((select count(*) = 1 and bool_and(invited_by = :k) from public.circle_requests), 'the keeper sees who knocks and whose link it was');
select public.answer_circle_request(:'f', :m, true);

-- only what the page promises
insert into public.family_status (family_id, user_id, day, percent, fard, quran_pages, mood) values (:'f', :k, current_date, 40, 3, 7, '😔');
select pg_temp.be(:m);
select pg_temp.ok((select percent = 40 and fard = 3 and quran_pages = 0 and mood is null from public.family_status where user_id = :k), 'today: percent and prayers; an old app''s mood and pages are dropped');
select pg_temp.be(:k);
update public.family_status set mood = '😔', quran_pages = 4 where user_id = :k;
insert into public.family_status (family_id, user_id, day, percent) values (:'f', :k, current_date - 5, 90);
select pg_temp.ok((select count(*) = 2 from public.family_status), 'I still read my own days');
select pg_temp.be(:m);
select pg_temp.ok((select count(*) = 1 and bool_and(mood is null and quran_pages = 0) from public.family_status), 'a member reads no old day, and no mood by changing it later');
select pg_temp.be(:k);
insert into public.family_status (family_id, user_id, day, percent) values (:'f', :k, current_date - 30, 1);
insert into public.family_status (family_id, user_id, day, percent) values (:'f', :k, current_date + 1, 1);
select pg_temp.ok((select count(*) = 3 from public.family_status), 'days older than a week are let go');

-- a member's link, and a member who is taken out
select pg_temp.be(:m);
select public.make_circle_invite(:'f') as c2 \gset
select pg_temp.ok(pg_temp.does(format('select public.answer_circle_request(%L, %L, true)', :'f', :s)) = 'NO: only the keeper can answer', 'a member invites but does not open');
select pg_temp.be(:k);
select public.remove_circle_member(:'f', :m);
select pg_temp.be(:s);
select pg_temp.ok(public.peek_circle_invite(:'c2') ->> 'status' = 'not_found', 'the invites of someone taken out stop');
select pg_temp.be(:m);
select pg_temp.ok((select count(*) = 0 from public.family_members) and (select count(*) = 0 from public.family_status) and (select count(*) = 0 from public.families), 'taken out: sees nothing at once');
select pg_temp.be(:k);
select public.make_circle_link(:'f', true) ->> 'code' as g1 \gset
select pg_temp.be(:m);
select pg_temp.ok(public.ask_to_join_circle(:'g1', 'Member') ->> 'status' = 'asked', 'taken out: may knock again with a new link');
select pg_temp.be(:k);
select public.keep_out_of_circle(:'f', :m);
select pg_temp.ok((select count(*) = 1 and bool_and(display_name = 'Member') from public.circle_blocks), 'the keeper sees who is kept out');
select public.make_circle_invite(:'f') as c3 \gset
select pg_temp.be(:m);
select pg_temp.ok(public.peek_circle_invite(:'g1') = '{"status":"not_found"}' and public.ask_to_join_circle(:'c3', 'Other name') = '{"status":"not_found"}', 'kept out: no link opens it, whatever the name, and nothing says why');
select pg_temp.ok((select count(*) = 0 from public.circle_blocks) and pg_temp.does('delete from public.circle_blocks') = '0 rows', 'kept out: cannot see or lift it');
select pg_temp.be(:k);
delete from public.circle_blocks where user_id = :m;
select pg_temp.be(:m);
select pg_temp.ok(public.peek_circle_invite(:'c3') ->> 'status' = 'open', 'the keeper can let them back');

-- the group link: ten places, each one opened for by name
do $$ declare i int; r jsonb; c text := (select current_setting('t.c', true)); begin end $$;
select set_config('t.g', :'g1', true);
do $$ declare i int; r text; n int := 0; begin
  for i in 1..11 loop
    perform pg_temp.be(('00000000-0000-4000-8000-0000000001' || lpad(i::text, 2, '0'))::uuid);
    r := public.ask_to_join_circle(current_setting('t.g'), 'P' || i) ->> 'status';
    if r = 'asked' then n := n + 1; end if;
  end loop;
  perform pg_temp.ok(n = 9 and r = 'not_found', 'the group link asks for ten people and no more (one place went to the one kept out)');
  perform pg_temp.be('00000000-0000-4000-8000-000000000101');
  perform pg_temp.ok(public.ask_to_join_circle(current_setting('t.g'), 'P1') ->> 'status' = 'asked', 'and the same person again takes no second place');
  perform pg_temp.ok((select count(*) = 0 from public.family_members), 'asking shows nobody');
end $$;
select pg_temp.be(:k);
select pg_temp.ok(public.close_circle_links(:'f') >= 1, 'the keeper closes the open links');
select pg_temp.be(:y);
select pg_temp.ok(public.peek_circle_invite(:'c3') ->> 'status' = 'not_found', 'and a closed link is nothing');

-- a used invite stays used when its user deletes the account
select pg_temp.be(:k);
select public.make_circle_invite(:'f') as c4 \gset
select pg_temp.be('00000000-0000-4000-8000-000000000120');
select public.ask_to_join_circle(:'c4', 'Gone');
select public.delete_my_account();
select pg_temp.be(:s);
select pg_temp.ok(public.ask_to_join_circle(:'c4', 'S') ->> 'status' = 'not_found', 'an invite used by a deleted account stays used');

-- guessing
do $$ declare i int; r text; a text := ''; begin
  perform pg_temp.be('00000000-0000-4000-8000-000000000119');
  for i in 1..9 loop
    r := case when i % 2 = 0 then public.peek_circle_invite('AAAA-AAAA-AAAA-AAA' || i) else public.ask_to_join_circle('AAAA-AAAA-AAAA-AAA' || i, 'G') end ->> 'status';
    a := a || r || ' ';
  end loop;
  perform pg_temp.ok(a = repeat('not_found ', 8) || 'too_many ', 'looking and asking share eight wrong tries an hour');
end $$;
select pg_temp.ok(pg_temp.does('select * from public.circle_invites') like 'NO: permission denied%' and pg_temp.does('select * from public.circle_invite_uses') like 'NO: permission denied%' and pg_temp.does('select * from public.circle_code_tries') like 'NO: permission denied%', 'invites, their uses and the tries are closed tables');

-- ------------------------------------------------ حارتنا
select pg_temp.be(:k);
select pg_temp.ok(public.hara_me() = '{"in":false}', 'nobody is in before agreeing');
select pg_temp.ok(pg_temp.says('select public.start_gathering(''club'',''Readers'',''K'',''🧔'',''reading'',''books'',''library'',''City library'',5,''17:00'')') = 'NO: rules first', 'nothing starts before the rules');
select pg_temp.ok(pg_temp.says('select public.enter_hara(''men'', false, 1)') = 'NO: adults only' and pg_temp.says('select public.enter_hara(''men'', null, 1)') = 'NO: adults only', 'who does not say they are an adult stays out');
select public.enter_hara('men', true, 1);
select (public.start_gathering('club', 'Readers', 'K', '🧔', 'reading', 'books', 'library', 'City library', 5, '17:00')).id as g \gset
select pg_temp.ok(pg_temp.says('select public.start_gathering(''mosque'',''Khatma'',''K'',''🧔'',''khatma'','''',''cafe'',''x y'',5,''17:00'')') like 'NO: a mosque%', 'a mosque sitting is in a mosque');
select pg_temp.ok(pg_temp.says('select public.start_gathering(''club'',''R'',''K'',''🧔'',''dating'','''',''cafe'',''x y'',5,''17:00'')') like 'NO:%', 'only the listed things to do');
select public.make_circle_link(:'g', true) ->> 'code' as p1 \gset
select pg_temp.be(:s);
select pg_temp.ok((public.peek_circle_invite(:'p1') ->> 'status') = 'rules' and public.peek_circle_invite(:'p1') ->> 'sitting' = '1', 'the paper shows the gathering, and asks for the rules first');
select pg_temp.ok(public.ask_to_join_circle(:'p1', 'S') ->> 'status' = 'rules', 'no knock before the rules');
select public.enter_hara('women', true, 1);
select pg_temp.ok(public.ask_to_join_circle(:'p1', 'S') ->> 'status' = 'other_side', 'women are not let into the men''s');
select pg_temp.ok((public.enter_hara('men', true, 1)) ->> 'side' = 'women', 'and the side is not changed by asking again');
select pg_temp.be(:x); select public.enter_hara('men', true, 1); select public.ask_to_join_circle(:'p1', 'Xavi');
select pg_temp.be(:y); select public.enter_hara('men', true, 1); select public.ask_to_join_circle(:'p1', 'Yusuf');
select pg_temp.ok((select count(*) = 0 from public.gatherings) and (select count(*) = 1 from public.circle_requests), 'at the door: no name, no place, only my own knock');
select pg_temp.be(:k); select public.answer_circle_request(:'g', :x, true); select public.answer_circle_request(:'g', :y, true);
select pg_temp.be(:x);
select pg_temp.ok((select count(*) = 3 from public.family_members where family_id = :'g'), 'inside: first names');
select pg_temp.ok(pg_temp.does(format('insert into public.cheers (family_id, to_user, emoji, message) values (%L, %L, ''x'', ''call me'')', :'g', :y)) like '%row-level security%', 'no message passes between people in a gathering');
select pg_temp.ok(pg_temp.does(format('insert into public.family_status (family_id, user_id, day, percent, fard) values (%L, %L, current_date, 1, 1)', :'g', :x)) like '%row-level security%', 'nobody''s prayers or day are shared there');
select pg_temp.ok(pg_temp.does(format('insert into public.family_khatma (family_id, juz) values (%L, 1)', :'g')) like '%row-level security%', 'nor a khatma''s parts');
select pg_temp.ok(pg_temp.says(format('select public.make_circle_link(%L, true)', :'g')) like 'NO: only the keeper%', 'only the keeper hangs the paper');
select pg_temp.ok(pg_temp.does(format('select public.change_gathering(%L, '''', ''cafe'', ''My place'', 1, ''23:00'')', :'g')) like 'NO: only the keeper%' and pg_temp.does('update public.gatherings set place = ''mine''') like 'NO: permission denied%', 'a member cannot move it');
select pg_temp.ok(public.say_coming(:'g', current_date + 2, true) = '{"me": true, "coming": 1}', 'says they come: a number');
select pg_temp.ok(pg_temp.does('select * from public.gathering_coming') like 'NO: permission denied%', 'who comes is never a list');
select pg_temp.ok(pg_temp.says(format('select public.say_coming(%L, current_date + 30, true)', :'g')) = 'NO: not the next time', 'only the next time');
select pg_temp.be(:s);
select pg_temp.ok(pg_temp.says(format('select public.who_is_coming(%L, current_date + 2)', :'g')) = '1 rows' and pg_temp.says(format('select public.say_coming(%L, current_date + 2, true)', :'g')) = 'NO: not in this gathering', 'a stranger learns no number');
select pg_temp.ok(pg_temp.does(format('select public.report_person(%L, %L, ''words'', '''')', :'g', :x)) = 'NO: not here' and pg_temp.does(format('select public.never_see(%L, %L)', :'g', :x)) = 'NO: not here', 'a stranger cannot report or hide someone they never met');

-- not seeing each other
select pg_temp.be(:x);
select public.never_see(:'g', :y);
select pg_temp.ok((select count(*) = 2 from public.family_members where family_id = :'g') and (select count(*) = 1 from public.people_blocks), 'hidden from me');
select pg_temp.be(:y);
select pg_temp.ok((select count(*) = 2 from public.family_members where family_id = :'g') and (select count(*) = 0 from public.people_blocks), 'I am hidden from them, and not told');
select (public.start_gathering('club', 'Walkers', 'Y', '🧔', 'walking', '', 'park', 'The park', 6, '06:00')).id as g2 \gset
select public.make_circle_link(:'g2', true) ->> 'code' as p2 \gset
select pg_temp.be(:x);
select pg_temp.ok(public.peek_circle_invite(:'p2') ->> 'status' = 'not_found', 'nor do our gatherings open to each other');

-- twelve places
select set_config('t.p', :'p1', true), set_config('t.gid', :'g', true);
do $$ declare i int; u uuid; r text; n int := 0; e text := ''; begin
  for i in 1..12 loop
    u := ('00000000-0000-4000-8000-0000000001' || lpad(i::text, 2, '0'))::uuid;
    perform pg_temp.be(u); perform public.enter_hara('men', true, 1);
    r := public.ask_to_join_circle(current_setting('t.p'), 'P' || i) ->> 'status';
  end loop;
  perform pg_temp.be('00000000-0000-4000-8000-00000000000a');
  for i in 1..12 loop
    u := ('00000000-0000-4000-8000-0000000001' || lpad(i::text, 2, '0'))::uuid;
    begin perform public.answer_circle_request(current_setting('t.gid')::uuid, u, true); n := n + 1; exception when others then e := sqlerrm; end;
  end loop;
  perform pg_temp.ok(n = 9 and e = 'full', 'twelve sit, and the door says full');
end $$;

-- reports
select pg_temp.be(:w); select public.enter_hara('men', true, 1);
select pg_temp.ok(public.peek_circle_invite(:'p1') ->> 'status' = 'full', 'full from outside');
select public.report_gathering(:'p1', 'words', 'the name');
select pg_temp.be('00000000-0000-4000-8000-000000000101'); select public.report_person(:'g', :k, 'harm', 'x');
select pg_temp.ok(pg_temp.does('select * from public.reports') like 'NO: permission denied%', 'nobody reads reports from the app');
select public.report_person(:'g', :k, 'harm', 'again');
select pg_temp.be(:k); select pg_temp.ok(public.hara_me() ->> 'held' = 'false', 'one person reporting twice holds nobody');
select pg_temp.be('00000000-0000-4000-8000-000000000102'); select public.report_person(:'g', :k, 'money', '');
select pg_temp.be(:k);
select pg_temp.ok(public.hara_me() ->> 'held' = 'true', 'three different people: held until someone looks');
select pg_temp.ok(pg_temp.says('select public.start_gathering(''club'',''New'',''K'',''🧔'',''reading'','''',''library'',''Lib'',5,''17:00'')') = 'NO: held' and pg_temp.says(format('select public.make_circle_link(%L, true)', :'g')) = 'NO: held', 'held: starts nothing and hangs nothing');
select pg_temp.ok((select count(*) >= 1 from public.family_members where family_id = :'f') and public.make_circle_invite(:'f') is not null, 'held: their family is untouched');
select pg_temp.be(:w);
select pg_temp.ok(public.peek_circle_invite(:'p1') ->> 'status' = 'not_found', 'and their paper opens nothing');

-- starting over and over
do $$ declare e text := ''; i int; begin
  perform pg_temp.be('00000000-0000-4000-8000-000000000115'); perform public.enter_hara('women', true, 1);
  for i in 1..4 loop
    begin perform public.start_gathering('club', 'C' || i, 'W', '🧕', 'reading', '', 'library', 'Lib', 5, '17:00'); exception when others then e := e || sqlerrm || i; end;
  end loop;
  perform pg_temp.ok(e = 'too many gatherings4', 'three gatherings at a time');
  delete from public.family_members where user_id = auth.uid();
  perform pg_temp.ok((select count(*) = 0 from public.families), 'left alone, they close');
  for i in 5..8 loop
    begin perform public.create_circle('C' || i, 'W', '🧕', 'friends'); exception when others then e := e || ' ' || sqlerrm || i; end;
  end loop;
  perform pg_temp.ok(e like '%too many circles today7%', 'and five begun a day, counting those that were left');
end $$;

-- the phone's key
select pg_temp.be(:y);
select public.make_knock_key() as key \gset
select pg_temp.be('00000000-0000-4000-8000-000000000118'); select public.enter_hara('men', true, 1); select public.ask_to_join_circle(:'p2', 'Knocker');
select set_config('role', 'anon', true), set_config('request.jwt.claims', '', true);
select pg_temp.ok(public.at_the_door(:'key') @> '{"known":true,"knocks":[{"name":"Knocker","circle":"Walkers"}]}', 'the phone hears a knock with its key alone');
select pg_temp.ok(public.at_the_door('guess') = '{"known":false}' and public.at_the_door(null) = '{"known":false}', 'a wrong key hears nothing');
select pg_temp.ok(pg_temp.says('select public.peek_circle_invite(''AAAA'')') like 'NO: permission denied%' and pg_temp.says('select public.hara_me()') like 'NO: permission denied%' and pg_temp.does('select * from public.gatherings') like 'NO: permission denied%', 'without an account nothing else answers');
select pg_temp.be(:x);
select pg_temp.ok(pg_temp.does('select * from public.knock_keys') like 'NO: permission denied%', 'keys are a closed table');
select pg_temp.be(:y); select public.drop_knock_key(:'key');
select pg_temp.ok(public.at_the_door(:'key') = '{"known":false}', 'signing out ends the key');

-- helpers nobody calls by themselves
select pg_temp.ok(bool_and(pg_temp.says(q) like 'NO: permission denied%'), 'the inner functions are closed') from unnest(array[
  'select public.new_circle(''00000000-0000-4000-8000-00000000000a'', ''x'', ''x'', ''x'', ''club'')', 'select public.invite_for(''x'', ''00000000-0000-4000-8000-00000000000a'')',
  'select public.door_says(''00000000-0000-4000-8000-00000000000a'', ''00000000-0000-4000-8000-00000000000a'')', 'select public.met_in(''00000000-0000-4000-8000-00000000000a'', ''00000000-0000-4000-8000-00000000000a'', ''00000000-0000-4000-8000-00000000000a'')',
  'select public.new_invite(''00000000-0000-4000-8000-00000000000a'', ''00000000-0000-4000-8000-00000000000a'', 1, ''1 day'')', 'select public.take_report(null, null, null, null, null)']) q;
select pg_temp.ok(bool_and(pg_temp.does('insert into public.' || t || ' default values') like 'NO: permission denied%'), 'the new tables are written by nobody directly') from unnest(array['hara_people', 'gatherings', 'people_blocks', 'circle_blocks', 'reports', 'circle_starts', 'gathering_coming', 'knock_keys']) t;

-- account deletion
select pg_temp.be(:y); select public.delete_my_account();
select set_config('role', 'postgres', true);
select pg_temp.ok((select count(*) = 0 from public.hara_people where user_id = :y) and (select count(*) = 0 from public.family_members where user_id = :y) and (select count(*) = 0 from public.families where id = :'g2'), 'a deleted account leaves nothing, and a gathering with nobody in it closes');
select pg_temp.be(:k); select public.delete_my_account();
select set_config('role', 'postgres', true);
select pg_temp.ok((select created_by <> :k from public.families where id = :'g') and (select count(*) > 1 from public.family_members where family_id = :'g'), 'a gathering whose keeper deleted the account passes to the next');
rollback;
