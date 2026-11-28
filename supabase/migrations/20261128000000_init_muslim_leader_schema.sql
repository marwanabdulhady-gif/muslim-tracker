-- Schema for the "muslim-leader" Supabase project (applied 2026-11-28).

-- Daily journal entries: one row per user per day/role (the app's id string goes in "date").
create table public.daily_entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  date text not null,
  content jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint daily_entries_user_date_key unique (user_id, date)
);

-- Gamification (XP, streaks, badges): one row per user.
create table public.gamification_stats (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  total_xp integer not null default 0,
  current_streak integer not null default 0,
  longest_streak integer not null default 0,
  badges jsonb not null default '{}'::jsonb,
  last_active_date timestamptz,
  updated_at timestamptz not null default now()
);

-- Row Level Security: everyone can only see and change their own rows.
alter table public.daily_entries enable row level security;
alter table public.gamification_stats enable row level security;

create policy "Own entries: select" on public.daily_entries
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own entries: insert" on public.daily_entries
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Own entries: update" on public.daily_entries
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Own entries: delete" on public.daily_entries
  for delete to authenticated using ((select auth.uid()) = user_id);

create policy "Own stats: select" on public.gamification_stats
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own stats: insert" on public.gamification_stats
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Own stats: update" on public.gamification_stats
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Own stats: delete" on public.gamification_stats
  for delete to authenticated using ((select auth.uid()) = user_id);

-- Only signed-in users reach these tables through the API.
revoke all on public.daily_entries from anon;
revoke all on public.gamification_stats from anon;
grant select, insert, update, delete on public.daily_entries to authenticated;
grant select, insert, update, delete on public.gamification_stats to authenticated;
