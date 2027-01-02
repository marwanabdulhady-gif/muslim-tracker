-- Circles: the family, and now friends too ("صحبتي"), with a khatma read
-- together; and the halaqa: how many others read the same page right now.

alter table public.families add column if not exists kind text not null default 'family' check (kind in ('family', 'friends'));

-- Create a circle of either kind (you become its first member).
create or replace function public.create_circle(p_name text, p_display_name text, p_avatar text default '🙂', p_kind text default 'family')
returns public.families
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  fam public.families;
  c text;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if p_kind not in ('family', 'friends') then raise exception 'unknown circle'; end if;
  loop
    c := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    exit when not exists (select 1 from public.families f where f.code = c);
  end loop;
  insert into public.families (name, code, created_by, kind) values (trim(p_name), c, uid, p_kind) returning * into fam;
  insert into public.family_members (family_id, user_id, display_name, avatar)
    values (fam.id, uid, trim(p_display_name), coalesce(p_avatar, '🙂'));
  return fam;
end;
$$;
revoke all on function public.create_circle(text, text, text, text) from public, anon;
grant execute on function public.create_circle(text, text, text, text) to authenticated;

-- A khatma read together: each of the thirty parts is taken by one member.
create table public.family_khatma (
  family_id uuid not null references public.families on delete cascade,
  round int not null default 1 check (round >= 1),
  juz int not null check (juz between 1 and 30),
  user_id uuid not null default auth.uid(),
  taken_at timestamptz not null default now(),
  done_at timestamptz,
  primary key (family_id, round, juz),
  foreign key (family_id, user_id) references public.family_members on delete cascade
);
create index family_khatma_user_idx on public.family_khatma (user_id);
alter table public.family_khatma enable row level security;

create policy "members read the khatma" on public.family_khatma
  for select to authenticated using (public.is_family_member(family_id));
create policy "take a part" on public.family_khatma
  for insert to authenticated with check (user_id = (select auth.uid()) and public.is_family_member(family_id));
create policy "mark own part" on public.family_khatma
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "give back own part" on public.family_khatma
  for delete to authenticated using (user_id = (select auth.uid()) and done_at is null);

revoke all on public.family_khatma from anon;
grant select, insert, update, delete on public.family_khatma to authenticated;
alter publication supabase_realtime add table public.family_khatma;

-- The halaqa: no names, no messages, only how many read with you. Each reader
-- leaves one row, the page they are on, and it is read back only as counts.
create table public.halaqa_seen (
  user_id uuid primary key default auth.uid() references auth.users on delete cascade,
  page int not null check (page between 1 and 604),
  seen_at timestamptz not null default now()
);
alter table public.halaqa_seen enable row level security;
revoke all on public.halaqa_seen from public, anon, authenticated;

-- I'm on this page: returns how many others are on it, and how many read
-- anywhere, in the last few minutes. A page of 0 leaves the halaqa.
create or replace function public.halaqa_here(p_page int)
returns table (here int, everywhere int)
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not signed in'; end if;
  if p_page is null or p_page < 1 then
    delete from public.halaqa_seen s where s.user_id = uid;
    return query select 0, 0;
    return;
  end if;
  insert into public.halaqa_seen (user_id, page, seen_at) values (uid, least(p_page, 604), now())
    on conflict (user_id) do update set page = excluded.page, seen_at = excluded.seen_at;
  delete from public.halaqa_seen s where s.seen_at < now() - interval '1 hour';
  return query
    select
      (count(*) filter (where s.page = least(p_page, 604) and s.user_id <> uid))::int,
      (count(*) filter (where s.user_id <> uid))::int
    from public.halaqa_seen s
    where s.seen_at > now() - interval '3 minutes';
end;
$$;
revoke all on function public.halaqa_here(int) from public, anon;
grant execute on function public.halaqa_here(int) to authenticated;
