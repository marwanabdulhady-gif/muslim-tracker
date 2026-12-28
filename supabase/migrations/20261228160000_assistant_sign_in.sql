-- Stage 1 of the AI assistants: each person connects an assistant by signing
-- in from it (Supabase's OAuth 2.1 server), sees what it may read and send,
-- reads a log of what it read, and can take it back at any time.
--
-- Three rules hold here, not in the Edge Function:
-- 1. An assistant's token opens nothing by itself. The access-token hook gives
--    tokens issued to an OAuth client the role mcp_client, which has no
--    privileges, so the data API and storage refuse them. Only the "mcp" Edge
--    Function reads with them, through the functions below.
-- 2. What an assistant may read is the parts the person ticked when they
--    connected it (assistant_grants), with the same field list as the links.
-- 3. What an assistant sends never writes to the journal. It waits in
--    assistant_inbox; the app applies it on the phone, where the journal
--    lives, and shows it with a way back. Worship waits for one tap.
--
-- The old secret links (20261226120000) keep working until they expire.

-- 1. The role assistants' tokens carry, with no privileges at all.
do $$
begin
  if not exists (select 1 from pg_catalog.pg_roles where rolname = 'mcp_client') then
    create role mcp_client nologin noinherit;
  end if;
end
$$;
grant mcp_client to authenticator;

-- Custom access token hook: Authentication > Hooks > Customize Access Token.
create or replace function public.oauth_token_role(event jsonb)
returns jsonb
language plpgsql stable
set search_path = ''
as $$
declare
  claims jsonb := event -> 'claims';
  client text := coalesce(nullif(event ->> 'client_id', ''), nullif(claims ->> 'client_id', ''));
begin
  if client is not null then
    claims := jsonb_set(claims, '{role}', '"mcp_client"');
    event := jsonb_set(event, '{claims}', claims);
  end if;
  return event;
end;
$$;
revoke all on function public.oauth_token_role(jsonb) from public, anon, authenticated;
grant execute on function public.oauth_token_role(jsonb) to supabase_auth_admin;

-- 2. What each connected assistant may do.
create table public.assistant_grants (
  user_id uuid not null references auth.users(id) on delete cascade,
  client_id text not null check (char_length(client_id) between 1 and 200),
  name text not null check (char_length(name) between 1 and 60),
  parts text[] not null default '{}' check (parts <@ array['worship', 'tasks', 'body', 'money']),
  can_send boolean not null default false,
  created_at timestamptz not null default now(),
  last_used_at timestamptz,
  used_on date not null default current_date,
  used_count int not null default 0,
  primary key (user_id, client_id)
);
alter table public.assistant_grants enable row level security;
create policy "Own grants: select" on public.assistant_grants
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own grants: delete" on public.assistant_grants
  for delete to authenticated using ((select auth.uid()) = user_id);
create policy "Own grants: update" on public.assistant_grants
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
revoke all on public.assistant_grants from public, anon, authenticated;
grant select (client_id, name, parts, can_send, created_at, last_used_at) on public.assistant_grants to authenticated;
grant update (parts, can_send) on public.assistant_grants to authenticated;
grant delete on public.assistant_grants to authenticated;

-- Called by the consent page, signed in as the person, before it approves.
create or replace function public.grant_assistant(p_client text, p_name text, p_parts text[], p_send boolean)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not signed in'; end if;
  -- an assistant's own token can't give itself more
  if coalesce(auth.jwt() ->> 'client_id', '') <> '' then raise exception 'not allowed'; end if;
  insert into public.assistant_grants (user_id, client_id, name, parts, can_send)
  values (uid, p_client, left(trim(p_name), 60), array(select distinct x from unnest(p_parts) x where x = any(array['worship', 'tasks', 'body', 'money']) order by x), coalesce(p_send, false))
  on conflict (user_id, client_id) do update
    set name = excluded.name, parts = excluded.parts, can_send = excluded.can_send;
end;
$$;
revoke all on function public.grant_assistant(text, text, text[], boolean) from public, anon;
grant execute on function public.grant_assistant(text, text, text[], boolean) to authenticated;

-- 3. What each assistant read, for the person to see. Kept 90 days.
create table public.assistant_reads (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  source text not null,
  tool text not null,
  at timestamptz not null default now()
);
create index assistant_reads_user_idx on public.assistant_reads (user_id, at desc);
alter table public.assistant_reads enable row level security;
create policy "Own reads: select" on public.assistant_reads
  for select to authenticated using ((select auth.uid()) = user_id);
revoke all on public.assistant_reads from public, anon, authenticated;
grant select on public.assistant_reads to authenticated;

-- 4. What assistants sent, waiting for the phone.
create table public.assistant_inbox (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  source text not null,
  item_key text not null check (char_length(item_key) between 1 and 120),
  kind text not null check (kind in ('prayer', 'quran_pages', 'task_done', 'task_add', 'focus', 'sport', 'water', 'note')),
  item jsonb not null,
  day date not null,
  status text not null default 'waiting' check (status in ('waiting', 'applied', 'undone', 'declined')),
  created_at timestamptz not null default now(),
  unique (user_id, item_key)
);
create index assistant_inbox_user_idx on public.assistant_inbox (user_id, status, created_at desc);
alter table public.assistant_inbox enable row level security;
create policy "Own inbox: select" on public.assistant_inbox
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own inbox: update" on public.assistant_inbox
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
revoke all on public.assistant_inbox from public, anon, authenticated;
grant select on public.assistant_inbox to authenticated;
grant update (status) on public.assistant_inbox to authenticated;

-- ---------------------------------------------------------------- reading

-- The day pages for one person, with only the fields of the open parts.
-- Shared by the secret links and the signed-in assistants.
create or replace function public.assistant_days_of(p_user uuid, p_parts text[], p_from date, p_to date)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
begin
  return coalesce((
    select jsonb_agg(
      jsonb_build_object('day', d.day)
      || case when 'worship' = any(p_parts) then jsonb_build_object(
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
      || case when 'tasks' = any(p_parts) then jsonb_build_object(
           'main_task', d.content -> 'mainTask',
           'main_task_done', d.content -> 'mainTaskCompleted',
           'learning', d.content -> 'knowledgeTask',
           'learning_done', d.content -> 'knowledgeCompleted'
         ) else '{}'::jsonb end
      || case when 'body' = any(p_parts) then jsonb_build_object(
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
      where e.user_id = p_user
        and e.date ~ '^\d{4}-\d{2}-\d{2}(_|$)'
        and split_part(e.date, '_', 2) <> 'child'
        and left(e.date, 10) between p_from::text and p_to::text
      order by left(e.date, 10), e.updated_at desc
    ) d
  ), '[]'::jsonb);
end;
$$;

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
  return public.assistant_days_of(link.user_id, link.parts, p_from, p_to);
end;
$$;

-- One month's spending for one person, as totals; notes and shop names stay out.
create or replace function public.assistant_spending_of(p_user uuid, p_month date)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  doc jsonb;
  month text := to_char(p_month, 'YYYY-MM');
begin
  select content into doc from public.user_docs
  where user_id = p_user and key = 'expenses';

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

create or replace function public.assistant_spending(p_token text, p_month date)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  link public.assistant_links;
begin
  if p_month is null then raise exception 'bad range'; end if;
  link := public.assistant_use(p_token);
  if not 'money' = any(link.parts) then raise exception 'part closed'; end if;
  return public.assistant_spending_of(link.user_id, p_month);
end;
$$;

revoke all on function public.assistant_days_of(uuid, text[], date, date) from public, anon, authenticated;
revoke all on function public.assistant_spending_of(uuid, date) from public, anon, authenticated;


-- One use of an assistant's grant: what it may do. At most 300 calls a day.
create or replace function public.assistant_grant_use(p_user uuid, p_client text, p_tool text)
returns public.assistant_grants
language plpgsql security definer set search_path = ''
as $$
declare
  g public.assistant_grants;
begin
  update public.assistant_grants a
  set last_used_at = now(),
      used_count = case when a.used_on = current_date then a.used_count + 1 else 1 end,
      used_on = current_date
  where a.user_id = p_user and a.client_id = p_client
  returning * into g;
  if g.client_id is null then raise exception 'not connected'; end if;
  if g.used_count > 300 then raise exception 'too many reads today'; end if;
  if p_tool is not null then
    insert into public.assistant_reads (user_id, source, tool) values (p_user, g.name, p_tool);
    delete from public.assistant_reads where user_id = p_user and at < now() - interval '90 days';
  end if;
  return g;
end;
$$;

-- What an assistant connected by sign-in may do: its parts and whether it may send.
create or replace function public.assistant_grant_parts(p_user uuid, p_client text)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object('parts', to_jsonb(parts), 'send', can_send, 'name', name)
  from public.assistant_grants where user_id = p_user and client_id = p_client;
$$;

-- The day pages, as the links already return them, for a grant.
create or replace function public.assistant_days_grant(p_user uuid, p_client text, p_from date, p_to date)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  g public.assistant_grants;
begin
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 92 then
    raise exception 'bad range';
  end if;
  g := public.assistant_grant_use(p_user, p_client, 'days');
  if not g.parts && array['worship', 'tasks', 'body'] then raise exception 'part closed'; end if;
  return public.assistant_days_of(p_user, g.parts, p_from, p_to);
end;
$$;

create or replace function public.assistant_spending_grant(p_user uuid, p_client text, p_month date)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  g public.assistant_grants;
begin
  if p_month is null then raise exception 'bad range'; end if;
  g := public.assistant_grant_use(p_user, p_client, 'spending');
  if not 'money' = any(g.parts) then raise exception 'part closed'; end if;
  return public.assistant_spending_of(p_user, p_month);
end;
$$;

-- ---------------------------------------------------------------- sending

-- Takes a list of things an assistant says the person did, each answering for
-- itself: received, already here, or refused with why. One bad item never
-- loses the others; the same key twice is kept once.
create or replace function public.assistant_send(p_user uuid, p_client text, p_items jsonb)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  g public.assistant_grants;
  it jsonb;
  out jsonb := '[]'::jsonb;
  k text;
  kind text;
  d date;
  today_count int;
  inserted int;
begin
  g := public.assistant_grant_use(p_user, p_client, 'send');
  if not g.can_send then raise exception 'sending closed'; end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then raise exception 'no items'; end if;
  if jsonb_array_length(p_items) > 30 then raise exception 'too many items'; end if;
  select count(*) into today_count from public.assistant_inbox where user_id = p_user and created_at > now() - interval '1 day';

  for it in select * from jsonb_array_elements(p_items) loop
    k := left(coalesce(it ->> 'key', ''), 120);
    kind := it ->> 'kind';
    begin
      d := (it ->> 'day')::date;
    exception when others then
      d := null;
    end;
    if k = '' then
      out := out || jsonb_build_object('key', null, 'status', 'refused', 'why', 'every item needs its own key');
    elsif kind is null or not kind = any(array['prayer', 'quran_pages', 'task_done', 'task_add', 'focus', 'sport', 'water', 'note']) then
      out := out || jsonb_build_object('key', k, 'status', 'refused', 'why', 'unknown kind');
    elsif d is null or d < current_date - 7 or d > current_date + 1 then
      out := out || jsonb_build_object('key', k, 'status', 'refused', 'why', 'day must be YYYY-MM-DD, within the last week; ask the person which day if unsure');
    elsif (kind in ('prayer', 'quran_pages') and not 'worship' = any(g.parts))
       or (kind in ('task_done', 'task_add', 'focus', 'note') and not 'tasks' = any(g.parts))
       or (kind in ('sport', 'water') and not 'body' = any(g.parts)) then
      out := out || jsonb_build_object('key', k, 'status', 'refused', 'why', 'the person did not open this part');
    elsif today_count >= 200 then
      out := out || jsonb_build_object('key', k, 'status', 'refused', 'why', 'too many items today');
    else
      insert into public.assistant_inbox (user_id, source, item_key, kind, item, day)
      values (p_user, g.name, k, kind, it - 'key' - 'kind' - 'day', d)
      on conflict (user_id, item_key) do nothing;
      get diagnostics inserted = row_count;
      today_count := today_count + inserted;
      out := out || jsonb_build_object('key', k, 'status', case when inserted = 1 then 'received' else 'already' end);
    end if;
  end loop;
  return out;
end;
$$;

-- Only the Edge Function (service role) calls these.
revoke all on function public.assistant_grant_use(uuid, text, text) from public, anon, authenticated;
revoke all on function public.assistant_grant_parts(uuid, text) from public, anon, authenticated;
revoke all on function public.assistant_days_grant(uuid, text, date, date) from public, anon, authenticated;
revoke all on function public.assistant_spending_grant(uuid, text, date) from public, anon, authenticated;
revoke all on function public.assistant_send(uuid, text, jsonb) from public, anon, authenticated;
grant execute on function public.assistant_grant_parts(uuid, text) to service_role;
grant execute on function public.assistant_days_grant(uuid, text, date, date) to service_role;
grant execute on function public.assistant_spending_grant(uuid, text, date) to service_role;
grant execute on function public.assistant_send(uuid, text, jsonb) to service_role;
