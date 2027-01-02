-- Undo 20261228200000_circle_invites: back to the six-letter code.
-- Members who joined through an invite stay in their circles.
begin;
drop function if exists public.remove_circle_member(uuid, uuid);
drop function if exists public.answer_circle_request(uuid, uuid, boolean);
drop function if exists public.ask_to_join_circle(text, text, text);
drop function if exists public.make_circle_invite(uuid);
alter publication supabase_realtime drop table public.circle_requests;
drop table if exists public.circle_code_tries;
drop table if exists public.circle_requests;
drop table if exists public.circle_invites;
drop function if exists public.circle_code_hash(text);
drop function if exists public.circle_keeper(uuid);
create or replace function public.join_family(p_code text, p_display_name text, p_avatar text default '🙂')
returns public.families
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  fam public.families;
begin
  if uid is null then raise exception 'not signed in'; end if;
  select * into fam from public.families f where f.code = upper(trim(p_code));
  if fam.id is null then raise exception 'family code not found'; end if;
  insert into public.family_members (family_id, user_id, display_name, avatar)
    values (fam.id, uid, trim(p_display_name), coalesce(p_avatar, '🙂'))
    on conflict (family_id, user_id) do update set display_name = excluded.display_name, avatar = excluded.avatar;
  return fam;
end;
$$;
commit;
