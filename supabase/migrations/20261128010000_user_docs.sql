-- Long-lived per-user documents (knowledge library, sports, training plans…).
create table public.user_docs (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  key text not null,
  content jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (user_id, key)
);

alter table public.user_docs enable row level security;

create policy "Own docs: select" on public.user_docs
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own docs: insert" on public.user_docs
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Own docs: update" on public.user_docs
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Own docs: delete" on public.user_docs
  for delete to authenticated using ((select auth.uid()) = user_id);

revoke all on public.user_docs from anon;
grant select, insert, update, delete on public.user_docs to authenticated;
