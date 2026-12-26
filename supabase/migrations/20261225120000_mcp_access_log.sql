-- MCP access log: every assistant tool call leaves a row the user can read
-- (and delete). Tool name + outcome only — never arguments or content.
create table public.mcp_access_log (
  id bigint generated always as identity primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  tool text not null,
  ok boolean not null,
  created_at timestamptz not null default now()
);

alter table public.mcp_access_log enable row level security;

create policy "Own MCP log: select" on public.mcp_access_log
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own MCP log: insert" on public.mcp_access_log
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Own MCP log: delete" on public.mcp_access_log
  for delete to authenticated using ((select auth.uid()) = user_id);

revoke all on public.mcp_access_log from anon;
grant select, insert, delete on public.mcp_access_log to authenticated;

create index mcp_access_log_user_time
  on public.mcp_access_log (user_id, created_at desc);
