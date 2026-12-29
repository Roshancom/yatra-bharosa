-- RLS and RPC tests for family invites, links and trip sharing.
-- Users: A = traveller, B = family member, C = stranger. Raises on failure.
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

\set A '''00000000-0000-0000-0000-00000000000a'''
\set B '''00000000-0000-0000-0000-00000000000b'''
\set C '''00000000-0000-0000-0000-00000000000c'''
\set T '''01900000-0000-7000-8000-000000000001'''

insert into auth.users (id, email) values
  (:A, 'a@example.test'), (:B, 'b@example.test'), (:C, 'c@example.test');
insert into public.profiles (id, full_name, contact_phone, emergency_contact_phone) values
  (:A, 'Asha Traveller', '+9779811111111', '+9779822222222'),
  (:B, 'Bimal Family', null, null),
  (:C, 'Chandra Stranger', null, null);

-- ---- Invites ----------------------------------------------------------------
create temp table codes (who text, id uuid, code text);
grant all on codes to public;
select set_config('request.jwt.claim.sub', :A, true);
set local role authenticated;
insert into codes select 'a1', id, code from public.create_family_invite('Bimal', 'Brother');
insert into codes select 'a2', id, code from public.create_family_invite('  Spare ', E' Friend\t');
reset role;

select tt.check((select code ~ '^[A-HJ-NP-Z2-9]{5}-[A-HJ-NP-Z2-9]{5}$' from codes where who = 'a1'),
  'invite code is 10 unambiguous symbols');
select tt.check((select count(*) = 2 from public.family_invites where inviter_id = :A),
  'invites stored');
select tt.check((select i.code_hash = sha256(convert_to(replace(c.code, '-', ''), 'UTF8'))
                        and i.code_hash <> convert_to(replace(c.code, '-', ''), 'UTF8')
                   from public.family_invites i join codes c on c.id = i.id where c.who = 'a1'),
  'only a SHA-256 hash of the code is stored');
select tt.check(tt.fails('select code_hash from public.family_invites', :A),
  'nobody can read code hashes');
select tt.check(tt.val('select count(*) from public.family_invites', :B) = '0',
  'others cannot see my invites');
select tt.check(tt.fails('insert into public.family_links (traveller_id, guardian_id, guardian_label) values ('
  || quote_literal(:A) || ',' || quote_literal(:C) || ', ''x'')', :C),
  'links cannot be created directly');
select tt.check(tt.fails('select * from public.create_family_invite(''x'')', null) ,
  'anonymous users cannot create invites');

-- Name and relation are required; white space only counts as empty.
select tt.check((select invitee_label = 'Spare' and relation = 'Friend' from public.family_invites
                  where id = (select id from codes where who = 'a2')),
  'name and relation are trimmed before saving');
select tt.check(tt.err('select * from public.create_family_invite(' || args || ')', :A) like code || '%',
  'invite refused: ' || args)
  from (values ('null, ''Mother''', 'YB_INVALID_LABEL'),
               (''''', ''Mother''', 'YB_INVALID_LABEL'),
               ('''   '', ''Mother''', 'YB_INVALID_LABEL'),
               ('''Aama''', 'YB_INVALID_RELATION'),
               ('''Aama'', null', 'YB_INVALID_RELATION'),
               ('''Aama'', ''''', 'YB_INVALID_RELATION'),
               ('''Aama'', ''   ''', 'YB_INVALID_RELATION'),
               ('''Aama'', E''\t\n''', 'YB_INVALID_RELATION'),
               ('''Aama'', repeat(''x'', 41)', 'YB_INVALID_RELATION')) t(args, code);
select tt.check((select count(*) = 2 from public.family_invites where inviter_id = :A),
  'refused invites store nothing');

-- Own code, wrong code, then the right code.
select tt.check(tt.val('select status from public.accept_family_invite('
  || quote_literal((select code from codes where who = 'a1')) || ')', :A) = 'own',
  'cannot accept own invite');
select tt.check(tt.val('select status from public.accept_family_invite(''AAAAA-AAAAA'')', :B) = 'invalid',
  'unknown code is invalid');
select tt.check(tt.val('select status || '':'' || traveller_name from public.accept_family_invite('
  || quote_literal(lower((select code from codes where who = 'a1'))) || ')', :B) = 'ok:Asha Traveller',
  'B redeems the code (case and dash insensitive)');
select tt.check(tt.val('select status from public.accept_family_invite('
  || quote_literal((select code from codes where who = 'a1')) || ')', :C) = 'invalid',
  'a used code cannot be redeemed again');

-- Expired and revoked codes look the same as unknown ones.
update public.family_invites set expires_at = now() - interval '1 minute'
 where id = (select id from codes where who = 'a2');
select tt.check(tt.val('select status from public.accept_family_invite('
  || quote_literal((select code from codes where who = 'a2')) || ')', :C) = 'invalid',
  'expired code is invalid');

-- Rate limit after 10 failed attempts in an hour.
select tt.val('select status from public.accept_family_invite(''ZZZZZ-ZZZZ' || g || ''')', :C)
  from generate_series(2, 9) g;
select tt.check(tt.val('select status from public.accept_family_invite(''ZZZZZ-ZZZZZ'')', :C) = 'rate_limited',
  'code guessing is rate limited');

-- ---- Family list ------------------------------------------------------------
select tt.check(tt.val('select other_name || ''/'' || role from public.list_family()', :A) = 'Bimal Family/guardian',
  'traveller sees the family member');
select tt.check(tt.val('select other_name || ''/'' || role from public.list_family()', :B) = 'Asha Traveller/traveller',
  'family member sees the traveller');
select tt.check(tt.val('select count(*) from public.list_family()', :C) = '0',
  'stranger has no family');
select tt.check(tt.val('select count(*) from public.profiles', :B) = '1',
  'family does not open the other profile (phones stay private)');

-- ---- A link alone grants no location access ---------------------------------
select tt.check(tt.err('select public.ingest_location_points(' || quote_literal(:T) || ', ''[]'')', :A)
  like 'YB_TRIP_NOT_FOUND%', 'cannot upload points before the trip is shared');
select tt.check(tt.err('select public.share_trip(' || quote_literal(:T)
  || ', ''Kathmandu'', ''Pokhara'', now(), array[' || quote_literal(:C) || ']::uuid[])', :A)
  like 'YB_NOT_FAMILY%', 'cannot share with someone who is not family');
select tt.check(not exists (select 1 from public.trip_shares), 'failed share changed nothing');

select tt.check(tt.val('select public.share_trip(' || quote_literal(:T)
  || ', ''Kathmandu'', ''Pokhara'', now() - interval ''10 minutes'', array[' || quote_literal(:B) || ']::uuid[])', :A) = '1',
  'A shares the trip with B');
select tt.check(tt.val('select to_jsonb(public.ingest_location_points(' || quote_literal(:T) || ', ''['
  || '{"id":"01900000-0000-7000-8000-0000000000a1","recorded_at":"' || (now() - interval '2 minutes') || '","lat":27.70,"lng":85.30,"accuracy_m":6,"speed_mps":10},'
  || '{"id":"01900000-0000-7000-8000-0000000000a2","recorded_at":"' || (now() - interval '1 minute') || '","lat":27.71,"lng":85.30,"accuracy_m":5},'
  || '{"id":"01900000-0000-7000-8000-0000000000a3","recorded_at":"' || (now() - interval '1 minute') || '","lat":99,"lng":85.30}'
  || ']''))::text', :A) = '["01900000-0000-7000-8000-0000000000a1", "01900000-0000-7000-8000-0000000000a2"]',
  'upload stores valid points and confirms exactly those ids');
select tt.check(tt.val('select array_length(public.ingest_location_points(' || quote_literal(:T) || ', ''['
  || '{"id":"01900000-0000-7000-8000-0000000000a1","recorded_at":"' || (now() - interval '2 minutes') || '","lat":27.70,"lng":85.30}'
  || ']''), 1)', :A) = '1', 're-sending a point is confirmed without duplicating it');
select tt.check((select point_count = 2 and last_lat = 27.71 and last_synced_at is not null
                 from public.trips where id = :T), 'trip keeps the latest point and sync time');
-- Offline backlog arriving late and out of order: an older point must not
-- replace the latest position, and a point dated in the future is refused.
select tt.check(tt.val('select to_jsonb(public.ingest_location_points(' || quote_literal(:T) || ', ''['
  || '{"id":"01900000-0000-7000-8000-0000000000b2","recorded_at":"' || (now() + interval '10 minutes') || '","lat":27.80,"lng":85.30},'
  || '{"id":"01900000-0000-7000-8000-0000000000b1","recorded_at":"' || (now() - interval '30 minutes') || '","lat":27.60,"lng":85.30}'
  || ']''))::text', :A) = '["01900000-0000-7000-8000-0000000000b1"]',
  'a late backlog point is stored; a future-dated one is refused');
select tt.check((select point_count = 3 and last_lat = 27.71
                        and last_point_at = (select max(recorded_at) from public.location_points where trip_id = :T)
                 from public.trips where id = :T),
  'an older point never replaces the latest position (family sees the newest real fix)');
select tt.check((select array_agg(lat order by recorded_at) = array[27.60, 27.70, 27.71]::float8[]
                 from public.location_points where trip_id = :T),
  'points read back in recording order whatever the upload order');

select tt.check(tt.val('select count(*) from public.trips', :B) = '1', 'B can read the shared trip');
select tt.check(tt.val('select count(*) from public.location_points', :B) = '3', 'B can read its points');
select tt.check(tt.val('select count(*) from public.trips', :C) = '0', 'stranger cannot read the trip');
select tt.check(tt.val('select count(*) from public.location_points', :C) = '0', 'stranger cannot read points');
select tt.check(tt.val('select count(*) from public.trip_shares', :C) = '0', 'stranger cannot read shares');
select tt.check(not has_table_privilege('anon', 'public.trips', 'select')
                and not has_table_privilege('anon', 'public.location_points', 'select')
                and not has_table_privilege('anon', 'public.family_links', 'select'),
  'anonymous users have no access to sharing tables');
select tt.check(tt.fails('update public.trips set last_lat = 1', :A), 'trip rows cannot be edited directly');
select tt.check(tt.fails('insert into public.location_points (id, trip_id, owner_id, recorded_at, lat, lng) values (gen_random_uuid(), '
  || quote_literal(:T) || ',' || quote_literal(:B) || ', now(), 1, 1)', :B), 'points cannot be inserted directly');
select tt.check(tt.err('select public.ingest_location_points(' || quote_literal(:T) || ', ''[]'')', :B)
  like 'YB_TRIP_NOT_FOUND%', 'a guardian cannot upload to the trip');
select tt.check(tt.err('select public.share_trip(' || quote_literal(:T)
  || ', ''x'', ''y'', now(), array[' || quote_literal(:A) || ']::uuid[])', :C)
  like 'YB_TRIP_NOT_FOUND%', 'cannot hijack another user''s trip id');
select tt.check(tt.err('select public.stop_trip_sharing(' || quote_literal(:T) || ')', :B)
  like 'YB_TRIP_NOT_FOUND%', 'only the owner can stop sharing');

-- ---- Stop sharing, re-share, remove link, end trip ---------------------------
select tt.val('select public.stop_trip_sharing(' || quote_literal(:T) || ')::text', :A);
select tt.check(tt.val('select count(*) from public.trips', :B) = '0', 'stopping sharing revokes trip access');
select tt.check(tt.val('select count(*) from public.location_points', :B) = '0', 'stopping sharing revokes point access');
select tt.check(tt.val('select count(*) from public.trip_shares where revoked_at is not null', :B) = '1',
  'B can see that the share was revoked');
select tt.check(tt.val('select revoke_reason from public.trip_shares', :B) = 'stopped',
  'B sees why: sharing stopped');
select tt.check(tt.val('select count(*) from public.trips', :A) = '1', 'owner still reads the trip');

select tt.val('select public.share_trip(' || quote_literal(:T)
  || ', ''Kathmandu'', ''Pokhara'', now() - interval ''10 minutes'', array[' || quote_literal(:B) || ']::uuid[])::text', :A);
select tt.check(tt.val('select count(*) from public.location_points', :B) = '3', 'sharing again restores access');

select tt.val('select public.remove_family_link(link_id)::text from public.list_family()', :B);
select tt.check(tt.val('select count(*) from public.trips', :B) = '0', 'removing the family link revokes access');
select tt.check(tt.val('select revoke_reason from public.trip_shares', :B) = 'unlinked',
  'share ended because the link was removed');
select tt.check(tt.val('select count(*) from public.list_family()', :A) = '0', 'removed link disappears for both');
select tt.check(tt.err('select public.share_trip(' || quote_literal(:T)
  || ', ''Kathmandu'', ''Pokhara'', now(), array[' || quote_literal(:B) || ']::uuid[])', :A)
  like 'YB_NOT_FAMILY%', 'cannot share with a removed family member');

-- Invites from before the relation was required still work.
reset role;
insert into public.family_invites (id, inviter_id, code_hash, invitee_label, relation, expires_at) values
  ('00000000-0000-0000-0000-0000000000d1', :A, sha256(convert_to('LEGACYCDE2', 'UTF8')), 'Old one', null, now() + interval '1 day'),
  ('00000000-0000-0000-0000-0000000000d2', :A, sha256(convert_to('LEGACYCDE3', 'UTF8')), 'Old two', '', now() + interval '1 day');
select tt.check(tt.val('select status from public.accept_family_invite(''LEGACYCDE2'')', :B) = 'ok',
  'an old invite without a relation can still be accepted');
select tt.check(tt.val('select count(*) from public.list_family() where relation is null', :A) = '1',
  'its link is listed without a relation');
select tt.check(not tt.fails('select public.remove_family_link((select link_id from public.list_family()))', :A),
  'its link can be removed');
select tt.check(not tt.fails('select public.revoke_family_invite(''00000000-0000-0000-0000-0000000000d2'')', :A),
  'an old invite with an empty relation can still be cancelled');

-- New invite, new link, share, then end the trip.
reset role;
select set_config('request.jwt.claim.sub', :A, true);
set local role authenticated;
insert into codes select 'a3', id, code from public.create_family_invite('Bimal again', 'Brother');
reset role;
select tt.check(tt.val('select status from public.accept_family_invite('
  || quote_literal((select code from codes where who = 'a3')) || ')', :B) = 'ok', 'B joins again with a new code');
select tt.val('select public.share_trip(' || quote_literal(:T)
  || ', ''Kathmandu'', ''Pokhara'', now() - interval ''10 minutes'', array[' || quote_literal(:B) || ']::uuid[])::text', :A);
select tt.check(tt.val('select count(*) from public.trips', :B) = '1', 'shared through the new link');
select tt.val('select public.end_shared_trip(' || quote_literal(:T) || ', now())::text', :A);
select tt.check(tt.val('select count(*) from public.trips', :B) = '0', 'ending the trip ends access');
select tt.check(tt.val('select count(*) from public.location_points', :B) = '0', 'ending the trip hides points');
select tt.check(tt.val('select revoke_reason from public.trip_shares', :B) = 'ended',
  'B sees that the trip ended');
select tt.check(tt.err('select public.share_trip(' || quote_literal(:T)
  || ', ''Kathmandu'', ''Pokhara'', now() - interval ''10 minutes'', array[' || quote_literal(:B) || ']::uuid[])', :A)
  like 'YB_TRIP_ENDED%', 'an ended trip cannot be shared again');

select tt.check((select count(*) = 3 from pg_publication_tables
                 where pubname = 'supabase_realtime'
                   and tablename in ('trips', 'location_points', 'trip_shares')),
  'trips, points and shares are published to Realtime');
select tt.check((select bool_and(relforcerowsecurity) from pg_class
                 where relname in ('family_invites','family_links','invite_attempts','trips','trip_shares','location_points')),
  'RLS is forced on every sharing table');

rollback;
