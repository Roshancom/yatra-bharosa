-- A shared trip that ends before its destination is stored as 'incomplete'
-- instead of 'ended', so family does not read it as an arrival. Existing
-- trips keep their status.
--
-- The phone decides (it has the GPS position, also offline) and sends the
-- answer when the trip ends.

alter table public.trips drop constraint trips_status_check;
alter table public.trips add constraint trips_status_check
  check (status in ('active', 'ended', 'incomplete', 'cancelled'));

-- p_arrived has a default, so app versions that do not send it keep working.
-- (Replaced, not overloaded: PostgREST could not choose between the two.)
drop function public.end_shared_trip(uuid, timestamptz);

create function public.end_shared_trip(
  p_trip uuid,
  p_ended_at timestamptz,
  p_arrived boolean default true
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.trips
     set status = case when p_arrived is false then 'incomplete' else 'ended' end,
         ended_at = greatest(started_at, least(p_ended_at, now())),
         updated_at = now()
   where id = p_trip and owner_id = auth.uid();
  if not found then
    raise exception 'YB_TRIP_NOT_FOUND: no such trip';
  end if;
end
$$;

revoke execute on function public.end_shared_trip(uuid, timestamptz, boolean) from public, anon;
grant execute on function public.end_shared_trip(uuid, timestamptz, boolean) to authenticated;

-- PostgREST caches function signatures.
notify pgrst, 'reload schema';
