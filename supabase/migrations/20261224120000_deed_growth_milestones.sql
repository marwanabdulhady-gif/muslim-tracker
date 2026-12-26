-- Texts-based gamification growth (سنبلة / فسيلة / حبة→سبع سنابل).
-- Design only: stages are derived on-device from total_xp/level; badges
-- jsonb already stores stage_* unlocks — no breaking schema change.
-- Optional future table for richer milestone history (safe to run twice
-- only after confirming; currently NOT applied by the app yet).

create table if not exists public.deed_milestones (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  stage text not null,           -- seed | shoot | sprout | ear | palm
  level integer not null,
  unlocked_at timestamptz not null default now(),
  note text,
  unique (user_id, stage)
);

alter table public.deed_milestones enable row level security;

create policy "Own milestones: select" on public.deed_milestones
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own milestones: insert" on public.deed_milestones
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Own milestones: delete" on public.deed_milestones
  for delete to authenticated using ((select auth.uid()) = user_id);

revoke all on public.deed_milestones from anon;
grant select, insert, delete on public.deed_milestones to authenticated;
