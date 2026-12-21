-- AI coach: who may use it, and how much they used each day.

create table public.ai_access (
  user_id uuid primary key references auth.users on delete cascade,
  enabled boolean not null default true,
  daily_limit int not null default 40 check (daily_limit between 0 and 1000),
  created_at timestamptz not null default now()
);

create table public.ai_usage (
  user_id uuid not null references auth.users on delete cascade,
  day date not null,
  calls int not null default 0,
  input_tokens bigint not null default 0,
  output_tokens bigint not null default 0,
  primary key (user_id, day)
);

alter table public.ai_access enable row level security;
alter table public.ai_usage enable row level security;

-- people can see their own access and usage; only the server (service role) writes
create policy "see own ai access" on public.ai_access
  for select to authenticated using (user_id = (select auth.uid()));
create policy "see own ai usage" on public.ai_usage
  for select to authenticated using (user_id = (select auth.uid()));

revoke all on public.ai_access, public.ai_usage from anon;
revoke insert, update, delete on public.ai_access, public.ai_usage from authenticated;
grant select on public.ai_access, public.ai_usage to authenticated;

-- the app asks this to decide whether to show AI features
create or replace function public.has_ai_access()
returns boolean
language sql stable security invoker set search_path = ''
as $$
  select coalesce((select a.enabled from public.ai_access a where a.user_id = (select auth.uid())), false);
$$;
revoke all on function public.has_ai_access() from public, anon;
grant execute on function public.has_ai_access() to authenticated;

-- counts one AI call (server only)
create or replace function public.ai_record_usage(p_user uuid, p_in bigint, p_out bigint)
returns void
language sql security invoker set search_path = ''
as $$
  insert into public.ai_usage (user_id, day, calls, input_tokens, output_tokens)
  values (p_user, current_date, 1, p_in, p_out)
  on conflict (user_id, day) do update
    set calls = public.ai_usage.calls + 1,
        input_tokens = public.ai_usage.input_tokens + excluded.input_tokens,
        output_tokens = public.ai_usage.output_tokens + excluded.output_tokens;
$$;
revoke all on function public.ai_record_usage(uuid, bigint, bigint) from public, anon, authenticated;
grant execute on function public.ai_record_usage(uuid, bigint, bigint) to service_role;

-- Access is granted per user with a row in ai_access (added by hand, not in this file).
