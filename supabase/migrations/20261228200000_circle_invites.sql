-- Invites to a circle (family or friends), replacing the old six-letter code.
-- An invite is long and random, made by the server, good for one person and
-- one day. Using it only asks to join: the circle's keeper says yes or no,
-- and can take someone out later. Tries are limited per account and overall.
-- Old codes stop working; families and their members stay as they are.

-- The keeper: whoever made the circle while they are still in it, otherwise
-- the member who joined first.
create or replace function public.circle_keeper(fid uuid)
returns uuid
language sql stable security definer set search_path = ''
as $$
  select coalesce(
    (select f.created_by from public.families f
      join public.family_members m on m.family_id = f.id and m.user_id = f.created_by
      where f.id = fid),
    (select m.user_id from public.family_members m where m.family_id = fid order by m.joined_at, m.user_id limit 1));
$$;

create table public.circle_invites (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families on delete cascade,
  code_hash bytea not null unique,
  made_by uuid not null references auth.users on delete cascade,
  made_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '1 day',
  used_by uuid references auth.users on delete set null,
  used_at timestamptz
);
create index circle_invites_family_idx on public.circle_invites (family_id);
create index circle_invites_made_by_idx on public.circle_invites (made_by);
create index circle_invites_used_by_idx on public.circle_invites (used_by);

create table public.circle_requests (
  family_id uuid not null references public.families on delete cascade,
  user_id uuid not null references auth.users on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 40),
  avatar text not null default '🙂' check (char_length(avatar) <= 16),
  asked_at timestamptz not null default now(),
  primary key (family_id, user_id)
);
create index circle_requests_user_idx on public.circle_requests (user_id);

create table public.circle_code_tries (
  id bigint generated always as identity primary key,
  user_id uuid references auth.users on delete cascade,
  at timestamptz not null default now(),
  ok boolean not null
);
create index circle_code_tries_user_idx on public.circle_code_tries (user_id, at);
create index circle_code_tries_at_idx on public.circle_code_tries (at);

alter table public.circle_invites enable row level security;
alter table public.circle_requests enable row level security;
alter table public.circle_code_tries enable row level security;
revoke all on public.circle_invites, public.circle_code_tries from anon, authenticated;
revoke all on public.circle_requests from anon;
grant select, delete on public.circle_requests to authenticated;

-- The keeper sees who asked; whoever asked sees their own ask and can take it back.
create policy "keeper and asker see a request" on public.circle_requests
  for select to authenticated using (user_id = (select auth.uid()) or public.circle_keeper(family_id) = (select auth.uid()));
create policy "asker takes back a request" on public.circle_requests
  for delete to authenticated using (user_id = (select auth.uid()));
alter publication supabase_realtime add table public.circle_requests;

-- Letters that can't be mistaken for each other (no 0/O, 1/I).
create or replace function public.circle_code_hash(p_code text)
returns bytea
language sql immutable set search_path = ''
as $$ select sha256(convert_to(regexp_replace(upper(coalesce(p_code, '')), '[^A-Z0-9]', '', 'g'), 'UTF8')) $$;

-- A member makes an invite: sixteen letters, shown as four groups of four.
create or replace function public.make_circle_invite(p_family uuid)
returns text
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  abc constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  b bytea;
  c text := '';
begin
  if uid is null then raise exception 'not signed in'; end if;
  if not exists (select 1 from public.family_members m where m.family_id = p_family and m.user_id = uid) then
    raise exception 'not in this circle';
  end if;
  if (select count(*) from public.circle_invites i where i.made_by = uid and i.made_at > now() - interval '1 day') >= 20 then
    raise exception 'too many invites today';
  end if;
  b := decode(replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', ''), 'hex');
  for k in 0..15 loop
    -- skip the version and variant bytes of each uuid
    c := c || substr(abc, get_byte(b, (array[0,1,2,3,4,5,7,9,10,11,16,17,18,19,20,21])[k + 1]) % 32 + 1, 1);
  end loop;
  insert into public.circle_invites (family_id, code_hash, made_by) values (p_family, public.circle_code_hash(c), uid);
  delete from public.circle_invites i where i.family_id = p_family and i.expires_at < now() - interval '7 days';
  return substr(c, 1, 4) || '-' || substr(c, 5, 4) || '-' || substr(c, 9, 4) || '-' || substr(c, 13, 4);
end;
$$;

-- Ask to join with an invite. Never says why a code failed beyond "not found":
-- a wrong code, a used one and an old one read the same to a guesser.
-- Returns {status: asked | already | not_found | old_code | too_many | busy, name, kind}.
create or replace function public.ask_to_join_circle(p_code text, p_display_name text, p_avatar text default '🙂')
returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  inv public.circle_invites;
  fam public.families;
  clean text := regexp_replace(upper(coalesce(p_code, '')), '[^A-Z0-9]', '', 'g');
begin
  if uid is null then raise exception 'not signed in'; end if;
  if char_length(trim(coalesce(p_display_name, ''))) not between 1 and 40 then raise exception 'name needed'; end if;
  if (select count(*) from public.circle_code_tries t where t.user_id = uid and not t.ok and t.at > now() - interval '1 hour') >= 8 then
    return jsonb_build_object('status', 'too_many');
  end if;
  if (select count(*) from public.circle_code_tries t where not t.ok and t.at > now() - interval '1 minute') >= 300 then
    return jsonb_build_object('status', 'busy');
  end if;

  select * into inv from public.circle_invites i
    where i.code_hash = public.circle_code_hash(clean) and i.expires_at > now()
      and (i.used_by is null or i.used_by = uid)
    for update;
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
  update public.circle_invites set used_by = uid, used_at = coalesce(used_at, now()) where id = inv.id;
  insert into public.circle_requests (family_id, user_id, display_name, avatar)
    values (fam.id, uid, trim(p_display_name), coalesce(nullif(p_avatar, ''), '🙂'))
    on conflict (family_id, user_id) do update set display_name = excluded.display_name, avatar = excluded.avatar, asked_at = now();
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
begin
  if uid is null or public.circle_keeper(p_family) is distinct from uid then raise exception 'only the keeper can answer'; end if;
  delete from public.circle_requests q where q.family_id = p_family and q.user_id = p_user returning * into r;
  if r.user_id is null then raise exception 'no such request'; end if;
  if p_yes then
    insert into public.family_members (family_id, user_id, display_name, avatar)
      values (r.family_id, r.user_id, r.display_name, r.avatar)
      on conflict (family_id, user_id) do nothing;
  end if;
end;
$$;

-- The keeper takes someone out of the circle.
create or replace function public.remove_circle_member(p_family uuid, p_user uuid)
returns void
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null or public.circle_keeper(p_family) is distinct from uid then raise exception 'only the keeper can remove'; end if;
  if p_user = uid then raise exception 'use leave'; end if;
  delete from public.family_members m where m.family_id = p_family and m.user_id = p_user;
end;
$$;

-- The old way in is closed. Older app versions show their "code not found" line.
create or replace function public.join_family(p_code text, p_display_name text, p_avatar text default '🙂')
returns public.families
language plpgsql security definer set search_path = ''
as $$
begin
  raise exception 'family code not found: codes have changed, ask for a new invite';
end;
$$;

revoke all on function public.circle_keeper(uuid) from public, anon;
revoke all on function public.circle_code_hash(text) from public, anon, authenticated;
revoke all on function public.make_circle_invite(uuid) from public, anon;
revoke all on function public.ask_to_join_circle(text, text, text) from public, anon;
revoke all on function public.answer_circle_request(uuid, uuid, boolean) from public, anon;
revoke all on function public.remove_circle_member(uuid, uuid) from public, anon;
grant execute on function public.circle_keeper(uuid) to authenticated;
grant execute on function public.make_circle_invite(uuid) to authenticated;
grant execute on function public.ask_to_join_circle(text, text, text) to authenticated;
grant execute on function public.answer_circle_request(uuid, uuid, boolean) to authenticated;
grant execute on function public.remove_circle_member(uuid, uuid) to authenticated;
