# Yatra Bharosa — Database Design

Two databases:

1. **Supabase PostgreSQL** is the source of truth for shared data (profiles, guardian links, trips, location history, events, SOS).
2. **On-device SQLite via Drift** is the offline buffer and cache. Every write happens locally first and syncs later.

All server schema changes ship as **SQL migrations** in `supabase/migrations/`, created with the Supabase CLI (`supabase migration new <name>`). Nothing is edited by hand in the dashboard. Every table has **RLS enabled**, and every policy has a test (§6).

---

## 1. Design principles

| Principle | How it is enforced |
|---|---|
| Offline-first | The client generates every primary key (UUID v7) so rows can be created offline and uploaded later |
| No duplicate uploads | Client UUID is the primary key; uploads use `insert … on conflict (id) do nothing` |
| Chronological order | `recorded_at` / `occurred_at` (device time, `timestamptz`) is stored and indexed; uploads send oldest first. `received_at` (server `now()`) is kept separately |
| Last synced time | `trips.last_synced_at` is set **by the server** whenever new points arrive |
| Own data only | RLS on `auth.uid()`; no table is readable by `anon` |
| Family sees only shared trips | Guardian access goes through `trip_guardians`, populated only from **accepted** guardian links |
| Phone identity cannot be spoofed | `profiles.phone_e164` is copied from the OTP-verified `auth.users.phone` by a trigger and cannot be written by clients |
| No GPS constants in the app | Places, routes and checkpoints are seed data in a migration and cached to Drift |

---

## 2. Entity overview

```
auth.users 1─1 profiles
profiles 1─* guardian_links (as yatri)  *─1 profiles (as guardian, after acceptance)
profiles 1─* trips
trips 1─* trip_guardians *─1 profiles        (explicit per-trip share)
trips 1─* location_points
trips 1─* trip_events
profiles 1─* sos_alerts *─0..1 trips
profiles 1─* device_tokens
places 1─* routes (origin/destination) 1─* route_checkpoints
trips *─0..1 routes
trips 1─* share_links                       (later phase: no-install web view)
```

---

## 3. Supabase schema (PostgreSQL)

### 3.1 Enums

```sql
create type public.guardian_link_status as enum ('pending','accepted','declined','revoked');
create type public.trip_status          as enum ('active','completed','cancelled');
create type public.trip_event_type      as enum (
  'trip_started','checkpoint_crossed','delay_reported','delay_cleared',
  'low_battery','went_offline','back_online','sos_triggered','sos_resolved','trip_completed'
);
create type public.sos_status           as enum ('active','resolved','cancelled');
```

### 3.2 `profiles`

```sql
create table public.profiles (
  id                      uuid primary key references auth.users(id) on delete cascade,
  full_name               text not null check (char_length(full_name) between 1 and 100),
  phone_e164              text unique,              -- set by trigger from auth.users.phone, never by client
  contact_phone           text check (contact_phone ~ '^\+[1-9][0-9]{6,14}$'),  -- unverified number the user typed; display only
  city                    text check (char_length(city) <= 80),
  emergency_contact_name  text check (char_length(emergency_contact_name) <= 100),
  emergency_contact_phone text check (emergency_contact_phone ~ '^\+[1-9][0-9]{6,14}$'),
  avatar_path             text,                     -- Supabase Storage object path (bucket: avatars, private)
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now()
);
```
- Trigger `on_auth_user_phone_change` (security definer) keeps `phone_e164 = auth.users.phone`.
- Column privileges: clients can insert `id, full_name, contact_phone, city, emergency_contact_phone` and update everything except `id`, `created_at` and `phone_e164`.
- **Implemented in P3:** `supabase/migrations/20261222000000_create_profiles.sql`, tested by `supabase/tests/run_rls_tests.sh`. Differences from the sketch above: `emergency_contact_name` and `avatar_path` are not created yet (the UI collects only an emergency phone; avatars come with Storage), and `contact_phone` was added because email sign-ups have no verified phone. RLS is forced, and no delete policy exists.

### 3.3 `guardian_links`: consent-based relationships

> **Superseded (2026-12-22):** implemented as `family_invites` + `family_links` with one-time invite codes instead of phone invites. See §8.

```sql
create table public.guardian_links (
  id                  uuid primary key default gen_random_uuid(),
  yatri_id            uuid not null references public.profiles(id) on delete cascade,
  guardian_id         uuid references public.profiles(id) on delete cascade,  -- null until accepted
  invited_phone_e164  text not null check (invited_phone_e164 ~ '^\+[1-9][0-9]{6,14}$'),
  display_name        text not null check (char_length(display_name) between 1 and 100), -- name the Yatri gave
  relation            text check (char_length(relation) <= 40),
  status              public.guardian_link_status not null default 'pending',
  created_at          timestamptz not null default now(),
  responded_at        timestamptz,
  unique (yatri_id, invited_phone_e164),
  check (status <> 'accepted' or guardian_id is not null)
);
create index on public.guardian_links (invited_phone_e164) where status = 'pending';
create index on public.guardian_links (guardian_id) where status = 'accepted';
```
The flow: the Yatri invites by phone, the invitee signs in with that verified phone, sees the pending invite and accepts (RPC sets `guardian_id`). Inviting never reveals whether a phone number has an account.

### 3.4 Reference data: `places`, `routes`, `route_checkpoints`

```sql
create table public.places (
  id        uuid primary key default gen_random_uuid(),
  name      text not null,
  name_ne   text,                          -- Nepali name
  province  text,
  lat       double precision not null check (lat between -90 and 90),
  lng       double precision not null check (lng between -180 and 180),
  is_active boolean not null default true,
  unique (name, province)
);

create table public.routes (
  id                     uuid primary key default gen_random_uuid(),
  origin_place_id        uuid not null references public.places(id),
  destination_place_id   uuid not null references public.places(id),
  highway_name           text,
  distance_km            numeric(6,1) not null check (distance_km > 0),
  typical_duration_min   integer check (typical_duration_min > 0),
  unique (origin_place_id, destination_place_id)
);

create table public.route_checkpoints (
  id                      uuid primary key default gen_random_uuid(),
  route_id                uuid not null references public.routes(id) on delete cascade,
  seq                     smallint not null,
  name                    text not null,
  lat                     double precision not null,
  lng                     double precision not null,
  distance_from_origin_km numeric(6,1) not null,
  radius_m                integer not null default 500,   -- geofence radius for "crossed"
  unique (route_id, seq)
);
```
Seed data lives in `supabase/seed/` or a dedicated data migration. Coordinates and distances must come from a verified source (OSM data or a surveyed list), not estimates. Trips on unknown routes still work without checkpoints (`trips.route_id` is null), and progress uses straight-line distance, which the UI labels "approx."

### 3.5 `trips`

```sql
create table public.trips (
  id                    uuid primary key,             -- client-generated UUID v7
  yatri_id              uuid not null references public.profiles(id) on delete cascade,
  route_id              uuid references public.routes(id),
  origin_name           text not null,
  origin_lat            double precision,
  origin_lng            double precision,
  destination_name      text not null,
  destination_lat       double precision,
  destination_lng       double precision,
  status                public.trip_status not null default 'active',
  started_at            timestamptz not null,          -- device time
  ended_at              timestamptz,
  expected_arrival_at   timestamptz,
  total_distance_km     numeric(6,1),
  travelled_km          numeric(7,2) not null default 0,
  is_delayed            boolean not null default false,
  -- denormalised "latest" snapshot for cheap guardian reads and Realtime
  last_lat              double precision,
  last_lng              double precision,
  last_speed_kmh        numeric(5,1),
  last_battery_pct      smallint check (last_battery_pct between 0 and 100),
  last_point_at         timestamptz,                   -- recorded_at of newest point
  last_synced_at        timestamptz,                   -- server time of latest upload
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  check (ended_at is null or ended_at >= started_at)
);
create index on public.trips (yatri_id, started_at desc);
create unique index one_active_trip_per_user on public.trips (yatri_id) where status = 'active';
```
`last_*` columns are maintained **only** by the `ingest_location_points` RPC. They are revoked from direct client update.

### 3.6 `trip_guardians`: explicit per-trip sharing

> **Implemented as `trip_shares`** (§8).

```sql
create table public.trip_guardians (
  trip_id      uuid not null references public.trips(id) on delete cascade,
  guardian_id  uuid not null references public.profiles(id) on delete cascade,
  added_at     timestamptz not null default now(),
  primary key (trip_id, guardian_id)
);
create index on public.trip_guardians (guardian_id);
```
Rows are inserted by `start_trip` only for guardians with an **accepted** link to the trip owner.

### 3.7 `location_points`

```sql
create table public.location_points (
  id            uuid primary key,                 -- client UUID v7 → dedupe key
  trip_id       uuid not null references public.trips(id) on delete cascade,
  user_id       uuid not null references public.profiles(id) on delete cascade,
  recorded_at   timestamptz not null,             -- device GPS fix time
  lat           double precision not null check (lat between -90 and 90),
  lng           double precision not null check (lng between -180 and 180),
  accuracy_m    real check (accuracy_m >= 0),
  speed_mps     real check (speed_mps >= 0),
  heading_deg   real,
  altitude_m    real,
  battery_pct   smallint check (battery_pct between 0 and 100),
  is_mock       boolean not null default false,   -- Android mock-location flag
  received_at   timestamptz not null default now()
);
create index on public.location_points (trip_id, recorded_at);
```
Volume estimate: one point every 15–30 s over a 7-hour trip is 840–1,680 rows, about 150 bytes each, so roughly 250 KB per trip. Plain tables are fine at this scale. Partition by month only if growth requires it.

### 3.8 `trip_events`

```sql
create table public.trip_events (
  id                uuid primary key,             -- client UUID v7
  trip_id           uuid not null references public.trips(id) on delete cascade,
  type              public.trip_event_type not null,
  occurred_at       timestamptz not null,
  checkpoint_id     uuid references public.route_checkpoints(id),
  payload           jsonb not null default '{}'::jsonb,  -- e.g. {"battery_pct":14}
  received_at       timestamptz not null default now()
);
create index on public.trip_events (trip_id, occurred_at);
```
Event titles and messages are **not stored**. The app renders them from `type` + `payload`, which keeps them localisable (English/Nepali).

### 3.9 `sos_alerts`

```sql
create table public.sos_alerts (
  id              uuid primary key,               -- client UUID v7
  user_id         uuid not null references public.profiles(id) on delete cascade,
  trip_id         uuid references public.trips(id) on delete set null,  -- SOS works outside a trip too
  triggered_at    timestamptz not null,
  lat             double precision,
  lng             double precision,
  accuracy_m      real,
  battery_pct     smallint,
  note            text check (char_length(note) <= 500),
  status          public.sos_status not null default 'active',
  resolved_at     timestamptz,
  sms_sent_offline boolean not null default false,  -- the device used the SMS composer path
  received_at     timestamptz not null default now()
);
create index on public.sos_alerts (user_id, triggered_at desc);
```

### 3.10 `device_tokens`

```sql
create table public.device_tokens (
  token       text primary key,
  user_id     uuid not null references public.profiles(id) on delete cascade,
  platform    text not null default 'android',
  updated_at  timestamptz not null default now()
);
create index on public.device_tokens (user_id);
```

### 3.11 `share_links` (later phase: no-install web tracking)

```sql
create table public.share_links (
  id          uuid primary key default gen_random_uuid(),
  trip_id     uuid not null references public.trips(id) on delete cascade,
  token_hash  bytea not null unique,           -- sha256 of a 32-byte random token; raw token never stored
  expires_at  timestamptz not null,
  revoked_at  timestamptz,
  created_at  timestamptz not null default now()
);
```
Read only through the `public-track` Edge Function, never through PostgREST.

### 3.12 Housekeeping
- `updated_at` trigger (`moddatetime` extension) on `profiles` and `trips`.
- **Retention** (`pg_cron`, daily): delete `location_points` for trips that ended more than **30 days** ago (this value awaits confirmation), and delete expired `share_links`.
- Storage bucket `avatars` (private). Path `avatars/{user_id}/avatar.jpg`. Policies allow the owner to read/write and linked guardians to read.

---

## 4. Row Level Security

### 4.1 Helper functions
Security-definer helpers avoid recursive policy evaluation between `trips` and `trip_guardians`. All are `stable`, `set search_path = ''`, and use fully qualified names.

```sql
create function public.is_trip_owner(p_trip uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.trips t where t.id = p_trip and t.yatri_id = (select auth.uid()));
$$;

create function public.can_view_trip(p_trip uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select public.is_trip_owner(p_trip)
      or exists (select 1 from public.trip_guardians g
                 where g.trip_id = p_trip and g.guardian_id = (select auth.uid()));
$$;

create function public.is_accepted_guardian_of(p_yatri uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.guardian_links l
                 where l.yatri_id = p_yatri and l.guardian_id = (select auth.uid())
                   and l.status = 'accepted');
$$;

create function public.is_linked_with(p_other uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.guardian_links l
                 where l.status = 'accepted'
                   and ((l.yatri_id = (select auth.uid()) and l.guardian_id = p_other)
                     or (l.guardian_id = (select auth.uid()) and l.yatri_id = p_other)));
$$;
```
Revoke `execute` on these from `anon`.

### 4.2 Policy matrix
All tables have `alter table … enable row level security;`. **No policy grants anything to `anon`.** Role in every policy: `authenticated`.

| Table | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| `profiles` | `id = auth.uid()` OR `is_linked_with(id)` | `id = auth.uid()` | `id = auth.uid()` (excluding revoked columns) | — (account deletion via RPC) |
| `guardian_links` | `yatri_id = auth.uid()` OR `guardian_id = auth.uid()` OR (`status='pending'` AND `invited_phone_e164 = my verified phone`) | `yatri_id = auth.uid()` AND `status='pending'` AND `guardian_id is null` | — (RPCs only: `respond_guardian_invite`, `revoke_guardian_link`) | — |
| `places`, `routes`, `route_checkpoints` | `true` | — | — | — |
| `trips` | `can_view_trip(id)` | `yatri_id = auth.uid()` | `yatri_id = auth.uid()` (only `status`, `ended_at`, `is_delayed`, `expected_arrival_at`) | — |
| `trip_guardians` | `is_trip_owner(trip_id)` OR `guardian_id = auth.uid()` | — (`start_trip` RPC) | — | `is_trip_owner(trip_id)` (stop sharing) |
| `location_points` | `can_view_trip(trip_id)` | — (`ingest_location_points` RPC) | — | — |
| `trip_events` | `can_view_trip(trip_id)` | `is_trip_owner(trip_id)` | — | — |
| `sos_alerts` | `user_id = auth.uid()` OR `is_accepted_guardian_of(user_id)` | `user_id = auth.uid()` | `user_id = auth.uid()` (only `status`, `resolved_at`) | — |
| `device_tokens` | `user_id = auth.uid()` | `user_id = auth.uid()` | `user_id = auth.uid()` | `user_id = auth.uid()` |
| `share_links` | `is_trip_owner(trip_id)` | — (RPC) | — (RPC revoke) | — |

"My verified phone" is `(select phone_e164 from public.profiles where id = auth.uid())`, wrapped in a security-definer helper `my_phone()`.

### 4.3 Revocation behaviour
- Revoking a guardian link also deletes that guardian's `trip_guardians` rows for the Yatri's **active** trips, which ends live access immediately.
- Completed trips stay visible to the guardians they were shared with, so their history remains. Whether a revoke also removes history access needs a product decision. The default is to remove it.

---

## 5. Realtime

```sql
alter publication supabase_realtime add table public.trips, public.trip_events, public.sos_alerts;
```
- Guardians subscribe to `postgres_changes` on `trips` (filter `id=eq.<trip_id>`) and on `trip_events` / `sos_alerts` for each trip or Yatri they follow. Realtime evaluates the **same RLS policies**, so a guardian only receives rows they can select.
- `location_points` is **not** published, to limit fan-out. Guardians get the latest position from the `trips.last_*` columns, and fetch the polyline on demand (`location_points` ordered by `recorded_at`).

---

## 6. RLS testing
- Tests use **pgTAP** in `supabase/tests/database/*.test.sql` and run with `supabase test db` against the local stack.
- Every table needs at least one test for each of these: the owner can read and write; a linked guardian can read only shared trips; an **unlinked user can read nothing**; `anon` can read nothing; a guardian cannot insert points; a user cannot set `phone_e164` or `trips.last_synced_at`; a pending invitee can see only their own invite.
- CI: `supabase db lint` + `supabase test db` on every change to `supabase/`.

---

## 7. Local database (Drift / SQLite)

File: `lib/core/database/app_database.dart`. **Implemented (schema v2):** `kv` (as `key_value_entries`), `local_trips` and `local_location_points` (see `tables/trip_tables.dart`). `local_trips` also has `owner_id` (the auth user) for per-account scoping on shared phones, plus `segment`, `paused_total_ms`, `distance_meters`, `point_count` and `last_point_at_ms`. The other tables below are still planned. Schema versioned with Drift `MigrationStrategy` and `drift_dev schema dump` snapshots plus generated migration tests.

| Table | Purpose | Key columns |
|---|---|---|
| `local_profile` | Cached own profile (works offline) | `id`, fields from `profiles`, `fetched_at` |
| `local_guardian_links` | Cached guardian list for trip start | mirrors `guardian_links` (accepted + pending) |
| `local_places`, `local_routes`, `local_route_checkpoints` | Offline place search and checkpoints | mirrors reference tables, `version` |
| `local_trips` | Trip state, including trips created offline | mirrors `trips` + `sync_status` |
| `local_location_points` | **Offline GPS buffer** | `id TEXT PK (uuid v7)`, `trip_id`, `recorded_at INTEGER (epoch ms UTC)`, `lat`, `lng`, `accuracy_m`, `speed_mps`, `heading_deg`, `altitude_m`, `battery_pct`, `is_mock`, `sync_status` (`pending`/`synced`), `attempts`, `last_error` |
| `local_trip_events` | Offline event buffer | `id`, `trip_id`, `type`, `occurred_at`, `checkpoint_id`, `payload_json`, `sync_status` |
| `outbox` | Ordered queue of non-point mutations | `seq INTEGER PK AUTOINCREMENT`, `op` (`start_trip`/`end_trip`/`set_delay`/`sos`/`resolve_sos`/`event`), `entity_id`, `payload_json`, `created_at`, `attempts`, `next_attempt_at`, `last_error` |
| `followed_trip_cache` | Guardian's last known view of each followed trip (stays useful when the guardian is offline) | `trip_id`, `snapshot_json`, `last_synced_at` |
| `kv` | Small settings: app mode, last sync per trip | `key`, `value` |

Indexes: `local_location_points(sync_status, recorded_at)`, `local_location_points(trip_id, recorded_at)`, `outbox(next_attempt_at)`.

**Rules**
- Every write lands in Drift first; the UI reads from Drift streams. This makes the app work identically online and offline.
- Uploads select `pending` rows **ordered by `recorded_at` ascending**, in batches of at most 200. Rows are marked `synced` **only for ids the server confirms** (see API_DESIGN §4.3).
- Synced points are pruned locally 7 days after their trip is completed.
- Store `DateTime` as UTC epoch ms. Format for display only in the presentation layer, in the device's local time zone (Nepal Time, +05:45).

## 8. Family sharing as implemented (migration `20261223000000_family_sharing.sql`)

Deviations from §3.3–3.7, and why:

- **Invite codes instead of phone invites.** `family_invites` stores only a SHA-256 hash of a one-time code (`XXXXX-XXXXX`, about 50 bits, from `gen_random_uuid()` bytes). Codes expire after 48 h, and an inviter can have at most 10 open. The code is shown once to the inviter, who hands it over in person or by message. This works without phone sign-in (still behind a flag) and never reveals whether a phone number has an account. Wrong codes are counted in `invite_attempts`: 10 per hour per user, then `rate_limited`.
- **`family_links`** (traveller → guardian, one active link per pair, `revoked_at`). **A link grants nothing by itself.**
- **`trips`** (server copy of a *shared* trip only; `id` = the phone's trip id). It holds the latest position (`last_lat/lng/accuracy_m/speed_mps/point_at`), `last_synced_at` and `point_count`, all maintained by `ingest_location_points`.
- **`trip_shares`** (trip, guardian, link, `shared_at`, `revoked_at`, `revoke_reason` = stopped | ended | unlinked). The guardian can still read their own revoked row, which holds no location, so the app can say *why* access ended.
- **`location_points`**: `id` = the phone's point id, so re-sending is a no-op.

**Access rule** (`can_view_trip`, used by the RLS on `trips` and `location_points`): the owner, or a guardian with an active share **and** an active link of the same traveller. Stopping sharing or removing the link removes access at once, including over Realtime. Ending the trip does not: since migration `20261230000000_guardian_past_trips.sql` it stays readable as a past trip (`status` `ended`; `cancelled` is allowed but not set by any app version yet). That migration also adds `origin_lat/lng` and `destination_lat/lng`, and restores shares that were revoked only because the trip ended.

**Writes** go only through `security definer` RPCs (`search_path=''`, each checks `auth.uid()`). No table has insert, update or delete grants. RLS is forced on all six tables; `anon` has no access; the `code_hash` column is not readable. 56 SQL checks in `supabase/tests/family_sharing_rls_test.sql` (including late and out-of-order backlog uploads and resends) cover traveller A, family member B and stranger C.

Local (Drift schema v3): `local_trips.share_state` (none | active | stop_pending | end_pending | stopped) and `last_uploaded_at_ms`. `local_location_points.sync_status` is pending | synced | rejected.

Schema v4 adds the plan made on Start travel to `local_trips`: `origin_lat/lng`, `destination_lat/lng`, `planned_distance_m`, `planned_duration_s` (all nullable: a trip can start offline from names only) and `share_with` (JSON array of the family members last chosen, so a failed share can be repeated; it grants no access). These columns exist only on the phone; the server's `trips` table does not have them.

Schema v5 adds `local_trips.arrived` (nullable): whether the trip ended within 2 km of its destination, by GPS or the traveller's own answer. Null for trips that ended earlier, which are shown as completed.

