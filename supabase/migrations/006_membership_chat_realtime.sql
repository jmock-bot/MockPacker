-- MockPacker membership, invite and chat rules + live sync · run after 005.
--
-- What it does:
--   1. Invite codes move out of trip_members into a table no browser can read.
--      Organizers fetch one code at a time through trip_invite_code().
--   2. Joining a trip only ever happens by redeeming an invite. Organizers can
--      add and edit seats, but not decide which account sits in one.
--   3. Chat messages always carry the sender's own identity. Importing a pasted
--      conversation goes through import_trip_chat().
--   4. Trip tables are published to Supabase Realtime, so changes show up on
--      everyone's screen.
--   5. Trip photos may be up to 15 MB (005 set 5 MB, below many phone photos).
--
-- Deploy the matching web app version FIRST, then run this. That version works
-- against the database both before and after this file; older versions cannot
-- create invite links or import a chat once it has run.
--
-- Safe to re-run. If you ever re-run 001–005 afterwards, re-run this file last:
-- 001 and 005 contain an older redeem_trip_invite(), which would refuse every
-- code until this file puts the current one back.

do $$ begin
  if not exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'trip_members' and column_name = 'invite_expires_at'
  ) then
    raise exception 'Run 005_security_hardening.sql before this file.';
  end if;
end $$;

-- ───────────────────────── 1 · invite codes ─────────────────────────

create table if not exists trip_invites (
  member_id uuid primary key references trip_members (id) on delete cascade,
  code text not null unique
);

-- No policies and no grants: only the security-definer functions below read it.
alter table trip_invites enable row level security;
revoke all on trip_invites from anon, authenticated;

create or replace function public.new_invite_code()
returns text language sql volatile set search_path = public, pg_temp as $$
  select replace(gen_random_uuid()::text, '-', '');
$$;

-- Move existing codes. Links already sent to travelers and viewers keep
-- working. Unused organizer links get a fresh code, because the old one was
-- readable by the whole trip; an organizer has to copy and send the new link.
alter table trip_members alter column invite_code drop default;
alter table trip_members alter column invite_code drop not null;

insert into trip_invites (member_id, code)
select id,
       case when user_id is null and not joined and role in ('owner', 'organizer')
            then public.new_invite_code() else invite_code end
from trip_members
where invite_code is not null
on conflict (member_id) do nothing;

update trip_members set invite_code = null where invite_code is not null;

-- The column stays (always null) so `select *` keeps working in open browsers.
alter table trip_members drop constraint if exists trip_members_invite_code_moved;
alter table trip_members add constraint trip_members_invite_code_moved check (invite_code is null);

-- Every open seat gets a code.
create or replace function public.handle_new_member()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.user_id is null and not new.joined then
    insert into trip_invites (member_id, code) values (new.id, public.new_invite_code())
    on conflict (member_id) do nothing;
  end if;
  return null;
end $$;

drop trigger if exists on_member_created on trip_members;
create trigger on_member_created after insert on trip_members
  for each row execute function public.handle_new_member();

-- The invite code for one open seat, for organizers. An expired code is
-- replaced and gets another 14 days, so "Copy link" always gives a live link.
create or replace function public.trip_invite_code(p_member uuid)
returns text language plpgsql security definer set search_path = public, pg_temp as $$
declare
  m trip_members%rowtype;
  c text;
begin
  select * into m from trip_members where id = p_member for update;
  if m.id is null or not coalesce(public.can_organize(m.trip_id), false) then
    raise exception 'Only organizers can get an invitation link.';
  end if;
  if m.joined or m.user_id is not null then
    raise exception 'That traveler has already joined.';
  end if;

  if m.invite_expires_at < now() then
    update trip_members set invite_expires_at = now() + interval '14 days' where id = m.id;
    update trip_invites set code = public.new_invite_code() where member_id = m.id;
  end if;
  insert into trip_invites (member_id, code) values (m.id, public.new_invite_code())
  on conflict (member_id) do nothing;

  select code into c from trip_invites where member_id = m.id;
  return c;
end $$;

create or replace function public.redeem_trip_invite(p_code text)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare
  m trip_members%rowtype;
begin
  if auth.uid() is null then
    raise exception 'Sign in first.';
  end if;
  select tm.* into m
  from trip_invites i join trip_members tm on tm.id = i.member_id
  where i.code = p_code
  for update of tm;
  if m.id is null then
    raise exception 'That invitation code is not valid.';
  end if;
  -- Reopening your own link just takes you to the trip.
  if m.user_id = auth.uid() then
    return m.trip_id;
  end if;
  if m.user_id is not null or m.joined then
    raise exception 'That invitation was already used by someone else.';
  end if;
  if m.invite_expires_at < now() then
    raise exception 'That invitation has expired — ask the organizer for a new one.';
  end if;
  -- Already on this trip in another seat: keep that seat and its role.
  if exists (
    select 1 from trip_members where trip_id = m.trip_id and user_id = auth.uid()
  ) then
    return m.trip_id;
  end if;
  update trip_members set user_id = auth.uid(), joined = true where id = m.id;
  return m.trip_id;
end $$;

-- ───────────────────────── 2 · membership ─────────────────────────
-- Applies to requests made with a user's own API access. The functions and
-- triggers that manage membership (and cascading deletes) run as the table
-- owner, so they are not affected. Must stay security invoker for that reason.

create or replace function public.members_guard_api()
returns trigger language plpgsql set search_path = public, pg_temp as $$
begin
  if current_user not in ('anon', 'authenticated') then
    return case when tg_op = 'DELETE' then old else new end;
  end if;

  if tg_op = 'INSERT' then
    if new.user_id is not null or new.joined then
      raise exception 'Travelers join a trip by opening their invitation link.';
    end if;
    if new.role = 'owner' then
      raise exception 'A trip has one owner. Invite this traveler with another role.';
    end if;
    new.invite_expires_at := now() + interval '14 days';
    return new;
  end if;

  if tg_op = 'UPDATE' then
    if (new.id, new.trip_id, new.user_id, new.joined, new.invite_expires_at)
       is distinct from (old.id, old.trip_id, old.user_id, old.joined, old.invite_expires_at) then
      raise exception 'Only the name, email, role and color of a traveler can be edited.';
    end if;
    return new;
  end if;

  if exists (select 1 from trips where id = old.trip_id and owner_id = old.user_id) then
    raise exception 'The trip owner cannot be removed from the trip.';
  end if;
  return old;
end $$;

drop trigger if exists members_guard_api_write on trip_members;
create trigger members_guard_api_write
  before insert or update or delete on trip_members
  for each row execute function public.members_guard_api();

-- ───────────────────────── 3 · chat ─────────────────────────
-- Restrictive, so it holds alongside the policy created in 004.

drop policy if exists "chat sender is the author" on chat_messages;
create policy "chat sender is the author" on chat_messages as restrictive for insert
  with check (author_id = auth.uid() and kind = 'message');

-- The name shown on a message is the sender's name on this trip, and its time
-- is the server's. Security invoker, for the same reason as members_guard_api.
create or replace function public.chat_stamp_sender()
returns trigger language plpgsql set search_path = public, pg_temp as $$
begin
  if current_user in ('anon', 'authenticated') then
    new.author_name := coalesce(
      (select nullif(name, '') from trip_members
        where trip_id = new.trip_id and user_id = auth.uid() limit 1),
      (select nullif(display_name, '') from profiles where id = auth.uid()),
      'Someone');
    new.created_at := now();
  end if;
  return new;
end $$;

drop trigger if exists chat_stamp_sender_insert on chat_messages;
create trigger chat_stamp_sender_insert
  before insert on chat_messages
  for each row execute function public.chat_stamp_sender();

-- Seed a new trip's chat from a pasted conversation, oldest line first.
-- p_lines: [{"author_name": "Maya", "body": "..."}, …]. Only the trip owner,
-- only while the chat is empty and nobody else has joined.
create or replace function public.import_trip_chat(p_trip uuid, p_lines jsonb)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare
  n int;
begin
  perform 1 from trips where id = p_trip and owner_id = auth.uid() for update;
  if not found then
    raise exception 'Only the trip owner can import a chat.';
  end if;
  if exists (select 1 from chat_messages where trip_id = p_trip)
     or exists (select 1 from trip_members
                where trip_id = p_trip and joined and user_id is distinct from auth.uid()) then
    raise exception 'A chat can only be imported into a new trip.';
  end if;
  if jsonb_typeof(p_lines) is distinct from 'array' then
    raise exception 'Nothing to import.';
  end if;
  n := jsonb_array_length(p_lines);
  if n > 2000 then
    raise exception 'That chat is too long to import (2000 lines at most).';
  end if;

  insert into chat_messages (trip_id, author_id, author_name, body, kind, created_at)
  select p_trip, null,
         left(coalesce(nullif(l.value ->> 'author_name', ''), 'Imported'), 80),
         left(l.value ->> 'body', 4000), 'message',
         now() - (n - l.ordinality + 1) * interval '1 second'
  from jsonb_array_elements(p_lines) with ordinality l
  where coalesce(l.value ->> 'body', '') <> '';

  insert into chat_messages (trip_id, author_id, author_name, body, kind)
  values (p_trip, null, '', '✨ Trip created by importing a group chat', 'system');
end $$;

-- ───────────────────────── function access ─────────────────────────
-- Supabase grants new functions to anon by default.

revoke execute on function public.new_invite_code() from public, anon, authenticated;
revoke execute on function public.trip_invite_code(uuid) from public, anon;
revoke execute on function public.redeem_trip_invite(text) from public, anon;
revoke execute on function public.import_trip_chat(uuid, jsonb) from public, anon;
grant execute on function public.trip_invite_code(uuid) to authenticated;
grant execute on function public.redeem_trip_invite(text) to authenticated;
grant execute on function public.import_trip_chat(uuid, jsonb) to authenticated;

-- ───────────────────────── 4 · live sync ─────────────────────────
-- The tables TripContext subscribes to. Realtime applies each table's select
-- policy before delivering a change. Full replica identity lets it match a
-- deleted row to its trip. Select policies can't apply to a row that is gone,
-- so for deletes Realtime sends only the row's id.

do $$
declare
  t text;
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;
  foreach t in array array[
    'trip_members', 'activities', 'packing_items', 'outfits', 'themes', 'votes',
    'photos', 'comments', 'reactions', 'shipments', 'trip_feed', 'chat_messages'
  ] loop
    execute format('alter table public.%I replica identity full', t);
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- ───────────────────────── 5 · photo size ─────────────────────────

update storage.buckets set file_size_limit = 15728640 where id = 'trip-photos';
