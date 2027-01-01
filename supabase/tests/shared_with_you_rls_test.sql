-- "Shared with you" with separate accounts: who sees which trip, before and
-- after it ends. Y = Yatri, S = selected guardian, U = guardian of the same
-- Yatri who was not selected, R = selected guardian whose link is removed,
-- X = stranger. Raises on failure.
\set ON_ERROR_STOP on
\set QUIET on

begin;
create schema tt;
grant usage on schema tt to public;

-- Runs p_sql as p_uid; true when it raised.
create function tt.fails(p_sql text, p_uid text)
returns boolean language plpgsql as $$
begin
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', coalesce(p_uid, ''), true);
  begin
    execute p_sql;
  exception when others then
    reset role;
    return true;
  end;
  reset role;
  return false;
end $$;

-- Runs a scalar query as p_uid (role authenticated, or anon when p_uid null).
create function tt.val(p_sql text, p_uid text)
returns text language plpgsql as $$
declare v text;
begin
  if p_uid is null then set local role anon; else set local role authenticated; end if;
  perform set_config('request.jwt.claim.sub', coalesce(p_uid, ''), true);
  execute p_sql into v;
  reset role;
  return v;
end $$;

-- Message of the error p_sql raises as p_uid ('' when none).
create function tt.err(p_sql text, p_uid text)
returns text language plpgsql as $$
begin
  set local role authenticated;
  perform set_config('request.jwt.claim.sub', coalesce(p_uid, ''), true);
  begin
    execute p_sql;
  exception when others then
    reset role;
    return sqlerrm;
  end;
  reset role;
  return '';
end $$;

create function tt.check(p_ok boolean, p_name text)
returns void language plpgsql as $$
begin
  if not coalesce(p_ok, false) then raise exception 'FAILED: %', p_name; end if;
  raise notice 'ok - %', p_name;
end $$;

grant execute on all functions in schema tt to public;

\set Y '''00000000-0000-0000-0000-0000000000a1'''
\set S '''00000000-0000-0000-0000-0000000000a2'''
\set U '''00000000-0000-0000-0000-0000000000a3'''
\set R '''00000000-0000-0000-0000-0000000000a4'''
\set X '''00000000-0000-0000-0000-0000000000a5'''
\set T1 '''01900000-0000-7000-8000-000000000101'''
\set T2 '''01900000-0000-7000-8000-000000000102'''
\set T3 '''01900000-0000-7000-8000-000000000103'''

insert into auth.users (id, email)
  select u::uuid, 'u' || n || '@example.test'
    from unnest(array[:Y, :S, :U, :R, :X]) with ordinality as t(u, n);
insert into public.profiles (id, full_name)
  select u::uuid, 'User ' || n
    from unnest(array[:Y, :S, :U, :R, :X]) with ordinality as t(u, n);
insert into public.family_links (id, traveller_id, guardian_id, guardian_label, relation) values
  ('00000000-0000-0000-0000-0000000000c1', :Y, :S, 'Selected', 'Mother'),
  ('00000000-0000-0000-0000-0000000000c2', :Y, :U, 'Unselected', 'Brother'),
  ('00000000-0000-0000-0000-0000000000c3', :Y, :R, 'Removed', 'Friend');

-- What the app's "Shared with you" list asks for.
create function tt.listed(p_uid text) returns text language sql as $$
  select tt.val('select coalesce(string_agg(right(t.id::text, 1) || '':'' || t.status, '','' order by t.id), ''none'')'
    || ' from public.trip_shares s join public.trips t on t.id = s.trip_id'
    || ' where s.guardian_id = auth.uid() and s.revoked_at is null', p_uid)
$$;
create function tt.sees(p_uid text) returns text language sql as $$
  select tt.val('select (select count(*) from public.trips) || ''/'' ||'
    || ' (select count(*) from public.location_points) || ''/'' ||'
    || ' (select count(*) from public.trip_shares)', p_uid)
$$;
create function tt.share(p_trip text, p_to text, p_extra text default '') returns text language sql as $$
  select 'select public.share_trip(' || quote_literal(p_trip)
    || ', ''Kathmandu'', ''Pokhara'', now() - interval ''1 hour'', array[' || p_to || ']::uuid[]' || p_extra || ')'
$$;
create function tt.point(p_trip text, p_id text) returns text language sql as $$
  select 'select array_length(public.ingest_location_points(' || quote_literal(p_trip)
    || ', ''[{"id":"' || p_id || '","recorded_at":"' || (now() - interval '5 minutes')
    || '","lat":27.7,"lng":85.3}]''), 1)'
$$;
grant execute on all functions in schema tt to public;

-- ---- Active trip ------------------------------------------------------------
select tt.check(tt.val(tt.share(:T1, quote_literal(:S) || ',' || quote_literal(:R),
  ', p_origin_lat => 27.7, p_origin_lng => 85.3, p_destination_lat => 28.2, p_destination_lng => 83.9'), :Y) = '2',
  'the Yatri shares trip 1 with S and R, with map positions');
select tt.check(tt.val(tt.point(:T1, '01900000-0000-7000-8000-000000000201'), :Y) = '1', 'a point arrives');
select tt.check((select guardian_id = :S and link_id <> guardian_id and guardian_id <> :Y
                   from public.trip_shares where trip_id = :T1 and guardian_id = :S),
  'the share stores the guardian''s user id, not the link id or the Yatri''s id');
select tt.check(tt.listed(:S) = '1:active', 'selected guardian: active trip is listed');
select tt.check(tt.val('select origin_lat || ''/'' || destination_lng from public.trips', :S) = '27.7/83.9',
  'selected guardian reads the route ends');
select tt.check(tt.sees(:U) = '0/0/0', 'unselected guardian sees no trip, point or share');
select tt.check(tt.sees(:X) = '0/0/0', 'stranger sees nothing');
select tt.check(tt.listed(:Y) = 'none', 'the Yatri''s own trip is not "shared with me"');
select tt.check(tt.fails(tt.share(:T2, quote_literal(:S), ', p_origin_lat => 27.7'), :Y),
  'half a position is refused');
select tt.check(tt.fails(tt.share(:T2, quote_literal(:S), ', p_origin_lat => 95, p_origin_lng => 85'), :Y),
  'an impossible position is refused');

-- ---- Completed trip ---------------------------------------------------------
select tt.check(tt.err('select public.end_shared_trip(' || quote_literal(:T1) || ', now())', :S)
  like 'YB_TRIP_NOT_FOUND%', 'a guardian cannot end the trip');
select tt.val('select public.end_shared_trip(' || quote_literal(:T1) || ', now())::text', :Y);
select tt.check(tt.listed(:S) = '1:ended', 'selected guardian: the completed trip stays listed');
select tt.check(tt.sees(:S) = '1/1/1', 'selected guardian can open its route');
select tt.check(tt.sees(:U) = '0/0/0', 'unselected guardian still sees nothing after the end');
select tt.check(tt.sees(:X) = '0/0/0', 'stranger still sees nothing after the end');
select tt.check(tt.err(tt.share(:T1, quote_literal(:U)), :Y) like 'YB_TRIP_ENDED%',
  'nobody can be added to a completed trip');
select tt.check(tt.val(tt.point(:T1, '01900000-0000-7000-8000-000000000202'), :Y) = '1'
  and tt.sees(:S) = '1/2/1', 'a point saved offline and sent late completes the route');

-- ---- Removed link -----------------------------------------------------------
select tt.check(tt.listed(:R) = '1:ended', 'R sees the trip while still family');
select tt.val('select public.remove_family_link(''00000000-0000-0000-0000-0000000000c3'')::text', :Y);
select tt.check(tt.listed(:R) = 'none' and tt.sees(:R) = '0/0/1',
  'removed link: past trips and points are gone (only their own share row remains)');
select tt.check(tt.val('select revoke_reason from public.trip_shares', :R) = 'unlinked', 'with the reason');
insert into public.family_links (traveller_id, guardian_id, guardian_label, relation)
  values (:Y, :R, 'Removed', 'Friend');
select tt.check(tt.listed(:R) = 'none', 'becoming family again does not bring old trips back');

-- ---- Sharing stopped --------------------------------------------------------
select tt.val(tt.share(:T2, quote_literal(:S)), :Y);
select tt.check(tt.listed(:S) = '1:ended,2:active', 'app versions without map positions can still share');
select tt.val('select public.stop_trip_sharing(' || quote_literal(:T2) || ')::text', :Y);
select tt.val('select public.end_shared_trip(' || quote_literal(:T2) || ', now())::text', :Y);
select tt.check(tt.listed(:S) = '1:ended', 'a trip whose sharing was stopped stays hidden after it ends');
select tt.val(tt.share(:T3, quote_literal(:S) || ',' || quote_literal(:U)), :Y);
select tt.val(tt.share(:T3, quote_literal(:U)), :Y);
select tt.check(tt.listed(:S) = '1:ended' and tt.listed(:U) = '3:active',
  'dropping one guardian hides the trip from them only');
select tt.val('select public.stop_trip_sharing(' || quote_literal(:T1) || ')::text', :Y);
select tt.check(tt.listed(:S) = 'none' and tt.sees(:S) = '0/0/3',
  'the Yatri can also stop sharing a completed trip');

-- ---- Ended before the destination -------------------------------------------
select tt.check(tt.err('select public.end_shared_trip(' || quote_literal(:T3) || ', now(), false)', :U)
  like 'YB_TRIP_NOT_FOUND%', 'a guardian cannot mark a trip incomplete');
select tt.val('select public.end_shared_trip(' || quote_literal(:T3) || ', now(), false)::text', :Y);
select tt.check(tt.listed(:U) = '3:incomplete', 'a trip that stopped short is listed as incomplete');
select tt.check(tt.err(tt.share(:T3, quote_literal(:S)), :Y) like 'YB_TRIP_ENDED%',
  'nobody can be added to an incomplete trip');
select tt.check(not has_function_privilege('anon',
  'public.end_shared_trip(uuid, timestamptz, boolean)', 'execute'), 'anonymous users cannot end trips');

update public.trips set status = 'cancelled' where id = :T3;
select tt.check(tt.listed(:U) = '3:cancelled', 'a cancelled trip stays listed');

select tt.check(not has_function_privilege('anon',
  'public.share_trip(uuid, text, text, timestamptz, uuid[], double precision, double precision, double precision, double precision)',
  'execute'), 'anonymous users cannot share trips');

-- ---- Family phone numbers ---------------------------------------------------
update public.profiles set contact_phone = '+9779800000001', emergency_contact_phone = '+9779800000002'
 where id in (:Y, :S);
select tt.check(tt.val('select contact_phone || ''/'' || emergency_phone from public.list_family() where other_id = '
  || quote_literal(:S), :Y) = '+9779800000001/+9779800000002', 'the Yatri gets the numbers of their guardian');
select tt.check(tt.val('select count(*) from public.list_family() where contact_phone = ''+9779800000001'' and emergency_phone is null and other_id = '
  || quote_literal(:Y), :S) = '1', 'a guardian gets the contact number of the Yatri, not the emergency number');
select tt.check(tt.val('select count(*) from public.list_family()', :X) = '0', 'a stranger gets no numbers');
select tt.check(tt.val('select count(*) from public.profiles', :Y) = '1', 'profiles themselves stay private');
select tt.val('select public.remove_family_link(''00000000-0000-0000-0000-0000000000c1'')::text', :Y);
select tt.check(tt.val('select count(*) from public.list_family() where contact_phone is not null', :Y) = '0',
  'the numbers are gone once the link is removed');
select tt.check(tt.val('select count(*) from public.list_family() where other_id = ' || quote_literal(:Y), :S) = '0',
  'the guardian loses the number of the Yatri with the link');
select tt.check(not has_function_privilege('anon', 'public.list_family()', 'execute'),
  'anonymous users cannot list family');

rollback;
