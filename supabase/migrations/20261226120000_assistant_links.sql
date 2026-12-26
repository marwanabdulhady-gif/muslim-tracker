-- Lets a user open a small, read-only window on their own journal to an AI
-- assistant (Claude, ChatGPT...) through the "mcp" Edge Function.
--
-- Each link is a long random secret. Only its hash is stored, it opens only
-- the parts the user ticked, it expires, and deleting the row closes it at
-- once. What may leave is decided here, field by field, not in the function:
-- reflections, mood, relatives, family, notes on spending, settings and the
-- children's pages are never returned, whatever was ticked.

create table public.assistant_links (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  label text not null check (char_length(label) between 1 and 40),
  token_hash bytea not null unique,
  parts text[] not null check (
    cardinality(parts) between 1 and 4
    and parts <@ array['worship', 'tasks', 'body', 'money']
  ),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '90 days',
  last_used_at timestamptz,
  used_on date not null default current_date,
  used_count int not null default 0
);
create index assistant_links_user_idx on public.assistant_links (user_id);

alter table public.assistant_links enable row level security;

create policy "Own links: select" on public.assistant_links
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own links: delete" on public.assistant_links
  for delete to authenticated using ((select auth.uid()) = user_id);

-- The hash is not readable, and links are made only by the function below.
revoke all on public.assistant_links from public, anon, authenticated;
grant select (id, user_id, label, parts, created_at, expires_at, last_used_at)
  on public.assistant_links to authenticated;
grant delete on public.assistant_links to authenticated;

-- Makes a link and returns its secret, the only time it is ever shown.
create or replace function public.create_assistant_link(p_label text, p_parts text[])
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  secret text;
begin
  if uid is null then raise exception 'not signed in'; end if;
  -- One at a time per user, so the limit holds.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(uid::text, 0));
  delete from public.assistant_links where user_id = uid and expires_at <= now();
  if (select count(*) from public.assistant_links where user_id = uid) >= 5 then
    raise exception 'too many links';
  end if;
  -- Two random UUIDs: 244 random bits.
  secret := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
  insert into public.assistant_links (user_id, label, token_hash, parts)
  values (
    uid,
    trim(p_label),
    sha256(convert_to(secret, 'UTF8')),
    array(select distinct x from unnest(p_parts) x order by x)
  );
  return secret;
end;
$$;
revoke all on function public.create_assistant_link(text, text[]) from public, anon;
grant execute on function public.create_assistant_link(text, text[]) to authenticated;

-- What a link opens, or null if it doesn't work any more. Reads nothing else.
create or replace function public.assistant_parts(p_token text)
returns text[]
language sql stable security definer set search_path = ''
as $$
  select parts from public.assistant_links
  where token_hash = sha256(convert_to(p_token, 'UTF8')) and expires_at > now();
$$;

-- Counts one use of a link and returns it. At most 300 reads a day each.
create or replace function public.assistant_use(p_token text)
returns public.assistant_links
language plpgsql security definer set search_path = ''
as $$
declare
  link public.assistant_links;
begin
  update public.assistant_links l
  set last_used_at = now(),
      used_count = case when l.used_on = current_date then l.used_count + 1 else 1 end,
      used_on = current_date
  where l.token_hash = sha256(convert_to(p_token, 'UTF8')) and l.expires_at > now()
  returning * into link;
  if link.id is null then raise exception 'link closed'; end if;
  if link.used_count > 300 then raise exception 'too many reads today'; end if;
  return link;
end;
$$;

-- The days a link may see, with only the fields of the parts it opens.
create or replace function public.assistant_days(p_token text, p_from date, p_to date)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  link public.assistant_links;
begin
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 92 then
    raise exception 'bad range';
  end if;
  link := public.assistant_use(p_token);
  if not link.parts && array['worship', 'tasks', 'body'] then raise exception 'part closed'; end if;

  return coalesce((
    select jsonb_agg(
      jsonb_build_object('day', d.day)
      || case when 'worship' = any(link.parts) then jsonb_build_object(
           'prayers_ticked', (
             select coalesce(jsonb_agg(n.name order by n.ord), '[]'::jsonb)
             from unnest(array['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) with ordinality n(name, ord)
             where d.content -> 'prayerStatus' -> n.name -> 'fard' = 'true'::jsonb
           ),
           'prayers_on_time', (
             select coalesce(jsonb_agg(n.name order by n.ord), '[]'::jsonb)
             from unnest(array['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) with ordinality n(name, ord)
             where d.content -> 'prayerStatus' -> n.name -> 'onTime' = 'true'::jsonb
           ),
           'azkar_ticked', (
             select coalesce(jsonb_agg(n.name order by n.ord), '[]'::jsonb)
             from unnest(array['morning', 'evening', 'sleep']) with ordinality n(name, ord)
             where d.content -> 'azkar' -> n.name = 'true'::jsonb
           ),
           'quran_pages', d.content -> 'quranPages',
           'quran_surah', d.content -> 'quranSurah',
           'salawat', d.content -> 'salawatCount'
         ) else '{}'::jsonb end
      || case when 'tasks' = any(link.parts) then jsonb_build_object(
           'main_task', d.content -> 'mainTask',
           'main_task_done', d.content -> 'mainTaskCompleted',
           'learning', d.content -> 'knowledgeTask',
           'learning_done', d.content -> 'knowledgeCompleted'
         ) else '{}'::jsonb end
      || case when 'body' = any(link.parts) then jsonb_build_object(
           'water_glasses', d.content -> 'waterIntake',
           'exercise', d.content -> 'fitnessActivity',
           'exercise_minutes', d.content -> 'fitnessDuration'
         ) else '{}'::jsonb end
      order by d.day
    )
    from (
      -- "date" holds "2026-12-26_adultMale_<account>": a day can have a page
      -- per profile. Take the adult page written last.
      select distinct on (left(e.date, 10)) left(e.date, 10) as day, e.content
      from public.daily_entries e
      where e.user_id = link.user_id
        and e.date ~ '^\d{4}-\d{2}-\d{2}(_|$)'
        and split_part(e.date, '_', 2) <> 'child'
        and left(e.date, 10) between p_from::text and p_to::text
      order by left(e.date, 10), e.updated_at desc
    ) d
  ), '[]'::jsonb);
end;
$$;

-- One month's spending, as totals. Notes and shop names stay out.
create or replace function public.assistant_spending(p_token text, p_month date)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  link public.assistant_links;
  doc jsonb;
  month text := to_char(p_month, 'YYYY-MM');
begin
  if p_month is null then raise exception 'bad range'; end if;
  link := public.assistant_use(p_token);
  if not 'money' = any(link.parts) then raise exception 'part closed'; end if;

  select content into doc from public.user_docs
  where user_id = link.user_id and key = 'expenses';

  return (
    with items as (
      select i ->> 'day' as day,
             coalesce(i ->> 'category', 'other') as category,
             (i ->> 'amount')::numeric as amount
      from jsonb_array_elements(
        case when jsonb_typeof(doc -> 'items') = 'array' then doc -> 'items' else '[]'::jsonb end
      ) i
      where left(i ->> 'day', 7) = month and jsonb_typeof(i -> 'amount') = 'number'
    )
    select jsonb_build_object(
      'month', month,
      'currency', coalesce(doc ->> 'currency', 'SAR'),
      'total', coalesce((select round(sum(amount), 2) from items), 0),
      'entries', (select count(*) from items),
      'by_category', coalesce((
        select jsonb_object_agg(c.category, c.total)
        from (select category, round(sum(amount), 2) as total from items group by category) c
      ), '{}'::jsonb),
      'by_day', coalesce((
        select jsonb_object_agg(c.day, c.total)
        from (select day, round(sum(amount), 2) as total from items group by day) c
      ), '{}'::jsonb),
      'monthly_budget', nullif(coalesce((doc ->> 'monthlyBudget')::numeric, 0), 0)
    )
  );
end;
$$;

-- Only the Edge Function (service role) may ask with a link.
revoke all on function public.assistant_parts(text) from public, anon, authenticated;
revoke all on function public.assistant_use(text) from public, anon, authenticated;
revoke all on function public.assistant_days(text, date, date) from public, anon, authenticated;
revoke all on function public.assistant_spending(text, date) from public, anon, authenticated;
grant execute on function public.assistant_parts(text) to service_role;
grant execute on function public.assistant_days(text, date, date) to service_role;
grant execute on function public.assistant_spending(text, date) to service_role;
