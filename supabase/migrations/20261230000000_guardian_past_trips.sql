-- Guardians keep seeing the trips that were shared with them after the trip
-- is over (DATABASE_DESIGN.md §8).
--
-- Before: ending a trip revoked every share, so a finished trip vanished from
-- the guardian's "Shared with you" list. Now a share ends only when the
-- traveller stops sharing or the family link is removed. Who may read is
-- otherwise unchanged: only guardians chosen for that trip, through a family
-- link that is still active.

-- 'ended' = completed. 'cancelled' is reserved: no app version sets it yet.
alter table public.trips drop constraint trips_status_check;
alter table public.trips add constraint trips_status_check
  check (status in ('active', 'ended', 'cancelled'));

-- Where the trip starts and goes, when chosen on the map (route preview).
alter table public.trips
  add column origin_lat      double precision check (origin_lat between -90 and 90),
  add column origin_lng      double precision check (origin_lng between -180 and 180),
  add column destination_lat double precision check (destination_lat between -90 and 90),
  add column destination_lng double precision check (destination_lng between -180 and 180),
  add constraint trips_origin_complete
    check ((origin_lat is null) = (origin_lng is null)),
  add constraint trips_destination_complete
    check ((destination_lat is null) = (destination_lng is null));

-- True when the current user owns the trip, or holds a share of it that was
-- not revoked, through an active family link with its owner. Used by the RLS
-- policies on trips and location_points (and so by Realtime).
create or replace function public.can_view_trip(p_trip uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.trips t
    where t.id = p_trip and t.owner_id = auth.uid()
  ) or exists (
    select 1
    from public.trip_shares s
    join public.family_links l on l.id = s.link_id
    join public.trips t on t.id = s.trip_id
    where s.trip_id = p_trip
      and s.guardian_id = auth.uid()
      and s.revoked_at is null
      and l.revoked_at is null
      and l.guardian_id = auth.uid()
      and l.traveller_id = t.owner_id
  )
$$;

-- Ends the trip on the server. Its guardians keep read access.
create or replace function public.end_shared_trip(p_trip uuid, p_ended_at timestamptz)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.trips
     set status = 'ended',
         ended_at = greatest(started_at, least(p_ended_at, now())),
         updated_at = now()
   where id = p_trip and owner_id = auth.uid();
  if not found then
    raise exception 'YB_TRIP_NOT_FOUND: no such trip';
  end if;
end
$$;

-- Trips that already ended were hidden only because they ended. Show them
-- again to the same guardians, if they are still family. Shares that the
-- traveller stopped, or whose link was removed, stay revoked.
update public.trip_shares s
   set revoked_at = null, revoke_reason = null
  from public.family_links l
 where l.id = s.link_id and l.revoked_at is null and s.revoke_reason = 'ended';

-- share_trip also takes the map positions. They have defaults, so app
-- versions that do not send them keep working. (Replaced, not overloaded:
-- PostgREST cannot choose between two versions with the same first names.)
drop function public.share_trip(uuid, text, text, timestamptz, uuid[]);

create function public.share_trip(
  p_trip uuid,
  p_origin text,
  p_destination text,
  p_started_at timestamptz,
  p_guardian_ids uuid[],
  p_origin_lat double precision default null,
  p_origin_lng double precision default null,
  p_destination_lat double precision default null,
  p_destination_lng double precision default null
)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_owner uuid;
  v_status text;
  v_guardian uuid;
  v_link uuid;
  v_count integer := 0;
begin
  if v_uid is null then
    raise exception 'YB_NOT_AUTHENTICATED: sign in first';
  end if;
  if coalesce(cardinality(p_guardian_ids), 0) not between 1 and 20 then
    raise exception 'YB_INVALID_GUARDIANS: choose 1-20 family members';
  end if;
  if p_started_at > now() + interval '5 minutes' then
    raise exception 'YB_INVALID_TIME: start time is in the future';
  end if;

  select owner_id, trips.status into v_owner, v_status
    from public.trips where id = p_trip for update;
  if not found then
    insert into public.trips (id, owner_id, origin_label, destination_label, started_at,
                              origin_lat, origin_lng, destination_lat, destination_lng)
    values (p_trip, v_uid, btrim(p_origin), btrim(p_destination), p_started_at,
            p_origin_lat, p_origin_lng, p_destination_lat, p_destination_lng);
  elsif v_owner <> v_uid then
    -- Same answer as "does not exist": never confirm other people's trip ids.
    raise exception 'YB_TRIP_NOT_FOUND: no such trip';
  elsif v_status <> 'active' then
    raise exception 'YB_TRIP_ENDED: the trip has ended';
  end if;

  -- Validate every guardian before changing anything.
  foreach v_guardian in array p_guardian_ids loop
    if not exists (select 1 from public.family_links l
                   where l.traveller_id = v_uid and l.guardian_id = v_guardian
                     and l.revoked_at is null) then
      raise exception 'YB_NOT_FAMILY: % is not an active family member', v_guardian;
    end if;
  end loop;

  update public.trip_shares set revoked_at = now(), revoke_reason = 'stopped'
   where trip_id = p_trip and revoked_at is null
     and not (guardian_id = any (p_guardian_ids));

  foreach v_guardian in array p_guardian_ids loop
    select l.id into v_link from public.family_links l
     where l.traveller_id = v_uid and l.guardian_id = v_guardian and l.revoked_at is null;
    insert into public.trip_shares (trip_id, guardian_id, link_id)
    values (p_trip, v_guardian, v_link)
    on conflict (trip_id, guardian_id) do update
      set link_id = excluded.link_id, revoked_at = null, revoke_reason = null,
          shared_at = case when public.trip_shares.revoked_at is null
                           then public.trip_shares.shared_at else now() end;
    v_count := v_count + 1;
  end loop;
  return v_count;
end
$$;

revoke execute on function public.share_trip(uuid, text, text, timestamptz, uuid[],
  double precision, double precision, double precision, double precision)
  from public, anon;
grant execute on function public.share_trip(uuid, text, text, timestamptz, uuid[],
  double precision, double precision, double precision, double precision)
  to authenticated;

-- PostgREST caches function signatures.
notify pgrst, 'reload schema';
