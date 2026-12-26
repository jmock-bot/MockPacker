-- MockPacker trip creation in one step · run after 007.
--
-- The iOS app creates a trip, its invited travelers and its activities with one
-- call, so a lost connection can't leave half a trip behind. The web app does not
-- use this function, so either can be deployed first.
--
-- The request ID becomes the trip's ID. Sending the same request again returns the
-- trip it already made. Runs with the caller's own rights: row level security and
-- the membership rules in 006 apply to every row. Safe to re-run.

create or replace function public.create_trip(p_request jsonb)
returns uuid language plpgsql security invoker set search_path = public, pg_temp as $$
declare
  v_id uuid := (p_request ->> 'request_id')::uuid;
  t jsonb := p_request -> 'trip';
  v_members jsonb := coalesce(p_request -> 'members', '[]');
  v_activities jsonb := coalesce(p_request -> 'activities', '[]');
begin
  if auth.uid() is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if v_id is null or coalesce(btrim(t ->> 'name'), '') = '' then
    raise exception 'A trip needs a request ID and a name.' using errcode = '22023';
  end if;
  if jsonb_typeof(v_members) <> 'array' or jsonb_array_length(v_members) > 100
     or jsonb_typeof(v_activities) <> 'array' or jsonb_array_length(v_activities) > 200 then
    raise exception 'Too many travelers or activities.' using errcode = '22023';
  end if;
  -- Say so instead of dropping them: these need the new trip's IDs, so they are
  -- saved after it exists.
  if coalesce(p_request -> 'packing_items', '[]') <> '[]'
     or coalesce(p_request -> 'imported_chat', '[]') <> '[]' then
    raise exception 'Add packing items and chat after creating the trip.' using errcode = '22023';
  end if;

  insert into trips (
    id, owner_id, name, trip_type, city, region, country, lodging_type, lodging_name, address,
    depart_location, transport, start_date, end_date, travelers_count, laundry_available, lat, lon, notes
  ) values (
    v_id, auth.uid(), t ->> 'name', (t ->> 'trip_type')::trip_kind, coalesce(t ->> 'city', ''),
    coalesce(t ->> 'region', ''), coalesce(t ->> 'country', ''), t ->> 'lodging_type', t ->> 'lodging_name',
    t ->> 'address', t ->> 'depart_location', t ->> 'transport', (t ->> 'start_date')::date,
    (t ->> 'end_date')::date, jsonb_array_length(v_members) + 1,
    coalesce((t ->> 'laundry_available')::boolean, false), (t ->> 'lat')::double precision,
    (t ->> 'lon')::double precision, t ->> 'notes'
  ) on conflict (id) do nothing;
  if not found then
    if exists (select 1 from trips where id = v_id and owner_id = auth.uid()) then
      return v_id;
    end if;
    raise exception 'That request ID is taken.' using errcode = '23505';
  end if;

  insert into trip_members (trip_id, name, email, role, color)
  select v_id, m ->> 'name', m ->> 'email', (m ->> 'role')::trip_role, m ->> 'color'
  from jsonb_array_elements(v_members) m;

  insert into activities (
    trip_id, name, kind, date, start_time, end_time, location, dress_code, setting, intensity, equipment, notes
  )
  select v_id, a ->> 'name', a ->> 'kind', (a ->> 'date')::date, (a ->> 'start_time')::time,
         (a ->> 'end_time')::time, a ->> 'location', a ->> 'dress_code', a ->> 'setting', a ->> 'intensity',
         a ->> 'equipment', a ->> 'notes'
  from jsonb_array_elements(v_activities) a;

  insert into trip_feed (trip_id, actor_name, kind, message)
  select v_id, name, 'member', 'created the trip'
  from trip_members where trip_id = v_id and user_id = auth.uid();

  return v_id;
end $$;

-- Supabase grants new functions to anon by default.
revoke execute on function public.create_trip(jsonb) from public, anon;
grant execute on function public.create_trip(jsonb) to authenticated;
