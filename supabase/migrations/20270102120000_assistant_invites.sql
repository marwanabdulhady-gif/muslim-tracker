-- Connects any assistant with one message. The app makes a one-time code, the
-- assistant trades it for a key of its own, and the key opens nothing until the
-- person taps "open" in the app. The connection itself is an ordinary row in
-- assistant_grants, with client_id 'key:<id>', so reading, sending, the log, the
-- switches and closing (20261228160000_assistant_sign_in.sql) work as before.

create table public.assistant_invites (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 60),
  parts text[] not null check (cardinality(parts) >= 1 and parts <@ array['worship', 'tasks', 'body', 'money']),
  can_send boolean not null default false,
  code_hash bytea unique,                  -- emptied once it is used
  code_until timestamptz not null default now() + interval '10 minutes',
  key_hash bytea unique,                   -- set when the code is traded
  number smallint,                         -- shown in the app and told by the assistant
  knocked_at timestamptz,
  opened_at timestamptz,
  closed_at timestamptz,
  created_at timestamptz not null default now()
);
create index assistant_invites_user_idx on public.assistant_invites (user_id, created_at desc);
alter table public.assistant_invites enable row level security;
create policy "Own invites: select" on public.assistant_invites
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own invites: delete" on public.assistant_invites
  for delete to authenticated using ((select auth.uid()) = user_id);
revoke all on public.assistant_invites from public, anon, authenticated;
grant select (id, user_id, name, parts, can_send, code_until, number, knocked_at, opened_at, closed_at, created_at)
  on public.assistant_invites to authenticated;
grant delete on public.assistant_invites to authenticated;

-- The signed-in person, never an assistant's own token.
create function public.assistant_owner() returns uuid
language plpgsql stable set search_path = '' as $$
begin
  if auth.uid() is null or coalesce(auth.jwt() ->> 'client_id', '') <> '' then raise exception 'not allowed'; end if;
  return auth.uid();
end; $$;

-- Makes the code for the message: 12 letters and digits, 60 random bits.
create function public.create_assistant_invite(p_name text, p_parts text[], p_send boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := public.assistant_owner();
  abc constant text := '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  raw bytea := sha256(convert_to(gen_random_uuid()::text || gen_random_uuid()::text, 'UTF8'));
  code text := '';
  inv public.assistant_invites;
begin
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(uid::text, 1));
  delete from public.assistant_invites i where i.user_id = uid and (
    (i.opened_at is null and i.created_at < now() - interval '1 day') or i.closed_at < now() - interval '1 day');
  if (select count(*) from public.assistant_invites i where i.user_id = uid and i.closed_at is null) >= 10 then
    raise exception 'too many assistants';
  end if;
  for i in 0..11 loop code := code || substr(abc, get_byte(raw, i) % 32 + 1, 1); end loop;
  insert into public.assistant_invites (user_id, name, parts, can_send, code_hash)
  values (uid, left(trim(p_name), 60), array(select distinct x from unnest(p_parts) x order by x), coalesce(p_send, false),
          sha256(convert_to(code, 'UTF8')))
  returning * into inv;
  return jsonb_build_object('id', inv.id, 'until', inv.code_until,
    'code', substr(code, 1, 4) || '-' || substr(code, 5, 4) || '-' || substr(code, 9, 4));
end; $$;

-- The assistant hands in the code and gets its key, once. Null if the code is
-- wrong, used or late: one answer for all three.
create function public.assistant_knock(p_code text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  secret text := 'wanas_' || replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
  n smallint := 10 + get_byte(sha256(convert_to(gen_random_uuid()::text, 'UTF8')), 0) % 90;
  hit uuid;
begin
  update public.assistant_invites i
  set code_hash = null, key_hash = sha256(convert_to(secret, 'UTF8')), number = n, knocked_at = now()
  where i.code_hash = sha256(convert_to(upper(regexp_replace(coalesce(p_code, ''), '[^0-9A-Za-z]', '', 'g')), 'UTF8'))
    and i.code_until > now()
  returning i.id into hit;
  if hit is null then return null; end if;
  return jsonb_build_object('key', secret, 'number', n);
end; $$;

-- The person's tap. Also brings back one closed in the last ten minutes.
create function public.open_assistant(p_id uuid, p_parts text[], p_send boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := public.assistant_owner();
  inv public.assistant_invites;
begin
  update public.assistant_invites i set opened_at = coalesce(i.opened_at, now()), closed_at = null
  where i.id = p_id and i.user_id = uid and i.key_hash is not null
    and (i.opened_at is not null or i.knocked_at > now() - interval '1 day')
    and (i.closed_at is null or i.closed_at > now() - interval '10 minutes')
  returning * into inv;
  if inv.id is null then raise exception 'nobody at the door'; end if;
  insert into public.assistant_grants (user_id, client_id, name, parts, can_send)
  values (uid, 'key:' || inv.id, inv.name, array(select distinct x from unnest(p_parts) x order by x), coalesce(p_send, false))
  on conflict (user_id, client_id) do update set parts = excluded.parts, can_send = excluded.can_send;
end; $$;

-- "It asked me for a key": for assistants with their own safe box for keys.
-- Burns the code, opens at once (the person is here), and shows the key once.
create function public.assistant_key_for(p_id uuid)
returns text language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := public.assistant_owner();
  secret text := 'wanas_' || replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
  inv public.assistant_invites;
begin
  update public.assistant_invites i
  set code_hash = null, key_hash = sha256(convert_to(secret, 'UTF8')), knocked_at = now()
  where i.id = p_id and i.user_id = uid and i.knocked_at is null and i.created_at > now() - interval '1 day'
  returning * into inv;
  if inv.id is null then raise exception 'nobody at the door'; end if;
  perform public.open_assistant(inv.id, inv.parts, inv.can_send);
  return secret;
end; $$;

-- Who a key belongs to. Null while shut, after closing, or unused for 90 days.
create function public.assistant_key_who(p_key text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  inv public.assistant_invites;
begin
  select * into inv from public.assistant_invites i
  where i.key_hash = sha256(convert_to(p_key, 'UTF8'));
  if inv.id is null then return null; end if;
  delete from public.assistant_grants g
  where g.user_id = inv.user_id and g.client_id = 'key:' || inv.id
    and greatest(g.created_at, coalesce(g.last_used_at, g.created_at)) < now() - interval '90 days';
  if exists (select 1 from public.assistant_grants g where g.user_id = inv.user_id and g.client_id = 'key:' || inv.id) then
    return jsonb_build_object('state', 'open', 'user', inv.user_id, 'client', 'key:' || inv.id);
  end if;
  return jsonb_build_object('state', case when inv.opened_at is null then 'waiting' else 'closed' end);
end; $$;

-- Closing is deleting the grant, as today; the key stops in the same moment.
create function public.assistant_grant_closed() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.assistant_invites i set closed_at = now()
  where i.user_id = old.user_id and 'key:' || i.id = old.client_id;
  return old;
end; $$;
create trigger assistant_grant_closed after delete on public.assistant_grants
  for each row when (old.client_id like 'key:%') execute function public.assistant_grant_closed();

revoke all on function public.assistant_owner(), public.create_assistant_invite(text, text[], boolean),
  public.assistant_knock(text), public.open_assistant(uuid, text[], boolean), public.assistant_key_for(uuid),
  public.assistant_key_who(text), public.assistant_grant_closed() from public, anon, authenticated;
grant execute on function public.create_assistant_invite(text, text[], boolean), public.open_assistant(uuid, text[], boolean),
  public.assistant_key_for(uuid) to authenticated;
grant execute on function public.assistant_knock(text), public.assistant_key_who(text) to service_role;
