-- STAGING/LOCAL ONLY. Transactional regression against migrations 001–007.
-- Invoke psql against a verified disposable project, passing -v stage_confirmed=on.
-- This script intentionally refuses to execute without that explicit flag.
\set ON_ERROR_STOP on
\if :{?stage_confirmed}
\else
  \echo 'Refusing to run: verify disposable project and pass -v stage_confirmed=on'
  \quit
\endif
\if :stage_confirmed
\else
  \echo 'Refusing to run: stage_confirmed is not on'
  \quit
\endif

begin;
-- Identifiers are deliberately synthetic, fixed and transactionally removed.
insert into auth.users(id,aud,role,email,raw_app_meta_data,raw_user_meta_data)
values
 ('10000000-0000-4000-8000-000000000001','authenticated','authenticated','mp-owner@example.invalid','{}','{"display_name":"Fixture Owner"}'),
 ('10000000-0000-4000-8000-000000000002','authenticated','authenticated','mp-organizer@example.invalid','{}','{"display_name":"Fixture Organizer"}'),
 ('10000000-0000-4000-8000-000000000003','authenticated','authenticated','mp-traveler@example.invalid','{}','{"display_name":"Fixture Traveler"}'),
 ('10000000-0000-4000-8000-000000000004','authenticated','authenticated','mp-viewer@example.invalid','{}','{"display_name":"Fixture Viewer"}'),
 ('10000000-0000-4000-8000-000000000005','authenticated','authenticated','mp-outsider@example.invalid','{}','{"display_name":"Fixture Outsider"}');
insert into public.trips(id,owner_id,name,start_date,end_date)
values ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','Fixture Trip','2027-02-01','2027-02-04'),
       ('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000001','Fixture Private Trip','2027-02-01','2027-02-04');
insert into public.trip_members(id,trip_id,user_id,name,role,joined)
values
 ('30000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','Fixture Organizer','organizer',true),
 ('30000000-0000-4000-8000-000000000003','20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000003','Fixture Traveler','traveler',true),
 ('30000000-0000-4000-8000-000000000004','20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000004','Fixture Viewer','viewer',true),
 ('30000000-0000-4000-8000-000000000006','20000000-0000-4000-8000-000000000001',null,'Fixture Invite','traveler',false),
 ('30000000-0000-4000-8000-000000000007','20000000-0000-4000-8000-000000000001',null,'Fixture Expired Invite','organizer',false);
update public.trip_members set invite_expires_at=now()-interval '1 day' where id='30000000-0000-4000-8000-000000000007';
update public.trip_invites set code='fixture-expired-code' where member_id='30000000-0000-4000-8000-000000000007';
insert into public.packing_items(id,trip_id,name,packed)
values ('40000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','Fixture Packing',false),
       ('40000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','Fixture Private Packing',false);

-- Viewer reads own trip, cannot update or obtain an invitation.
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000004',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
do $$
declare changed integer;
begin
  if (select count(*) from public.packing_items where id='40000000-0000-4000-8000-000000000001') <> 1 then raise exception 'viewer cannot read own trip'; end if;
  if exists(select 1 from public.packing_items where id='40000000-0000-4000-8000-000000000002') then raise exception 'viewer read cross-trip data'; end if;
  update public.packing_items set packed=true where id='40000000-0000-4000-8000-000000000001';
  get diagnostics changed = row_count;
  if changed <> 0 then raise exception 'viewer updated packing'; end if;
  begin
    perform public.trip_invite_code('30000000-0000-4000-8000-000000000006');
    raise exception 'TEST_FAILURE viewer fetched code' using errcode='XX000';
  exception when raise_exception or insufficient_privilege then null;
  end;
end $$;

-- Outsider cannot read trip items or private invitation table.
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000005',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
do $$
begin
  if exists(select 1 from public.packing_items where id='40000000-0000-4000-8000-000000000001') then raise exception 'nonmember read a trip item'; end if;
  begin
    perform public.redeem_trip_invite('fixture-expired-code');
    raise exception 'TEST_FAILURE expired invite redeemed' using errcode='XX000';
  exception when raise_exception or insufficient_privilege then null;
  end;
  begin
    perform 1 from public.trip_invites where member_id='30000000-0000-4000-8000-000000000006';
    raise exception 'TEST_FAILURE direct invite-table access' using errcode='XX000';
  exception when insufficient_privilege then null;
  end;
end $$;

-- Organizer can get invite, cannot assign another user's identity or remove owner.
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
do $$
begin
  if coalesce(length(public.trip_invite_code('30000000-0000-4000-8000-000000000006')),0) = 0 then raise exception 'organizer invite missing'; end if;
  perform set_config('mockpacker.fixture_rotated_invite',public.trip_invite_code('30000000-0000-4000-8000-000000000007'),true);
  if current_setting('mockpacker.fixture_rotated_invite') in ('','fixture-expired-code') or not exists(select 1 from public.trip_members where id='30000000-0000-4000-8000-000000000007' and invite_expires_at>now()) then raise exception 'expired invite did not renew'; end if;
  begin
    update public.trip_members set user_id='10000000-0000-4000-8000-000000000005',joined=true
      where id='30000000-0000-4000-8000-000000000006';
    raise exception 'TEST_FAILURE direct membership claim' using errcode='XX000';
  exception when raise_exception or insufficient_privilege then null;
  end;
  begin
    delete from public.trip_members where trip_id='20000000-0000-4000-8000-000000000001' and user_id='10000000-0000-4000-8000-000000000001';
    if not exists(select 1 from public.trip_members where trip_id='20000000-0000-4000-8000-000000000001' and user_id='10000000-0000-4000-8000-000000000001') then
      raise exception 'TEST_FAILURE owner removed' using errcode='XX000';
    end if;
  exception when raise_exception or insufficient_privilege then null;
  end;
  begin
    update public.trips set owner_id='10000000-0000-4000-8000-000000000002' where id='20000000-0000-4000-8000-000000000001';
    raise exception 'TEST_FAILURE ownership escalation' using errcode='XX000';
  exception when raise_exception or insufficient_privilege then null;
  end;
end $$;

-- Traveler legitimate packed update and chat author can send; impersonation and invalid links denied.
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
do $$
declare changed integer;
begin
  update public.packing_items set packed=true where id='40000000-0000-4000-8000-000000000001';
  get diagnostics changed = row_count;
  if changed <> 1 then raise exception 'traveler packing update failed'; end if;
  insert into public.chat_messages(trip_id,author_id,author_name,body,kind)
  values ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000003','Fake Name','Fixture legit chat','message');
  if not exists(select 1 from public.chat_messages where trip_id='20000000-0000-4000-8000-000000000001' and body='Fixture legit chat' and author_name='Fixture Traveler') then raise exception 'sender stamp failed'; end if;
  begin
    insert into public.chat_messages(trip_id,author_id,author_name,body,kind)
    values ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','Spoof','Fixture rejected','message');
    raise exception 'TEST_FAILURE impersonation accepted' using errcode='XX000';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.packing_items set product_url='javascript:fixture' where id='40000000-0000-4000-8000-000000000001';
    raise exception 'TEST_FAILURE unsafe URL accepted' using errcode='XX000';
  exception when check_violation then null;
  end;
  begin
    perform public.import_trip_chat('20000000-0000-4000-8000-000000000001','[{"author_name":"Fixture","body":"Not authorized"}]'::jsonb);
    raise exception 'TEST_FAILURE traveler import succeeded' using errcode='XX000';
  exception when raise_exception or insufficient_privilege then null;
  end;
end $$;

-- Existing viewer reopening an organizer invite must not acquire organizer rights.
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000004',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
do $$
begin
  if public.redeem_trip_invite(current_setting('mockpacker.fixture_rotated_invite')) is distinct from '20000000-0000-4000-8000-000000000001'::uuid then raise exception 'viewer reopen failed'; end if;
  if not exists(select 1 from public.trip_members where user_id=auth.uid() and trip_id='20000000-0000-4000-8000-000000000001' and role='viewer') or exists(select 1 from public.trip_members where user_id=auth.uid() and role='organizer') then raise exception 'viewer role changed'; end if;
end $$;

-- A new user may redeem once and reopen their own invite; old code remains invalid.
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000005',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
do $$
begin
  if public.redeem_trip_invite(current_setting('mockpacker.fixture_rotated_invite')) is distinct from '20000000-0000-4000-8000-000000000001'::uuid then raise exception 'new user redeem failed'; end if;
  if public.redeem_trip_invite(current_setting('mockpacker.fixture_rotated_invite')) is distinct from '20000000-0000-4000-8000-000000000001'::uuid then raise exception 'repeat redeem failed'; end if;
  if not exists(select 1 from public.trip_members where user_id=auth.uid() and trip_id='20000000-0000-4000-8000-000000000001' and joined and role='organizer') then raise exception 'redeem did not join expected seat'; end if;
end $$;

-- Owner can import into their empty private trip, but cannot repeat import after it has chat.
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"10000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$
begin
  perform public.import_trip_chat('20000000-0000-4000-8000-000000000002','[{"author_name":"Fixture","body":"Imported line"}]'::jsonb);
  if not exists(select 1 from public.chat_messages where trip_id='20000000-0000-4000-8000-000000000002' and body='Imported line' and author_id is null) then raise exception 'owner import not persisted'; end if;
  begin
    perform public.import_trip_chat('20000000-0000-4000-8000-000000000002','[{"author_name":"Fixture","body":"Duplicate"}]'::jsonb);
    raise exception 'TEST_FAILURE repeated owner import succeeded' using errcode='XX000';
  exception when raise_exception or insufficient_privilege then null;
  end;
end $$;

reset role;
rollback;
\echo 'Stage fixture transaction rolled back; remaining concurrency, storage, Realtime and real-device scenarios require separate tests.'
