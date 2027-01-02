-- The door: invites that open from a link, a family's group link, and who may
-- knock. And حارتنا: small gatherings (a club, or a sitting in a mosque) that
-- people near each other join, never a person.
--
-- What a circle is shown is brought back to what its page promises: today's
-- percent and prayers. Nothing else is kept, and old days are not readable.
--
-- Old app versions go on working: the same functions, the same answers.
-- Undo: 20270102140000_doors_and_hara_undo.sql

-- ---------------------------------------------------------------- who is who

alter table public.families drop constraint families_kind_check;
alter table public.families add constraint families_kind_check check (kind in ('family', 'friends', 'club', 'mosque'));

-- The family and the friends: the circles where a day, a cheer or a khatma is
-- shared. A gathering shares none of these.
create or replace function public.my_close_circles()
returns uuid[]
language sql stable security definer set search_path = ''
as $$
  select coalesce(array_agg(m.family_id), '{}') from public.family_members m
    join public.families f on f.id = m.family_id
    where m.user_id = (select auth.uid()) and f.kind in ('family', 'friends');
$$;

-- ------------------------------------------- only what the page promises

create or replace function public.share_only_promised()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  new.mood := null;
  new.quran_pages := 0;
  delete from public.family_status s where s.family_id = new.family_id and s.user_id = new.user_id and s.day < current_date - 7;
  return new;
end;
$$;
create trigger family_status_promised before insert or update on public.family_status
  for each row execute function public.share_only_promised();
update public.family_status set mood = null, quran_pages = 0 where mood is not null or quran_pages <> 0;

-- Today only. A day begins at a different hour in each country, so the days on
-- either side of the server's are let through.
alter policy "members read status" on public.family_status
  using (user_id = (select auth.uid()) or (family_id = any ((select public.my_close_circles())::uuid[]) and day between current_date - 1 and current_date + 1));
alter policy "share own status" on public.family_status
  with check (user_id = (select auth.uid()) and family_id = any ((select public.my_close_circles())::uuid[]));
alter policy "cheer a family member" on public.cheers
  with check (
    from_user = (select auth.uid())
    and to_user <> (select auth.uid())
    and family_id = any ((select public.my_close_circles())::uuid[])
    and exists (select 1 from public.family_members m where m.family_id = cheers.family_id and m.user_id = cheers.to_user)
  );
alter policy "members read the khatma" on public.family_khatma
  using (family_id = any ((select public.my_close_circles())::uuid[]));
alter policy "take a part" on public.family_khatma
  with check (user_id = (select auth.uid()) and family_id = any ((select public.my_close_circles())::uuid[]));

-- --------------------------------------------------------------- the invites

alter table public.circle_invites
  add column seats smallint not null default 1 check (seats between 1 and 60),
  add column taken smallint not null default 0;
update public.circle_invites set taken = 1 where used_by is not null or used_at is not null;

create table public.circle_invite_uses (
  invite_id uuid not null references public.circle_invites on delete cascade,
  user_id uuid not null references auth.users on delete cascade,
  primary key (invite_id, user_id)
);
create index circle_invite_uses_user_idx on public.circle_invite_uses (user_id);
insert into public.circle_invite_uses select i.id, i.used_by from public.circle_invites i where i.used_by is not null;

alter table public.circle_requests add column invited_by uuid references auth.users on delete set null;
create index circle_requests_invited_by_idx on public.circle_requests (invited_by);

-- Someone the keeper doesn't want back.
create table public.circle_blocks (
  family_id uuid not null references public.families on delete cascade,
  user_id uuid not null references auth.users on delete cascade,
  display_name text not null default '',
  at timestamptz not null default now(),
  primary key (family_id, user_id)
);
create index circle_blocks_user_idx on public.circle_blocks (user_id);

-- Every circle begun, so that beginning and leaving over and over is counted.
create table public.circle_starts (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users on delete cascade,
  at timestamptz not null default now()
);
create index circle_starts_user_idx on public.circle_starts (user_id, at);

-- -------------------------------------------------------------- the gatherings

-- Those who said they are adults and agreed to the rules. The side is kept as
-- first said: changing it is for a person to look at.
create table public.hara_people (
  user_id uuid primary key references auth.users on delete cascade,
  side text not null check (side in ('men', 'women')),
  rules smallint not null,
  agreed_at timestamptz not null default now(),
  held_at timestamptz -- reported by several people, until someone looks
);

create table public.gatherings (
  family_id uuid primary key references public.families on delete cascade,
  side text not null check (side in ('men', 'women')),
  what text not null check (what in ('reading', 'walking', 'football', 'planting', 'writing', 'khatma', 'lesson', 'other')),
  about text not null default '' check (char_length(about) <= 140),
  place_kind text not null check (place_kind in ('library', 'park', 'mosque', 'cafe', 'other')),
  place text not null check (char_length(place) between 2 and 80),
  weekday smallint not null check (weekday between 0 and 6), -- 0 is Sunday
  at_time text not null check (at_time ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  places smallint not null default 12 check (places between 2 and 12)
);

-- Who comes next time. One line a person, written over each time: a worship or
-- a walk missed is nobody's business. Read back only as a number.
create table public.gathering_coming (
  family_id uuid not null,
  user_id uuid not null,
  day date not null,
  yes boolean not null,
  primary key (family_id, user_id),
  foreign key (family_id, user_id) references public.family_members on delete cascade
);

-- Two people who don't see each other in any gathering.
create table public.people_blocks (
  by_user uuid not null default auth.uid() references auth.users on delete cascade,
  about_user uuid not null references auth.users on delete cascade,
  display_name text not null default '',
  at timestamptz not null default now(),
  primary key (by_user, about_user)
);
create index people_blocks_about_idx on public.people_blocks (about_user);

create table public.reports (
  id bigint generated always as identity primary key,
  by_user uuid references auth.users on delete set null,
  about_user uuid not null references auth.users on delete cascade,
  family_id uuid references public.families on delete set null,
  gathering text not null default '', -- its name and words, as they were
  why text not null check (why in ('words', 'harm', 'money', 'child', 'other')),
  note text not null default '' check (char_length(note) <= 300),
  at timestamptz not null default now(),
  seen_at timestamptz
);
create index reports_about_idx on public.reports (about_user, at);
create index reports_by_idx on public.reports (by_user, at);
create index reports_family_idx on public.reports (family_id);

-- A phone's own key for asking "is anyone at the door?" while the app is
-- closed. It opens nothing else. Only its fingerprint is kept.
create table public.knock_keys (
  key_hash bytea primary key,
  user_id uuid not null references auth.users on delete cascade,
  made_at timestamptz not null default now()
);
create index knock_keys_user_idx on public.knock_keys (user_id);

do $$
declare t text;
begin
  foreach t in array array['circle_invite_uses', 'circle_blocks', 'circle_starts', 'hara_people', 'gatherings', 'gathering_coming', 'people_blocks', 'reports', 'knock_keys'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
  end loop;
end $$;

grant select on public.gatherings to authenticated;
create policy "those in it read a gathering" on public.gatherings
  for select to authenticated using (family_id = any ((select public.my_circles())::uuid[]));
grant select, delete on public.circle_blocks to authenticated;
create policy "the keeper sees who is kept out" on public.circle_blocks
  for select to authenticated using (public.circle_keeper(family_id) = (select auth.uid()));
create policy "the keeper lets someone back" on public.circle_blocks
  for delete to authenticated using (public.circle_keeper(family_id) = (select auth.uid()));
grant select, delete on public.people_blocks to authenticated;
create policy "my own blocks" on public.people_blocks
  for select to authenticated using (by_user = (select auth.uid()));
create policy "take back my own block" on public.people_blocks
  for delete to authenticated using (by_user = (select auth.uid()));

-- Those I don't see and who don't see me, whoever of us asked for it.
create or replace function public.my_unseen()
returns uuid[]
language sql stable security definer set search_path = ''
as $$
  select coalesce(array_agg(x), '{}') from (
    select b.about_user x from public.people_blocks b where b.by_user = (select auth.uid())
    union select b.by_user from public.people_blocks b where b.about_user = (select auth.uid())) u;
$$;
alter policy "members see each other" on public.family_members
  using (family_id = any ((select public.my_close_circles())::uuid[])
    or (family_id = any ((select public.my_circles())::uuid[]) and user_id <> all ((select public.my_unseen())::uuid[])));

-- When someone goes, the invites they made go too; when the last one goes, so
-- does the circle.
create or replace function public.after_leaving()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  delete from public.circle_invites i where i.family_id = old.family_id and i.made_by = old.user_id;
  if not exists (select 1 from public.family_members m where m.family_id = old.family_id) then
    delete from public.families f where f.id = old.family_id;
  end if;
  return null;
end;
$$;
create trigger family_members_after_leaving after delete on public.family_members
  for each row execute function public.after_leaving();

-- -------------------------------------------------------- starting a circle

create or replace function public.count_a_start(uid uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform pg_advisory_xact_lock(hashtextextended('circle_start:' || uid::text, 0));
  delete from public.circle_starts s where s.user_id = uid and s.at < now() - interval '2 days';
  if (select count(*) from public.circle_starts s where s.user_id = uid and s.at > now() - interval '1 day') >= 5 then
    raise exception 'too many circles today';
  end if;
  insert into public.circle_starts (user_id) values (uid);
end;
$$;

create or replace function public.new_circle(uid uuid, p_name text, p_display_name text, p_avatar text, p_kind text)
returns public.families
language plpgsql security definer set search_path = ''
as $$
declare
  fam public.families;
  c text;
begin
  perform public.count_a_start(uid);
  loop
    c := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    exit when not exists (select 1 from public.families f where f.code = c);
  end loop;
  insert into public.families (name, code, created_by, kind) values (trim(p_name), c, uid, p_kind) returning * into fam;
  insert into public.family_members (family_id, user_id, display_name, avatar)
    values (fam.id, uid, trim(p_display_name), coalesce(nullif(p_avatar, ''), '🙂'));
  return fam;
end;
$$;

create or replace function public.create_family(p_name text, p_display_name text, p_avatar text default '🙂')
returns public.families
language plpgsql security definer set search_path = ''
as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not signed in'; end if;
  return public.new_circle(uid, p_name, p_display_name, p_avatar, 'family');
end;
$$;

create or replace function public.create_circle(p_name text, p_display_name text, p_avatar text default '🙂', p_kind text default 'family')
returns public.families
language plpgsql security definer set search_path = ''
as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not signed in'; end if;
  if p_kind not in ('family', 'friends') then raise exception 'unknown circle'; end if;
  return public.new_circle(uid, p_name, p_display_name, p_avatar, p_kind);
end;
$$;

-- Where I stand with حارتنا: whether I agreed, on which side, and if I'm held.
create or replace function public.hara_me()
returns jsonb
language sql stable security definer set search_path = ''
as $$
  select coalesce(
    (select jsonb_build_object('in', true, 'side', p.side, 'rules', p.rules, 'held', p.held_at is not null) from public.hara_people p where p.user_id = (select auth.uid())),
    jsonb_build_object('in', false));
$$;

create or replace function public.enter_hara(p_side text, p_adult boolean, p_rules int)
returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not signed in'; end if;
  if p_adult is not true then raise exception 'adults only'; end if;
  if p_side is null or p_side not in ('men', 'women') then raise exception 'which side'; end if;
  insert into public.hara_people (user_id, side, rules) values (uid, p_side, p_rules)
    on conflict (user_id) do update set rules = excluded.rules, agreed_at = now();
  return public.hara_me();
end;
$$;

create or replace function public.start_gathering(
  p_kind text, p_name text, p_display_name text, p_avatar text,
  p_what text, p_about text, p_place_kind text, p_place text, p_weekday int, p_time text)
returns public.families
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  me public.hara_people;
  fam public.families;
begin
  if uid is null then raise exception 'not signed in'; end if;
  select * into me from public.hara_people p where p.user_id = uid;
  if me.user_id is null then raise exception 'rules first'; end if;
  if me.held_at is not null then raise exception 'held'; end if;
  if p_kind is null or p_kind not in ('club', 'mosque') then raise exception 'unknown gathering'; end if;
  if p_kind = 'mosque' and p_place_kind is distinct from 'mosque' then raise exception 'a mosque gathering is in a mosque'; end if;
  if (select count(*) from public.families f join public.family_members m on m.family_id = f.id and m.user_id = uid
      where f.created_by = uid and f.kind in ('club', 'mosque')) >= 3 then
    raise exception 'too many gatherings';
  end if;
  fam := public.new_circle(uid, p_name, p_display_name, p_avatar, p_kind);
  insert into public.gatherings (family_id, side, what, about, place_kind, place, weekday, at_time)
    values (fam.id, me.side, p_what, trim(coalesce(p_about, '')), p_place_kind, trim(p_place), p_weekday, p_time);
  return fam;
end;
$$;

-- The keeper moves it to another day, hour or place.
create or replace function public.change_gathering(p_family uuid, p_about text, p_place_kind text, p_place text, p_weekday int, p_time text)
returns void
language plpgsql volatile security definer set search_path = ''
as $$
begin
  if auth.uid() is null or public.circle_keeper(p_family) is distinct from auth.uid() then raise exception 'only the keeper can change it'; end if;
  if exists (select 1 from public.families f where f.id = p_family and f.kind = 'mosque') and p_place_kind is distinct from 'mosque' then
    raise exception 'a mosque gathering is in a mosque';
  end if;
  update public.gatherings g set about = trim(coalesce(p_about, '')), place_kind = p_place_kind, place = trim(p_place), weekday = p_weekday, at_time = p_time where g.family_id = p_family;
  delete from public.gathering_coming c where c.family_id = p_family;
end;
$$;

-- -------------------------------------------------------- making a link

create or replace function public.new_invite(p_family uuid, uid uuid, p_seats int, p_for interval)
returns text
language plpgsql volatile security definer set search_path = ''
as $$
declare
  abc constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  b bytea;
  c text := '';
begin
  if not exists (select 1 from public.family_members m where m.family_id = p_family and m.user_id = uid) then
    raise exception 'not in this circle';
  end if;
  if exists (select 1 from public.hara_people p join public.families f on f.id = p_family and f.kind in ('club', 'mosque') where p.user_id = uid and p.held_at is not null) then
    raise exception 'held';
  end if;
  if (select count(*) from public.circle_invites i where i.made_by = uid and i.made_at > now() - interval '1 day') >= 20 then
    raise exception 'too many invites today';
  end if;
  b := decode(replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', ''), 'hex');
  for k in 0..15 loop
    -- skip the version and variant bytes of each uuid
    c := c || substr(abc, get_byte(b, (array[0,1,2,3,4,5,7,9,10,11,16,17,18,19,20,21])[k + 1]) % 32 + 1, 1);
  end loop;
  insert into public.circle_invites (family_id, code_hash, made_by, seats, expires_at) values (p_family, public.circle_code_hash(c), uid, p_seats, now() + p_for);
  delete from public.circle_invites i where i.family_id = p_family and i.expires_at < now() - interval '7 days';
  return substr(c, 1, 4) || '-' || substr(c, 5, 4) || '-' || substr(c, 9, 4) || '-' || substr(c, 13, 4);
end;
$$;

-- As before: for one person, and one day.
create or replace function public.make_circle_invite(p_family uuid)
returns text
language plpgsql volatile security definer set search_path = ''
as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not signed in'; end if;
  return public.new_invite(p_family, uid, 1, interval '1 day');
end;
$$;

-- For several: the family's group chat (ten people, one day), or the paper a
-- gathering hangs up (a month, by its keeper, one at a time).
create or replace function public.make_circle_link(p_family uuid, p_many boolean default false)
returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  k text;
  c text;
  n int := 1;
  long interval := interval '1 day';
begin
  if uid is null then raise exception 'not signed in'; end if;
  select f.kind into k from public.families f join public.family_members m on m.family_id = f.id and m.user_id = uid where f.id = p_family;
  if k is null then raise exception 'not in this circle'; end if;
  if p_many then
    if k in ('club', 'mosque') then
      if public.circle_keeper(p_family) is distinct from uid then raise exception 'only the keeper hangs the paper'; end if;
      delete from public.circle_invites i where i.family_id = p_family and i.seats > 1;
      n := 60;
      long := interval '30 days';
    else
      n := 10;
    end if;
  end if;
  c := public.new_invite(p_family, uid, n, long);
  return jsonb_build_object('code', c, 'seats', n, 'until', now() + long);
end;
$$;

-- Every open invite of the circle stops: all of them for its keeper, one's own
-- for anyone else. Says how many.
create or replace function public.close_circle_links(p_family uuid)
returns int
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  n int;
begin
  if uid is null then raise exception 'not signed in'; end if;
  delete from public.circle_invites i where i.family_id = p_family and i.expires_at > now() and i.taken < i.seats
    and (i.made_by = uid or public.circle_keeper(p_family) = uid);
  get diagnostics n = row_count;
  return n;
end;
$$;

-- ---------------------------------------------------------- at the door

create or replace function public.code_tries_left(uid uuid)
returns text -- null when they may try
language sql stable security definer set search_path = ''
as $$
  select case
    when (select count(*) from public.circle_code_tries t where t.user_id = uid and not t.ok and t.at > now() - interval '1 hour') >= 8 then 'too_many'
    when (select count(*) from public.circle_code_tries t where not t.ok and t.at > now() - interval '1 minute') >= 300 then 'busy' end;
$$;

-- The invite a code opens for this person, or nothing. Nothing is also the
-- answer when they were kept out, when whoever made it has left, and when
-- they and a gathering's keeper don't see each other.
create or replace function public.invite_for(p_code text, uid uuid)
returns public.circle_invites
language sql stable security definer set search_path = ''
as $$
  select i.* from public.circle_invites i
    join public.families f on f.id = i.family_id
    where i.code_hash = public.circle_code_hash(p_code) and i.expires_at > now()
      and (i.taken < i.seats or exists (select 1 from public.circle_invite_uses u where u.invite_id = i.id and u.user_id = uid))
      and exists (select 1 from public.family_members m where m.family_id = i.family_id and m.user_id = i.made_by)
      and not exists (select 1 from public.circle_blocks b where b.family_id = i.family_id and b.user_id = uid)
      and (f.kind in ('family', 'friends') or not exists (
        select 1 from public.people_blocks b, (select public.circle_keeper(i.family_id) id) k
          where (b.by_user = uid and b.about_user = k.id) or (b.by_user = k.id and b.about_user = uid)))
      and not exists (select 1 from public.hara_people p where f.kind in ('club', 'mosque') and p.user_id = public.circle_keeper(i.family_id) and p.held_at is not null);
$$;

-- What keeps this person out of this circle for now, or nothing.
create or replace function public.door_says(p_family uuid, uid uuid)
returns text
language plpgsql stable security definer set search_path = ''
as $$
declare
  g public.gatherings;
  me public.hara_people;
  n int;
begin
  select count(*) into n from public.family_members m where m.family_id = p_family;
  select * into g from public.gatherings x where x.family_id = p_family;
  if g.family_id is null then return case when n >= 60 then 'full' end; end if;
  select * into me from public.hara_people p where p.user_id = uid;
  if me.user_id is null then return 'rules'; end if;
  if me.held_at is not null then return 'held'; end if;
  if me.side <> g.side then return 'other_side'; end if;
  if n >= g.places then return 'full'; end if;
  return null;
end;
$$;

-- Looks at an invite without using it: who is behind the door, and what for.
create or replace function public.peek_circle_invite(p_code text)
returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  inv public.circle_invites;
  fam public.families;
  g public.gatherings;
  out jsonb;
  says text;
begin
  if uid is null then raise exception 'not signed in'; end if;
  says := public.code_tries_left(uid);
  if says is not null then return jsonb_build_object('status', says); end if;
  inv := public.invite_for(p_code, uid);
  if inv.id is null then
    insert into public.circle_code_tries (user_id, ok) values (uid, false);
    delete from public.circle_code_tries t where t.at < now() - interval '1 day';
    return jsonb_build_object('status', 'not_found');
  end if;
  select * into fam from public.families f where f.id = inv.family_id;
  says := case
    when exists (select 1 from public.family_members m where m.family_id = fam.id and m.user_id = uid) then 'already'
    when exists (select 1 from public.circle_requests r where r.family_id = fam.id and r.user_id = uid) then 'waiting'
    else coalesce(public.door_says(fam.id, uid), 'open') end;
  out := jsonb_build_object('status', says, 'name', fam.name, 'kind', fam.kind,
    'by', (select m.display_name from public.family_members m where m.family_id = fam.id and m.user_id = inv.made_by));
  select * into g from public.gatherings x where x.family_id = fam.id;
  if g.family_id is not null then
    out := out || jsonb_build_object('side', g.side, 'what', g.what, 'about', g.about, 'place_kind', g.place_kind, 'place', g.place,
      'weekday', g.weekday, 'time', g.at_time, 'places', g.places, 'sitting', (select count(*) from public.family_members m where m.family_id = fam.id));
  end if;
  return out;
end;
$$;

-- Ask to join with an invite. Never says why a code failed beyond "not found":
-- a wrong code, a used one and an old one read the same to a guesser.
-- Returns {status: asked | already | not_found | old_code | too_many | busy
--   | rules | other_side | full | held, name, kind}.
create or replace function public.ask_to_join_circle(p_code text, p_display_name text, p_avatar text default '🙂')
returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  inv public.circle_invites;
  fam public.families;
  clean text := regexp_replace(upper(coalesce(p_code, '')), '[^A-Z0-9]', '', 'g');
  says text;
  mine int;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if char_length(trim(coalesce(p_display_name, ''))) not between 1 and 40 then raise exception 'name needed'; end if;
  says := public.code_tries_left(uid);
  if says is not null then return jsonb_build_object('status', says); end if;

  -- one at a time for the same invite, so its places are counted right
  perform 1 from public.circle_invites i where i.code_hash = public.circle_code_hash(clean) for update;
  inv := public.invite_for(clean, uid);
  if inv.id is null then
    insert into public.circle_code_tries (user_id, ok) values (uid, false);
    delete from public.circle_code_tries t where t.at < now() - interval '1 day';
    if char_length(clean) = 6 and exists (select 1 from public.families f where f.code = clean) then
      return jsonb_build_object('status', 'old_code');
    end if;
    return jsonb_build_object('status', 'not_found');
  end if;

  insert into public.circle_code_tries (user_id, ok) values (uid, true);
  select * into fam from public.families f where f.id = inv.family_id;
  if exists (select 1 from public.family_members m where m.family_id = fam.id and m.user_id = uid) then
    return jsonb_build_object('status', 'already', 'name', fam.name, 'kind', fam.kind);
  end if;
  says := public.door_says(fam.id, uid);
  if says is null and (select count(*) from public.circle_requests r where r.family_id = fam.id and r.user_id <> uid) >= 40 then says := 'full'; end if;
  if says is not null then return jsonb_build_object('status', says, 'name', fam.name, 'kind', fam.kind); end if;

  insert into public.circle_invite_uses (invite_id, user_id) values (inv.id, uid) on conflict do nothing;
  get diagnostics mine = row_count;
  if mine > 0 then
    update public.circle_invites set taken = taken + 1, used_at = coalesce(used_at, now()), used_by = case when seats = 1 then uid end where id = inv.id;
  end if;
  insert into public.circle_requests (family_id, user_id, display_name, avatar, invited_by)
    values (fam.id, uid, trim(p_display_name), coalesce(nullif(p_avatar, ''), '🙂'), inv.made_by)
    on conflict (family_id, user_id) do update set display_name = excluded.display_name, avatar = excluded.avatar, invited_by = excluded.invited_by, asked_at = now();
  return jsonb_build_object('status', 'asked', 'name', fam.name, 'kind', fam.kind);
end;
$$;

-- The keeper says yes (they join) or no (the ask is dropped).
create or replace function public.answer_circle_request(p_family uuid, p_user uuid, p_yes boolean)
returns void
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  r public.circle_requests;
  says text;
begin
  if uid is null or public.circle_keeper(p_family) is distinct from uid then raise exception 'only the keeper can answer'; end if;
  perform 1 from public.families f where f.id = p_family for update;
  delete from public.circle_requests q where q.family_id = p_family and q.user_id = p_user returning * into r;
  if r.user_id is null then raise exception 'no such request'; end if;
  if p_yes then
    says := public.door_says(p_family, p_user);
    if says is not null then raise exception '%', says; end if;
    insert into public.family_members (family_id, user_id, display_name, avatar)
      values (r.family_id, r.user_id, r.display_name, r.avatar)
      on conflict (family_id, user_id) do nothing;
  end if;
end;
$$;

-- The keeper keeps someone out: their ask or their place goes, and no invite
-- opens this circle for them again. They are told nothing.
create or replace function public.keep_out_of_circle(p_family uuid, p_user uuid)
returns void
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  called text;
begin
  if uid is null or public.circle_keeper(p_family) is distinct from uid then raise exception 'only the keeper can'; end if;
  if p_user = uid then raise exception 'use leave'; end if;
  select coalesce((select m.display_name from public.family_members m where m.family_id = p_family and m.user_id = p_user),
    (select r.display_name from public.circle_requests r where r.family_id = p_family and r.user_id = p_user)) into called;
  if called is null then raise exception 'not here'; end if;
  insert into public.circle_blocks (family_id, user_id, display_name) values (p_family, p_user, called) on conflict do nothing;
  delete from public.circle_requests r where r.family_id = p_family and r.user_id = p_user;
  delete from public.family_members m where m.family_id = p_family and m.user_id = p_user;
end;
$$;

-- ------------------------------------------------------- inside a gathering

create or replace function public.say_coming(p_family uuid, p_day date, p_yes boolean)
returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare uid uuid := auth.uid();
begin
  if uid is null or not exists (select 1 from public.gatherings g join public.family_members m on m.family_id = g.family_id and m.user_id = uid where g.family_id = p_family) then
    raise exception 'not in this gathering';
  end if;
  if p_day is null or p_day not between current_date - 1 and current_date + 8 then raise exception 'not the next time'; end if;
  insert into public.gathering_coming (family_id, user_id, day, yes) values (p_family, uid, p_day, p_yes)
    on conflict (family_id, user_id) do update set day = excluded.day, yes = excluded.yes;
  delete from public.gathering_coming c where c.family_id = p_family and c.day < current_date - 1;
  return public.who_is_coming(p_family, p_day);
end;
$$;

-- A number, never names; and my own answer.
create or replace function public.who_is_coming(p_family uuid, p_day date)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  select case when exists (select 1 from public.gatherings g join public.family_members m on m.family_id = g.family_id and m.user_id = (select auth.uid()) where g.family_id = p_family)
    then jsonb_build_object(
      'coming', (select count(*) from public.gathering_coming c where c.family_id = p_family and c.day = p_day and c.yes),
      'me', (select c.yes from public.gathering_coming c where c.family_id = p_family and c.day = p_day and c.user_id = (select auth.uid()))) end;
$$;

-- Both of them have to have been in the same gathering, or at its door.
create or replace function public.met_in(p_family uuid, one uuid, two uuid)
returns text -- what the other calls themselves there
language sql stable security definer set search_path = ''
as $$
  select coalesce((select m.display_name from public.family_members m where m.family_id = p_family and m.user_id = two),
      (select r.display_name from public.circle_requests r where r.family_id = p_family and r.user_id = two))
    from public.gatherings g where g.family_id = p_family and one <> two
      and exists (select 1 from public.family_members m where m.family_id = p_family and m.user_id = one);
$$;

create or replace function public.never_see(p_family uuid, p_user uuid)
returns void
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  called text := public.met_in(p_family, uid, p_user);
begin
  if uid is null or called is null then raise exception 'not here'; end if;
  insert into public.people_blocks (by_user, about_user, display_name) values (uid, p_user, called) on conflict do nothing;
  if public.circle_keeper(p_family) = uid then perform public.keep_out_of_circle(p_family, p_user); end if;
end;
$$;

create or replace function public.take_report(uid uuid, p_about uuid, p_family uuid, p_why text, p_note text)
returns void
language plpgsql volatile security definer set search_path = ''
as $$
begin
  if (select count(*) from public.reports r where r.by_user = uid and r.at > now() - interval '1 day') >= 10 then raise exception 'too many reports today'; end if;
  insert into public.reports (by_user, about_user, family_id, gathering, why, note)
    select uid, p_about, p_family, f.name || coalesce(' | ' || g.about || ' | ' || g.place, ''), p_why, trim(coalesce(p_note, ''))
      from public.families f left join public.gatherings g on g.family_id = f.id where f.id = p_family;
  -- three different people: nothing new for them until someone has looked
  if (select count(distinct r.by_user) from public.reports r where r.about_user = p_about and r.seen_at is null and r.at > now() - interval '30 days') >= 3 then
    update public.hara_people p set held_at = coalesce(p.held_at, now()) where p.user_id = p_about;
  end if;
end;
$$;

create or replace function public.report_person(p_family uuid, p_user uuid, p_why text, p_note text default '')
returns void
language plpgsql volatile security definer set search_path = ''
as $$
declare uid uuid := auth.uid();
begin
  if uid is null or public.met_in(p_family, uid, p_user) is null then raise exception 'not here'; end if;
  perform public.take_report(uid, p_user, p_family, p_why, p_note);
  perform public.never_see(p_family, p_user);
end;
$$;

-- From outside the door: the words on the paper itself.
create or replace function public.report_gathering(p_code text, p_why text, p_note text default '')
returns void
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  inv public.circle_invites;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if public.code_tries_left(uid) is not null then raise exception 'too many tries'; end if;
  inv := public.invite_for(p_code, uid);
  if inv.id is null or not exists (select 1 from public.gatherings g where g.family_id = inv.family_id) then
    insert into public.circle_code_tries (user_id, ok) values (uid, false);
    return;
  end if;
  if public.circle_keeper(inv.family_id) = uid then raise exception 'your own'; end if;
  perform public.take_report(uid, public.circle_keeper(inv.family_id), inv.family_id, p_why, p_note);
end;
$$;

-- -------------------------------------------- is anyone at the door?

create or replace function public.make_knock_key()
returns text
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  k text := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
begin
  if uid is null then raise exception 'not signed in'; end if;
  insert into public.knock_keys (key_hash, user_id) values (sha256(convert_to(k, 'UTF8')), uid);
  -- a few phones each; the oldest key goes
  delete from public.knock_keys x where x.user_id = uid and x.key_hash not in (select y.key_hash from public.knock_keys y where y.user_id = uid order by y.made_at desc limit 4);
  return k;
end;
$$;

create or replace function public.drop_knock_key(p_key text)
returns void
language sql volatile security definer set search_path = ''
as $$ delete from public.knock_keys k where k.key_hash = sha256(convert_to(coalesce(p_key, ''), 'UTF8')); $$;

-- Asked by the phone with its key and no account: who knocks on a door I keep,
-- and which doors were opened for me in the last two days.
create or replace function public.at_the_door(p_key text)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare uid uuid;
begin
  select k.user_id into uid from public.knock_keys k where k.key_hash = sha256(convert_to(coalesce(p_key, ''), 'UTF8'));
  if uid is null then return jsonb_build_object('known', false); end if;
  return jsonb_build_object('known', true,
    'knocks', coalesce((select jsonb_agg(jsonb_build_object('id', md5(r.family_id::text || r.user_id::text || r.asked_at::text), 'name', r.display_name, 'avatar', r.avatar, 'circle', f.name, 'kind', f.kind) order by r.asked_at desc)
      from (select m.family_id from public.family_members m where m.user_id = uid and public.circle_keeper(m.family_id) = uid) mine
      join public.circle_requests r on r.family_id = mine.family_id
      join public.families f on f.id = r.family_id), '[]'),
    'opened', coalesce((select jsonb_agg(jsonb_build_object('id', md5(m.family_id::text || uid::text || m.joined_at::text), 'circle', f.name, 'kind', f.kind) order by m.joined_at desc)
      from public.family_members m join public.families f on f.id = m.family_id
      where m.user_id = uid and f.created_by <> uid and m.joined_at > now() - interval '2 days'), '[]'));
end;
$$;

-- ------------------------------------------------------------ who may call

do $$
declare f text;
begin
  -- the app's own doors
  foreach f in array array['my_close_circles()', 'my_unseen()', 'hara_me()', 'enter_hara(text, boolean, int)',
    'start_gathering(text, text, text, text, text, text, text, text, int, text)', 'change_gathering(uuid, text, text, text, int, text)',
    'make_circle_link(uuid, boolean)', 'close_circle_links(uuid)', 'peek_circle_invite(text)', 'keep_out_of_circle(uuid, uuid)',
    'say_coming(uuid, date, boolean)', 'who_is_coming(uuid, date)', 'never_see(uuid, uuid)', 'report_person(uuid, uuid, text, text)',
    'report_gathering(text, text, text)', 'make_knock_key()', 'drop_knock_key(text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
  -- used by the others only
  foreach f in array array['share_only_promised()', 'after_leaving()', 'count_a_start(uuid)', 'new_circle(uuid, text, text, text, text)',
    'new_invite(uuid, uuid, int, interval)', 'code_tries_left(uuid)', 'invite_for(text, uuid)', 'door_says(uuid, uuid)',
    'met_in(uuid, uuid, uuid)', 'take_report(uuid, uuid, uuid, text, text)'] loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
  end loop;
end $$;
revoke all on function public.at_the_door(text) from public;
grant execute on function public.at_the_door(text) to anon, authenticated;
