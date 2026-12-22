-- Lets a signed-in user delete their own account and everything stored for it.
-- All their rows (days, points, documents, family membership, cheers, AI usage)
-- reference auth.users with "on delete cascade", so they go with the account.

create or replace function public.delete_my_account()
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not signed in'; end if;

  -- A family belongs to all its members: hand it to the longest-standing other
  -- member, so it isn't deleted along with the person who created it.
  update public.families f
  set created_by = (
    select m.user_id from public.family_members m
    where m.family_id = f.id and m.user_id <> uid
    order by m.joined_at, m.user_id
    limit 1
  )
  where f.created_by = uid
    and exists (select 1 from public.family_members m where m.family_id = f.id and m.user_id <> uid);

  delete from auth.users where id = uid;
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
