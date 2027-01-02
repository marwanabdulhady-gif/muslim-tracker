-- The world halaqa with many readers.
--
-- Every open mushaf asks once a minute "who reads with me?", and each answer
-- counted every reader in the world. Twice the readers meant four times the
-- work. Now people on your page are found through an index, and once more than
-- 500 read at the same time the world count is taken at most every 20 seconds
-- and shared. Below that it stays exact, as today.
--
-- Same two functions, same answers, same privacy: no names.
-- Undo: rollback/20270102110000_halaqa_crowd_undo.sql

create index if not exists halaqa_seen_page_idx on public.halaqa_seen (page);

-- One row: how many read in the world, and when it was counted.
create table public.halaqa_crowd (
  only_row boolean primary key default true check (only_row),
  readers int not null default 0,
  counted_at timestamptz not null default '-infinity'
);
insert into public.halaqa_crowd default values;
alter table public.halaqa_crowd enable row level security;
revoke all on public.halaqa_crowd from public, anon, authenticated;

create or replace function public.halaqa_here(p_page int, p_country text)
returns table (here int, everywhere int, countries text[])
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  flag text := case when upper(coalesce(p_country, '')) ~ '^[A-Z]{2}$' then upper(p_country) end;
  pg int := least(p_page, 604);
  others int;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if p_page is null or p_page < 1 then
    delete from public.halaqa_seen s where s.user_id = uid;
    return query select 0, 0, '{}'::text[];
    return;
  end if;
  insert into public.halaqa_seen (user_id, page, seen_at, country) values (uid, pg, now(), flag)
    on conflict (user_id) do update set page = excluded.page, seen_at = excluded.seen_at, country = excluded.country;

  -- a count of a big crowd, taken by someone a moment ago
  select c.readers into others from public.halaqa_crowd c where c.counted_at > now() - interval '20 seconds';
  if others is null then
    delete from public.halaqa_seen s where s.user_id in (
      select o.user_id from public.halaqa_seen o where o.seen_at < now() - interval '1 hour' for update skip locked);
    select count(*) into others from public.halaqa_seen s where s.user_id <> uid and s.seen_at > now() - interval '3 minutes';
    if others > 500 then
      update public.halaqa_crowd c set readers = others, counted_at = now() where c.counted_at <= now() - interval '20 seconds';
    end if;
  end if;

  return query
    select
      (select count(*) from public.halaqa_seen s where s.page = pg and s.user_id <> uid and s.seen_at > now() - interval '3 minutes')::int,
      others,
      coalesce((select array_agg(f.country) from (
          select o.country from public.halaqa_seen o
          where o.page = pg and o.user_id <> uid and o.country is not null and o.seen_at > now() - interval '3 minutes'
          order by o.seen_at desc limit 11) f), '{}'::text[]);
end;
$$;

-- App versions from before the flags call this one: the same answer without
-- flags, and a flag chosen on a newer phone stays as it was.
create or replace function public.halaqa_here(p_page int)
returns table (here int, everywhere int)
language sql security definer set search_path = ''
as $$
  select h.here, h.everywhere
  from public.halaqa_here(p_page, (select s.country from public.halaqa_seen s where s.user_id = (select auth.uid()))) h;
$$;
