-- Undo of 20270102140000_doors_and_hara.sql.
-- Gatherings (clubs and mosque sittings), blocks and reports are deleted with
-- their tables. Families, friends, their members and khatmas stay. Moods and
-- page counts that were emptied don't come back.

delete from public.families where kind in ('club', 'mosque');

alter policy "members read status" on public.family_status using (family_id = any ((select public.my_circles())::uuid[]));
alter policy "share own status" on public.family_status with check (user_id = (select auth.uid()) and family_id = any ((select public.my_circles())::uuid[]));
alter policy "cheer a family member" on public.cheers with check (
    from_user = (select auth.uid())
    and to_user <> (select auth.uid())
    and public.is_family_member(family_id)
    and exists (select 1 from public.family_members m where m.family_id = cheers.family_id and m.user_id = cheers.to_user)
  );
alter policy "members read the khatma" on public.family_khatma using (family_id = any ((select public.my_circles())::uuid[]));
alter policy "take a part" on public.family_khatma with check (user_id = (select auth.uid()) and family_id = any ((select public.my_circles())::uuid[]));
alter policy "members see each other" on public.family_members using (family_id = any ((select public.my_circles())::uuid[]));

drop trigger family_status_promised on public.family_status;
drop trigger family_members_after_leaving on public.family_members;

drop table public.reports, public.people_blocks, public.gathering_coming, public.gatherings, public.hara_people, public.circle_blocks, public.circle_starts, public.knock_keys;

-- the functions as they were
create or replace function public.make_circle_invite(p_family uuid)
returns text
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  abc constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  b bytea;
  c text := '';
begin
  if uid is null then raise exception 'not signed in'; end if;
  if not exists (select 1 from public.family_members m where m.family_id = p_family and m.user_id = uid) then
    raise exception 'not in this circle';
  end if;
  if (select count(*) from public.circle_invites i where i.made_by = uid and i.made_at > now() - interval '1 day') >= 20 then
    raise exception 'too many invites today';
  end if;
  b := decode(replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', ''), 'hex');
  for k in 0..15 loop
    -- skip the version and variant bytes of each uuid
    c := c || substr(abc, get_byte(b, (array[0,1,2,3,4,5,7,9,10,11,16,17,18,19,20,21])[k + 1]) % 32 + 1, 1);
  end loop;
  insert into public.circle_invites (family_id, code_hash, made_by) values (p_family, public.circle_code_hash(c), uid);
  delete from public.circle_invites i where i.family_id = p_family and i.expires_at < now() - interval '7 days';
  return substr(c, 1, 4) || '-' || substr(c, 5, 4) || '-' || substr(c, 9, 4) || '-' || substr(c, 13, 4);
end;
$$;

create or replace function public.ask_to_join_circle(p_code text, p_display_name text, p_avatar text default '🙂')
returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  inv public.circle_invites;
  fam public.families;
  clean text := regexp_replace(upper(coalesce(p_code, '')), '[^A-Z0-9]', '', 'g');
begin
  if uid is null then raise exception 'not signed in'; end if;
  if char_length(trim(coalesce(p_display_name, ''))) not between 1 and 40 then raise exception 'name needed'; end if;
  if (select count(*) from public.circle_code_tries t where t.user_id = uid and not t.ok and t.at > now() - interval '1 hour') >= 8 then
    return jsonb_build_object('status', 'too_many');
  end if;
  if (select count(*) from public.circle_code_tries t where not t.ok and t.at > now() - interval '1 minute') >= 300 then
    return jsonb_build_object('status', 'busy');
  end if;

  select * into inv from public.circle_invites i
    where i.code_hash = public.circle_code_hash(clean) and i.expires_at > now()
      and (i.used_by is null or i.used_by = uid)
    for update;
  if inv.id is null then
    insert into public.circle_code_tries (user_id, ok) values (uid, false);
    delete from public.circle_code_tries t where t.at < now() - interval '1 day';
    if char_length(clean) = 6 and exists (select 1 from public.families f where f.code = clean) then
      return jsonb_build_object('status', 'old_code');
    end if;
    return jsonb_build_object('status', 'not_found');
  end if;

  insert into public.circle_code_tries (user_id, ok) values (uid, true);
  select * into fam from public.families f where f.id = inv.family_id;
  if exists (select 1 from public.family_members m where m.family_id = fam.id and m.user_id = uid) then
    return jsonb_build_object('status', 'already', 'name', fam.name, 'kind', fam.kind);
  end if;
  update public.circle_invites set used_by = uid, used_at = coalesce(used_at, now()) where id = inv.id;
  insert into public.circle_requests (family_id, user_id, display_name, avatar)
    values (fam.id, uid, trim(p_display_name), coalesce(nullif(p_avatar, ''), '🙂'))
    on conflict (family_id, user_id) do update set display_name = excluded.display_name, avatar = excluded.avatar, asked_at = now();
  return jsonb_build_object('status', 'asked', 'name', fam.name, 'kind', fam.kind);
end;
$$;

create or replace function public.answer_circle_request(p_family uuid, p_user uuid, p_yes boolean)
returns void
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  r public.circle_requests;
begin
  if uid is null or public.circle_keeper(p_family) is distinct from uid then raise exception 'only the keeper can answer'; end if;
  delete from public.circle_requests q where q.family_id = p_family and q.user_id = p_user returning * into r;
  if r.user_id is null then raise exception 'no such request'; end if;
  if p_yes then
    insert into public.family_members (family_id, user_id, display_name, avatar)
      values (r.family_id, r.user_id, r.display_name, r.avatar)
      on conflict (family_id, user_id) do nothing;
  end if;
end;
$$;

create or replace function public.create_family(p_name text, p_display_name text, p_avatar text default '🙂')
returns public.families
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  fam public.families;
  c text;
begin
  if uid is null then raise exception 'not signed in'; end if;
  loop
    c := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    exit when not exists (select 1 from public.families f where f.code = c);
  end loop;
  insert into public.families (name, code, created_by) values (trim(p_name), c, uid) returning * into fam;
  insert into public.family_members (family_id, user_id, display_name, avatar)
    values (fam.id, uid, trim(p_display_name), coalesce(p_avatar, '🙂'));
  return fam;
end;
$$;

create or replace function public.create_circle(p_name text, p_display_name text, p_avatar text default '🙂', p_kind text default 'family')
returns public.families
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  fam public.families;
  c text;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if p_kind not in ('family', 'friends') then raise exception 'unknown circle'; end if;
  loop
    c := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    exit when not exists (select 1 from public.families f where f.code = c);
  end loop;
  insert into public.families (name, code, created_by, kind) values (trim(p_name), c, uid, p_kind) returning * into fam;
  insert into public.family_members (family_id, user_id, display_name, avatar)
    values (fam.id, uid, trim(p_display_name), coalesce(p_avatar, '🙂'));
  return fam;
end;
$$;

drop function public.at_the_door(text), public.drop_knock_key(text), public.make_knock_key(), public.report_gathering(text, text, text),
  public.report_person(uuid, uuid, text, text), public.take_report(uuid, uuid, uuid, text, text), public.never_see(uuid, uuid), public.met_in(uuid, uuid, uuid),
  public.who_is_coming(uuid, date), public.say_coming(uuid, date, boolean), public.keep_out_of_circle(uuid, uuid), public.peek_circle_invite(text),
  public.door_says(uuid, uuid), public.invite_for(text, uuid), public.code_tries_left(uuid), public.close_circle_links(uuid), public.make_circle_link(uuid, boolean),
  public.new_invite(uuid, uuid, int, interval), public.change_gathering(uuid, text, text, text, int, text),
  public.start_gathering(text, text, text, text, text, text, text, text, int, text), public.enter_hara(text, boolean, int), public.hara_me(),
  public.new_circle(uuid, text, text, text, text), public.count_a_start(uuid), public.after_leaving(), public.my_unseen(), public.share_only_promised(), public.my_close_circles();

drop table public.circle_invite_uses;
alter table public.circle_requests drop column invited_by;
-- an invite for several can't be one for one person: those stop
delete from public.circle_invites where seats > 1;
alter table public.circle_invites drop column seats, drop column taken;
alter table public.families drop constraint families_kind_check;
alter table public.families add constraint families_kind_check check (kind in ('family', 'friends'));
