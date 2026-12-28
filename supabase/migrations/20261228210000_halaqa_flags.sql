-- The world halaqa's flags: a reader may show their country's flag, chosen by
-- hand in settings, never taken from where they are, and can hide it again.
-- Others on the same page see the flags only: no names, no counts per flag
-- beyond what the seats show. The old one-argument call keeps working.

alter table public.halaqa_seen add column if not exists country text check (country ~ '^[A-Z]{2}$');

create or replace function public.halaqa_here(p_page int, p_country text)
returns table (here int, everywhere int, countries text[])
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  flag text := case when upper(coalesce(p_country, '')) ~ '^[A-Z]{2}$' then upper(p_country) end;
  pg int := least(p_page, 604);
begin
  if uid is null then raise exception 'not signed in'; end if;
  if p_page is null or p_page < 1 then
    delete from public.halaqa_seen s where s.user_id = uid;
    return query select 0, 0, '{}'::text[];
    return;
  end if;
  insert into public.halaqa_seen (user_id, page, seen_at, country) values (uid, pg, now(), flag)
    on conflict (user_id) do update set page = excluded.page, seen_at = excluded.seen_at, country = excluded.country;
  delete from public.halaqa_seen s where s.seen_at < now() - interval '1 hour';
  return query
    select
      (count(*) filter (where s.page = pg and s.user_id <> uid))::int,
      (count(*) filter (where s.user_id <> uid))::int,
      coalesce((select array_agg(f.country) from (
          select o.country from public.halaqa_seen o
          where o.page = pg and o.user_id <> uid and o.country is not null and o.seen_at > now() - interval '3 minutes'
          order by o.seen_at desc limit 11) f), '{}'::text[])
    from public.halaqa_seen s
    where s.seen_at > now() - interval '3 minutes';
end;
$$;
revoke all on function public.halaqa_here(int, text) from public, anon;
grant execute on function public.halaqa_here(int, text) to authenticated;
