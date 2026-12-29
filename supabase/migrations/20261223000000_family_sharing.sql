-- Family location sharing (roadmap P4 + P8 core). See DATABASE_DESIGN.md §3.3
-- and API_DESIGN.md §5.
--
-- Access model (enforced here, never in the app):
--   * A family link (traveller -> guardian) is created only when the guardian
--     redeems a one-time invite code the traveller generated.
--   * A link alone grants NO location access. A guardian can read a trip and
--     its points only while an active trip_shares row exists for that trip,
--     its family link is active and the trip has not ended.
--   * Clients never write these tables directly: every write is an RPC below
--     that validates ownership and membership.
--   * Realtime (postgres_changes) applies the same RLS per subscriber, so a
--     revoked share stops the live feed as well.

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

create table public.family_invites (
  id            uuid primary key default gen_random_uuid(),
  inviter_id    uuid not null references public.profiles (id) on delete cascade,
  -- sha256 of the code; the code itself is shown once to the inviter only.
  code_hash     bytea not null unique,
  invitee_label text not null check (char_length(btrim(invitee_label)) between 1 and 60),
  relation      text check (char_length(relation) <= 40),
  created_at    timestamptz not null default now(),
  expires_at    timestamptz not null,
  accepted_by   uuid references public.profiles (id) on delete set null,
  accepted_at   timestamptz,
  revoked_at    timestamptz
);
create index family_invites_inviter on public.family_invites (inviter_id, created_at desc);

create table public.family_links (
  id             uuid primary key default gen_random_uuid(),
  traveller_id   uuid not null references public.profiles (id) on delete cascade,
  guardian_id    uuid not null references public.profiles (id) on delete cascade,
  guardian_label text not null check (char_length(guardian_label) between 1 and 60),
  relation       text check (char_length(relation) <= 40),
  invite_id      uuid references public.family_invites (id) on delete set null,
  created_at     timestamptz not null default now(),
  revoked_at     timestamptz,
  check (traveller_id <> guardian_id)
);
create unique index family_links_one_active
  on public.family_links (traveller_id, guardian_id) where revoked_at is null;
create index family_links_guardian on public.family_links (guardian_id) where revoked_at is null;

-- Failed invite redemptions, for rate limiting code guessing.
create table public.invite_attempts (
  user_id      uuid not null references public.profiles (id) on delete cascade,
  attempted_at timestamptz not null default now()
);
create index invite_attempts_user on public.invite_attempts (user_id, attempted_at);

-- A trip the traveller has shared (id = the phone's trip id, UUID v7).
create table public.trips (
  id                uuid primary key,
  owner_id          uuid not null references public.profiles (id) on delete cascade,
  origin_label      text not null check (char_length(origin_label) between 1 and 120),
  destination_label text not null check (char_length(destination_label) between 1 and 120),
  status            text not null default 'active' check (status in ('active', 'ended')),
  started_at        timestamptz not null,
  ended_at          timestamptz,
  -- Latest point, maintained only by ingest_location_points.
  last_lat          double precision,
  last_lng          double precision,
  last_accuracy_m   real,
  last_speed_mps    real,
  last_point_at     timestamptz,
  last_synced_at    timestamptz,
  point_count       integer not null default 0,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  check (ended_at is null or ended_at >= started_at)
);
create index trips_owner on public.trips (owner_id, started_at desc);

create table public.trip_shares (
  trip_id     uuid not null references public.trips (id) on delete cascade,
  guardian_id uuid not null references public.profiles (id) on delete cascade,
  link_id     uuid not null references public.family_links (id) on delete cascade,
  shared_at   timestamptz not null default now(),
  revoked_at  timestamptz,
  -- Why access ended, so the guardian's app can say so (the trip itself is
  -- no longer readable then): stopped | ended | unlinked.
  revoke_reason text check (revoke_reason in ('stopped', 'ended', 'unlinked')),
  primary key (trip_id, guardian_id),
  check ((revoked_at is null) = (revoke_reason is null))
);
create index trip_shares_guardian on public.trip_shares (guardian_id) where revoked_at is null;
create index trip_shares_link on public.trip_shares (link_id) where revoked_at is null;

create table public.location_points (
  id          uuid primary key,  -- the phone's point id: re-sending is a no-op
  trip_id     uuid not null references public.trips (id) on delete cascade,
  owner_id    uuid not null references public.profiles (id) on delete cascade,
  recorded_at timestamptz not null,
  lat         double precision not null check (lat between -90 and 90),
  lng         double precision not null check (lng between -180 and 180),
  accuracy_m  real check (accuracy_m >= 0),
  speed_mps   real check (speed_mps >= 0),
  heading_deg real,
  altitude_m  real,
  is_mock     boolean not null default false,
  received_at timestamptz not null default now()
);
create index location_points_trip_time on public.location_points (trip_id, recorded_at);

-- ---------------------------------------------------------------------------
-- Access helper (used by RLS policies)
-- ---------------------------------------------------------------------------

-- True when the current user owns the trip, or holds an active share of an
-- active trip through an active family link.
create function public.can_view_trip(p_trip uuid)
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
      and t.status = 'active'
  )
$$;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------

alter table public.family_invites  enable row level security;
alter table public.family_invites  force row level security;
alter table public.family_links    enable row level security;
alter table public.family_links    force row level security;
alter table public.invite_attempts enable row level security;
alter table public.invite_attempts force row level security;
alter table public.trips           enable row level security;
alter table public.trips           force row level security;
alter table public.trip_shares     enable row level security;
alter table public.trip_shares     force row level security;
alter table public.location_points enable row level security;
alter table public.location_points force row level security;

create policy "inviter reads own invites" on public.family_invites
  for select to authenticated using (inviter_id = auth.uid());

create policy "both sides read their links" on public.family_links
  for select to authenticated
  using (traveller_id = auth.uid() or guardian_id = auth.uid());

create policy "owner or active guardian reads trip" on public.trips
  for select to authenticated using (public.can_view_trip(id));

-- A guardian sees their own share rows (also revoked ones, so the app can
-- show "sharing ended"); the owner sees all shares of their trips. Share rows
-- contain no location.
create policy "owner or guardian reads shares" on public.trip_shares
  for select to authenticated
  using (
    guardian_id = auth.uid()
    or exists (select 1 from public.trips t where t.id = trip_id and t.owner_id = auth.uid())
  );

create policy "owner or active guardian reads points" on public.location_points
  for select to authenticated using (public.can_view_trip(trip_id));

-- No insert/update/delete policies: writes go through the RPCs only.

revoke all on public.family_invites, public.family_links, public.invite_attempts,
  public.trips, public.trip_shares, public.location_points
  from public, anon, authenticated;
grant select (id, inviter_id, invitee_label, relation, created_at, expires_at,
  accepted_by, accepted_at, revoked_at) on public.family_invites to authenticated;
grant select on public.family_links, public.trips, public.trip_shares,
  public.location_points to authenticated;

-- ---------------------------------------------------------------------------
-- RPCs (security definer; each checks auth.uid() itself)
-- ---------------------------------------------------------------------------

-- Normalises a typed code: upper case, letters and digits only.
create function public.normalize_invite_code(p_code text)
returns text
language sql
immutable
set search_path = ''
as $$
  select upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'))
$$;

create function public.create_family_invite(p_label text, p_relation text default null)
returns table (id uuid, code text, expires_at timestamptz)
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  -- 32 symbols without 0/O/1/I to avoid misreading.
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_bytes bytea;
  v_code text := '';
  v_id uuid;
  v_expires timestamptz := now() + interval '48 hours';
begin
  if v_uid is null then
    raise exception 'YB_NOT_AUTHENTICATED: sign in first';
  end if;
  if char_length(btrim(coalesce(p_label, ''))) not between 1 and 60 then
    raise exception 'YB_INVALID_LABEL: name must be 1-60 characters';
  end if;
  if (select count(*) from public.family_invites i
      where i.inviter_id = v_uid and i.accepted_at is null
        and i.revoked_at is null and i.expires_at > now()) >= 10 then
    raise exception 'YB_TOO_MANY_INVITES: revoke an open invite first';
  end if;

  -- 10 symbols x 5 bits = 50 random bits from the fully random bytes of two
  -- v4 UUIDs (gen_random_uuid uses the server's strong random source).
  v_bytes := substring(uuid_send(gen_random_uuid()) from 1 for 6)
          || substring(uuid_send(gen_random_uuid()) from 11 for 4);
  for i in 0..9 loop
    v_code := v_code || substr(v_alphabet, (get_byte(v_bytes, i) % 32) + 1, 1);
  end loop;

  insert into public.family_invites (inviter_id, code_hash, invitee_label, relation, expires_at)
  values (v_uid, sha256(convert_to(v_code, 'UTF8')), btrim(p_label),
          nullif(btrim(coalesce(p_relation, '')), ''), v_expires)
  returning family_invites.id into v_id;

  return query select v_id, substr(v_code, 1, 5) || '-' || substr(v_code, 6, 5), v_expires;
end
$$;

create function public.revoke_family_invite(p_invite uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.family_invites
     set revoked_at = now()
   where id = p_invite and inviter_id = auth.uid()
     and accepted_at is null and revoked_at is null;
  if not found then
    raise exception 'YB_INVITE_NOT_FOUND: no open invite with this id';
  end if;
end
$$;

-- Redeems a code. Returns a status instead of raising, so failed attempts are
-- recorded (an exception would roll them back): ok | invalid | own | exists |
-- rate_limited. 'invalid' covers unknown, expired, used and revoked codes
-- alike, so a guesser learns nothing.
create function public.accept_family_invite(p_code text)
returns table (status text, link_id uuid, traveller_name text)
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_invite public.family_invites%rowtype;
  v_link uuid;
begin
  if v_uid is null then
    raise exception 'YB_NOT_AUTHENTICATED: sign in first';
  end if;
  if not exists (select 1 from public.profiles where profiles.id = v_uid) then
    raise exception 'YB_PROFILE_REQUIRED: create your profile first';
  end if;
  if (select count(*) from public.invite_attempts a
      where a.user_id = v_uid and a.attempted_at > now() - interval '1 hour') >= 10 then
    return query select 'rate_limited'::text, null::uuid, null::text;
    return;
  end if;

  select * into v_invite from public.family_invites i
   where i.code_hash = sha256(convert_to(public.normalize_invite_code(p_code), 'UTF8'))
   for update;

  if not found or v_invite.accepted_at is not null or v_invite.revoked_at is not null
     or v_invite.expires_at <= now() then
    insert into public.invite_attempts (user_id) values (v_uid);
    return query select 'invalid'::text, null::uuid, null::text;
    return;
  end if;
  if v_invite.inviter_id = v_uid then
    return query select 'own'::text, null::uuid, null::text;
    return;
  end if;
  if exists (select 1 from public.family_links l
             where l.traveller_id = v_invite.inviter_id and l.guardian_id = v_uid
               and l.revoked_at is null) then
    return query select 'exists'::text, null::uuid, null::text;
    return;
  end if;

  insert into public.family_links (traveller_id, guardian_id, guardian_label, relation, invite_id)
  values (v_invite.inviter_id, v_uid, v_invite.invitee_label, v_invite.relation, v_invite.id)
  returning id into v_link;
  update public.family_invites set accepted_by = v_uid, accepted_at = now()
   where id = v_invite.id;

  return query
    select 'ok'::text, v_link, p.full_name
      from public.profiles p where p.id = v_invite.inviter_id;
end
$$;

-- People linked to the current user, with display names. Names come from
-- profiles through this function only: profiles RLS stays owner-only, so no
-- phone numbers or emergency contacts are exposed to family.
create function public.list_family()
returns table (link_id uuid, role text, other_id uuid, other_name text,
               label text, relation text, created_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  -- People who can follow my trips when I share them.
  select l.id, 'guardian', l.guardian_id, coalesce(p.full_name, l.guardian_label),
         l.guardian_label, l.relation, l.created_at
    from public.family_links l
    left join public.profiles p on p.id = l.guardian_id
   where l.traveller_id = auth.uid() and l.revoked_at is null
  union all
  -- Travellers I follow.
  select l.id, 'traveller', l.traveller_id, p.full_name,
         p.full_name, l.relation, l.created_at
    from public.family_links l
    join public.profiles p on p.id = l.traveller_id
   where l.guardian_id = auth.uid() and l.revoked_at is null
  order by 7
$$;

-- Either side may end a link; it also revokes every trip share made through it.
create function public.remove_family_link(p_link uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.family_links set revoked_at = now()
   where id = p_link and revoked_at is null
     and (traveller_id = auth.uid() or guardian_id = auth.uid());
  if not found then
    raise exception 'YB_LINK_NOT_FOUND: no active link with this id';
  end if;
  update public.trip_shares set revoked_at = now(), revoke_reason = 'unlinked'
   where link_id = p_link and revoked_at is null;
end
$$;

-- Starts or changes sharing of the caller's trip. Creates the server trip on
-- first use. p_guardian_ids becomes the exact set of guardians: everyone else
-- loses access. Every guardian must have an active link with the caller.
create function public.share_trip(
  p_trip uuid,
  p_origin text,
  p_destination text,
  p_started_at timestamptz,
  p_guardian_ids uuid[]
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
    insert into public.trips (id, owner_id, origin_label, destination_label, started_at)
    values (p_trip, v_uid, btrim(p_origin), btrim(p_destination), p_started_at);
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

-- Stops sharing: every guardian loses access immediately (the trip keeps
-- recording on the phone).
create function public.stop_trip_sharing(p_trip uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (select 1 from public.trips where id = p_trip and owner_id = auth.uid()) then
    raise exception 'YB_TRIP_NOT_FOUND: no such trip';
  end if;
  update public.trip_shares set revoked_at = now(), revoke_reason = 'stopped'
   where trip_id = p_trip and revoked_at is null;
end
$$;

-- Ends the trip on the server; sharing ends with it.
create function public.end_shared_trip(p_trip uuid, p_ended_at timestamptz)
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
  update public.trip_shares set revoked_at = now(), revoke_reason = 'ended'
   where trip_id = p_trip and revoked_at is null;
end
$$;

-- Uploads points of the caller's trip (at most 500, any order). Returns the
-- ids now stored for this trip, including ones sent before, so the phone
-- marks exactly those as synced (re-sending is harmless). Rows with invalid
-- values are skipped, not stored.
create function public.ingest_location_points(p_trip uuid, p_points jsonb)
returns uuid[]
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_ids uuid[];
  v_last record;
begin
  if v_uid is null then
    raise exception 'YB_NOT_AUTHENTICATED: sign in first';
  end if;
  if jsonb_typeof(p_points) <> 'array' or jsonb_array_length(p_points) > 500 then
    raise exception 'YB_INVALID_BATCH: send an array of at most 500 points';
  end if;
  perform 1 from public.trips where id = p_trip and owner_id = v_uid for update;
  if not found then
    raise exception 'YB_TRIP_NOT_FOUND: no such trip';
  end if;

  insert into public.location_points
    (id, trip_id, owner_id, recorded_at, lat, lng, accuracy_m, speed_mps,
     heading_deg, altitude_m, is_mock)
  select x.id, p_trip, v_uid, x.recorded_at, x.lat, x.lng, x.accuracy_m,
         x.speed_mps, x.heading_deg, x.altitude_m, coalesce(x.is_mock, false)
    from jsonb_to_recordset(p_points) as x(
           id uuid, recorded_at timestamptz, lat double precision,
           lng double precision, accuracy_m real, speed_mps real,
           heading_deg real, altitude_m real, is_mock boolean)
   where x.id is not null and x.recorded_at is not null
     and x.recorded_at <= now() + interval '5 minutes'
     and x.lat between -90 and 90 and x.lng between -180 and 180
     and (x.accuracy_m is null or x.accuracy_m >= 0)
     and (x.speed_mps is null or x.speed_mps >= 0)
  on conflict (id) do nothing;

  select array_agg(lp.id) into v_ids
    from public.location_points lp
   where lp.trip_id = p_trip
     and lp.id in (select (e ->> 'id')::uuid from jsonb_array_elements(p_points) e
                   where (e ->> 'id') ~* '^[0-9a-f-]{36}$');

  select lp.lat, lp.lng, lp.accuracy_m, lp.speed_mps, lp.recorded_at into v_last
    from public.location_points lp where lp.trip_id = p_trip
   order by lp.recorded_at desc limit 1;

  update public.trips
     set last_lat = v_last.lat, last_lng = v_last.lng,
         last_accuracy_m = v_last.accuracy_m, last_speed_mps = v_last.speed_mps,
         last_point_at = v_last.recorded_at,
         point_count = (select count(*) from public.location_points lp where lp.trip_id = p_trip),
         last_synced_at = now(), updated_at = now()
   where id = p_trip;

  return coalesce(v_ids, '{}');
end
$$;

revoke execute on function
  public.can_view_trip(uuid),
  public.normalize_invite_code(text),
  public.create_family_invite(text, text),
  public.revoke_family_invite(uuid),
  public.accept_family_invite(text),
  public.list_family(),
  public.remove_family_link(uuid),
  public.share_trip(uuid, text, text, timestamptz, uuid[]),
  public.stop_trip_sharing(uuid),
  public.end_shared_trip(uuid, timestamptz),
  public.ingest_location_points(uuid, jsonb)
  from public, anon;
grant execute on function
  public.can_view_trip(uuid),
  public.create_family_invite(text, text),
  public.revoke_family_invite(uuid),
  public.accept_family_invite(text),
  public.list_family(),
  public.remove_family_link(uuid),
  public.share_trip(uuid, text, text, timestamptz, uuid[]),
  public.stop_trip_sharing(uuid),
  public.end_shared_trip(uuid, timestamptz),
  public.ingest_location_points(uuid, jsonb)
  to authenticated;

-- ---------------------------------------------------------------------------
-- Realtime: guardians subscribe to their shared trip, its points and their
-- own share row. Realtime authorises every change against the RLS above.
-- ---------------------------------------------------------------------------
alter publication supabase_realtime add table public.trips, public.location_points, public.trip_shares;
