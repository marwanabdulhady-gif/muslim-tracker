-- Families: people who track together and cheer each other on.

create table public.families (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 60),
  code text not null unique,
  created_by uuid not null default auth.uid() references auth.users on delete cascade,
  created_at timestamptz not null default now()
);

create table public.family_members (
  family_id uuid not null references public.families on delete cascade,
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 40),
  avatar text not null default '🙂' check (char_length(avatar) <= 16),
  joined_at timestamptz not null default now(),
  primary key (family_id, user_id)
);
create index family_members_user_idx on public.family_members (user_id);

-- What each member shares about their day (numbers only, no details).
create table public.family_status (
  family_id uuid not null,
  user_id uuid not null,
  day date not null,
  percent int not null default 0 check (percent between 0 and 100),
  fard int not null default 0 check (fard between 0 and 5),
  quran_pages int not null default 0 check (quran_pages >= 0),
  mood text check (char_length(mood) <= 16),
  updated_at timestamptz not null default now(),
  primary key (family_id, user_id, day),
  foreign key (family_id, user_id) references public.family_members on delete cascade
);

create table public.cheers (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families on delete cascade,
  from_user uuid not null default auth.uid() references auth.users on delete cascade,
  to_user uuid not null references auth.users on delete cascade,
  emoji text not null check (char_length(emoji) <= 16),
  message text not null default '' check (char_length(message) <= 200),
  seen boolean not null default false,
  created_at timestamptz not null default now()
);
create index cheers_to_idx on public.cheers (to_user, created_at desc);
create index cheers_family_idx on public.cheers (family_id);
create index cheers_from_idx on public.cheers (from_user);

-- Membership check used by the policies (definer: avoids recursive RLS).
create or replace function public.is_family_member(fid uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.family_members m
    where m.family_id = fid and m.user_id = (select auth.uid())
  );
$$;

alter table public.families enable row level security;
alter table public.family_members enable row level security;
alter table public.family_status enable row level security;
alter table public.cheers enable row level security;

create policy "members read their family" on public.families
  for select to authenticated using (public.is_family_member(id));

create policy "members see each other" on public.family_members
  for select to authenticated using (public.is_family_member(family_id));
create policy "edit own member card" on public.family_members
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "leave a family" on public.family_members
  for delete to authenticated using (user_id = (select auth.uid()));

create policy "members read status" on public.family_status
  for select to authenticated using (public.is_family_member(family_id));
create policy "share own status" on public.family_status
  for insert to authenticated with check (user_id = (select auth.uid()) and public.is_family_member(family_id));
create policy "update own status" on public.family_status
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy "read own cheers" on public.cheers
  for select to authenticated using (to_user = (select auth.uid()) or from_user = (select auth.uid()));
create policy "cheer a family member" on public.cheers
  for insert to authenticated with check (
    from_user = (select auth.uid())
    and to_user <> (select auth.uid())
    and public.is_family_member(family_id)
    and exists (select 1 from public.family_members m where m.family_id = cheers.family_id and m.user_id = cheers.to_user)
  );
create policy "mark cheers seen" on public.cheers
  for update to authenticated using (to_user = (select auth.uid())) with check (to_user = (select auth.uid()));

-- Create a family (you become its first member) and get its invite code.
create or replace function public.create_family(p_name text, p_display_name text, p_avatar text default '🙂')
returns public.families
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  fam public.families;
  c text;
begin
  if uid is null then raise exception 'not signed in'; end if;
  loop
    c := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    exit when not exists (select 1 from public.families f where f.code = c);
  end loop;
  insert into public.families (name, code, created_by) values (trim(p_name), c, uid) returning * into fam;
  insert into public.family_members (family_id, user_id, display_name, avatar)
    values (fam.id, uid, trim(p_display_name), coalesce(p_avatar, '🙂'));
  return fam;
end;
$$;

-- Join with an invite code.
create or replace function public.join_family(p_code text, p_display_name text, p_avatar text default '🙂')
returns public.families
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  fam public.families;
begin
  if uid is null then raise exception 'not signed in'; end if;
  select * into fam from public.families f where f.code = upper(trim(p_code));
  if fam.id is null then raise exception 'family code not found'; end if;
  insert into public.family_members (family_id, user_id, display_name, avatar)
    values (fam.id, uid, trim(p_display_name), coalesce(p_avatar, '🙂'))
    on conflict (family_id, user_id) do update set display_name = excluded.display_name, avatar = excluded.avatar;
  return fam;
end;
$$;

revoke all on function public.create_family(text, text, text) from public, anon;
revoke all on function public.join_family(text, text, text) from public, anon;
revoke all on function public.is_family_member(uuid) from public, anon;
grant execute on function public.create_family(text, text, text) to authenticated;
grant execute on function public.join_family(text, text, text) to authenticated;
grant execute on function public.is_family_member(uuid) to authenticated;

revoke all on public.families, public.family_members, public.family_status, public.cheers from anon;
grant select on public.families to authenticated;
grant select, update, delete on public.family_members to authenticated;
grant select, insert, update on public.family_status to authenticated;
grant select, insert, update on public.cheers to authenticated;

-- live updates for the family page
alter publication supabase_realtime add table public.family_status, public.cheers;
