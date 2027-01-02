-- Circles: close a gap, and keep the family tables quick with many users.
--
-- The gap: a person may edit their own card in a circle (name, picture), but
-- could change its joining date too. When whoever made the circle has left it,
-- the oldest date keeps it, so any member could make themselves the keeper and
-- take others out (tests/11_gap_before.sql). Now only the name and the picture
-- can be changed; the same goes for cheers (only "seen") and the shared khatma
-- (only "done"). The app never changes anything else.
--
-- The speed: the rules asked "is this person a member?" once for every row in
-- the table. They now ask once per request, "which circles is this person in?",
-- and go straight to those rows. Who sees what does not change.
--
-- No row, column or table is touched. Undo: rollback/20270102100000_circle_safety_undo.sql

revoke update on public.family_members, public.cheers, public.family_khatma from authenticated;
grant update (display_name, avatar) on public.family_members to authenticated;
grant update (seen) on public.cheers to authenticated;
grant update (done_at) on public.family_khatma to authenticated;

-- Rights no rule ever let anyone use. Row rules don't cover TRUNCATE at all.
revoke insert, update, delete on public.families from authenticated;
revoke insert on public.family_members from authenticated;
revoke insert, update on public.circle_requests from authenticated;
revoke delete on public.family_status, public.cheers from authenticated;
revoke truncate, references, trigger on all tables in schema public from authenticated;

-- The circles the person asking is in.
create or replace function public.my_circles()
returns uuid[]
language sql stable security definer set search_path = ''
as $$
  select coalesce(array_agg(m.family_id), '{}') from public.family_members m where m.user_id = (select auth.uid());
$$;
revoke all on function public.my_circles() from public, anon;
grant execute on function public.my_circles() to authenticated;

alter policy "members read their family" on public.families
  using (id = any ((select public.my_circles())::uuid[]));
alter policy "members see each other" on public.family_members
  using (family_id = any ((select public.my_circles())::uuid[]));
alter policy "members read status" on public.family_status
  using (family_id = any ((select public.my_circles())::uuid[]));
alter policy "share own status" on public.family_status
  with check (user_id = (select auth.uid()) and family_id = any ((select public.my_circles())::uuid[]));
alter policy "members read the khatma" on public.family_khatma
  using (family_id = any ((select public.my_circles())::uuid[]));
alter policy "take a part" on public.family_khatma
  with check (user_id = (select auth.uid()) and family_id = any ((select public.my_circles())::uuid[]));

-- Deleting an account looks for the circles it made.
create index if not exists families_created_by_idx on public.families (created_by);
