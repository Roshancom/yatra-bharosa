# Yatra Bharosa — API Design

The app talks to Supabase through `supabase_flutter`. There is no custom REST server. The API surface is:

| Layer | Used for |
|---|---|
| **Supabase Auth** | Phone OTP sign-in, session persistence and refresh |
| **PostgREST (table reads/writes)** | Simple reads and owner-only writes, all guarded by RLS |
| **Postgres RPC functions** | Multi-row or invariant-protecting operations (start trip, ingest points, SOS, invites) |
| **Realtime `postgres_changes`** | Live trip, event and SOS updates for guardians |
| **Edge Functions (Deno)** | Anything needing secrets or third parties: FCM push, server SMS, public tracking page |
| **Storage** | Profile photos (private bucket) |

Database tables, RLS and RPC internals are in `DATABASE_DESIGN.md`.

---

## 1. Conventions

- **Auth:** every request carries the user JWT, which `supabase_flutter` adds automatically. There are no anonymous data endpoints. The app ships only `SUPABASE_URL` and the **publishable (anon) key**, passed with `--dart-define-from-file`. The service-role key and FCM credentials exist only as Edge Function secrets.
- **Ids:** the client generates UUID v7 for `trips`, `location_points`, `trip_events` and `sos_alerts`. Every create is **idempotent**: re-sending the same id is a no-op that returns success.
- **Time:** ISO-8601 UTC `timestamptz`. `recorded_at`/`occurred_at`/`triggered_at` are device times; `received_at`/`last_synced_at` are server times.
- **Phone numbers:** E.164 (`+9779841234567`), normalised on the client before sending and checked by the database.
- **Errors:** RPCs raise with `SQLSTATE 'P0001'` and a message prefixed with a stable code (`YB_TRIP_NOT_FOUND: …`). The data layer maps these to typed failures (§9).
- **Compatibility:** RPC signatures are never changed in place. A breaking change gets a new function name (`start_trip_v2`), and the old one is kept until the minimum app version moves past it.

---

## 2. Authentication

| Step | Call | Notes |
|---|---|---|
| Request code | `auth.signInWithOtp(phone: '+977…')` | Needs an SMS provider configured in Supabase Auth. Rate-limited by Supabase |
| Verify | `auth.verifyOTP(type: OtpType.sms, phone, token)` | Returns a session. `supabase_flutter` persists and refreshes it |
| Session state | `auth.onAuthStateChange` stream | Drives the go_router redirect |
| Has profile? | `from('profiles').select().eq('id', uid).maybeSingle()` | null → `/create-profile` |
| Create/update profile | `from('profiles').upsert({id: uid, full_name, city, emergency_contact_name, emergency_contact_phone})` | `phone_e164` comes from a server trigger and cannot be sent |
| Upload avatar | `storage.from('avatars').upload('$uid/avatar.jpg', file, upsert: true)`, then update `avatar_path` | |
| Sign out | `auth.signOut()` + delete this device's token + clear Drift user tables | Blocked while a trip is active unless the user ends it |
| Delete account | `rpc('delete_my_account')` | Required by Play policy. Cascades all user data |

Router guard: no session → `/welcome`; session without a profile → `/create-profile`; otherwise → `/yatri` or `/abhibhavak` (last mode, stored in Drift `kv`).

---

## 3. Endpoint catalogue

### 3.1 Guardians

| Operation | Call | Input | Output / behaviour |
|---|---|---|---|
| List my guardians | `from('guardian_links').select('id,display_name,relation,status,guardian:profiles!guardian_id(id,full_name,avatar_path)').eq('yatri_id', uid)` | — | Pending and accepted links |
| Invite guardian | `from('guardian_links').insert({...})` | `invited_phone_e164`, `display_name`, `relation` | `201`. A duplicate gives `23505`, shown as "already invited". **Never reveals whether the phone has an account** |
| My pending invites | `from('guardian_links').select('id,relation,created_at,yatri:profiles!yatri_id(full_name)').eq('status','pending')` | — | RLS limits results to invites for my verified phone |
| Accept / decline | `rpc('respond_guardian_invite', {p_link_id, p_accept})` | | Sets `guardian_id = auth.uid()`, `status`, `responded_at`. Error `YB_INVITE_NOT_FOUND` if the invite is not mine or not pending |
| Revoke (either side) | `rpc('revoke_guardian_link', {p_link_id})` | | `status = 'revoked'` and removes `trip_guardians` rows for active trips |
| People I follow | `from('guardian_links').select('yatri:profiles!yatri_id(id,full_name,avatar_path)').eq('guardian_id', uid).eq('status','accepted')` | | Feeds the Abhibhavak "Following" tab |

### 3.2 Reference data (offline cache)

| Operation | Call | Notes |
|---|---|---|
| Places | `from('places').select().eq('is_active', true)` | Cached in Drift; refreshed at most daily |
| Route for a pair | `from('routes').select('*, route_checkpoints(*)').eq('origin_place_id', a).eq('destination_place_id', b).maybeSingle()` | null → trip without checkpoints, "approx." distance |

### 3.3 Trips (Yatri)

| Operation | Call | Input | Behaviour |
|---|---|---|---|
| **Start trip** | `rpc('start_trip', {...})` | `p_trip_id`, `p_route_id?`, origin/destination name + lat/lng, `p_started_at`, `p_expected_arrival_at?`, `p_total_distance_km?`, `p_guardian_ids uuid[]`, `p_start_event_id` | One transaction: insert `trips`, insert `trip_guardians` **only for accepted guardians** (others → `YB_GUARDIAN_NOT_LINKED`), insert a `trip_started` event. Fails with `YB_ACTIVE_TRIP_EXISTS` if another trip is active. Re-sending the same `p_trip_id` returns the existing trip |
| **Ingest points** | `rpc('ingest_location_points', {p_trip_id, p_points, p_travelled_km})` | `p_points`: JSON array (≤ 200) of `{id, recorded_at, lat, lng, accuracy_m, speed_mps, heading_deg, altitude_m, battery_pct, is_mock}` | See §4.3 |
| Report / clear delay | `rpc('set_trip_delay', {p_trip_id, p_delayed, p_event_id, p_occurred_at})` | | Updates `is_delayed` and inserts a `delay_reported`/`delay_cleared` event, idempotent on `p_event_id` |
| Record event | `from('trip_events').upsert({...}, onConflict: 'id', ignoreDuplicates: true)` | `checkpoint_crossed`, `low_battery`, `went_offline`, `back_online` | Detected on the device so it works offline |
| **End trip** | `rpc('end_trip', {p_trip_id, p_ended_at, p_travelled_km, p_event_id})` | | `status = 'completed'`, `ended_at`, inserts `trip_completed`. Idempotent. Points recorded before `ended_at` can still be ingested afterwards (offline catch-up) |
| My active trip | `from('trips').select().eq('yatri_id', uid).eq('status','active').maybeSingle()` | | Restores state after a reinstall |
| My history | `from('trips').select('id,origin_name,destination_name,started_at,ended_at,travelled_km,status').eq('yatri_id', uid).neq('status','active').order('started_at', ascending: false).range(…)` | | Paged, 20 per page |

### 3.4 Following (Abhibhavak)

| Operation | Call | Notes |
|---|---|---|
| Followed active trips | `from('trips').select('*, yatri:profiles!yatri_id(full_name,avatar_path)').eq('status','active')` | RLS (`can_view_trip`) returns only trips shared with me |
| Trip detail | `from('trips').select('*, route:routes(*, route_checkpoints(*))').eq('id', tripId).single()` | |
| Route polyline | `from('location_points').select('recorded_at,lat,lng').eq('trip_id', id).order('recorded_at').range(…)` | Fetch once, then append from Realtime `trips.last_*` updates |
| Events | `from('trip_events').select().eq('trip_id', id).order('occurred_at', ascending: false).limit(50)` | |
| History | `from('trips')…neq('status','active')` | The same RLS scope gives "trips shared with me" |
| Active SOS of people I follow | `from('sos_alerts').select('*, user:profiles!user_id(full_name)').eq('status','active')` | |

"Last synced" shown to guardians = `trips.last_synced_at` (server time), and "last GPS fix" = `trips.last_point_at`. Both are shown, so a gap between them reveals buffered offline data.

### 3.5 SOS

| Operation | Call | Behaviour |
|---|---|---|
| Trigger | `rpc('trigger_sos', {p_id, p_trip_id?, p_triggered_at, p_lat, p_lng, p_accuracy_m, p_battery_pct, p_note?, p_sms_sent_offline})` | Idempotent on `p_id`. The insert fires a database webhook to the `notify` Edge Function (push to all accepted guardians) and to optional server SMS. Works **with or without** an active trip |
| Resolve ("I'm safe") | `rpc('resolve_sos', {p_id, p_resolved_at})` | `status = 'resolved'` and notifies guardians |

### 3.6 Devices

| Operation | Call |
|---|---|
| Register FCM token | `from('device_tokens').upsert({token, user_id: uid, platform: 'android', updated_at: now})` on sign-in and on `FirebaseMessaging.onTokenRefresh` |
| Unregister | `from('device_tokens').delete().eq('token', token)` on sign-out |

### 3.7 Later phase: web tracking link

| Operation | Call | Behaviour |
|---|---|---|
| Create | `rpc('create_share_link', {p_trip_id, p_ttl_hours})` | Returns the **raw token once**. Only the SHA-256 hash is stored. Defaults to expiring 24 h after the trip ends |
| Revoke | `rpc('revoke_share_link', {p_id})` | |
| View (public) | `GET https://<project>.supabase.co/functions/v1/public-track?t=<token>` | The Edge Function hashes the token, checks expiry/revocation, and returns a minimal view: first name, route, last position, `last_synced_at`, ETA. It never returns a phone number or full history |

---

## 4. RPC contracts (key ones)

All are `security definer`, `set search_path = ''`, check `auth.uid()` first, and `revoke execute … from anon`.

### 4.1 `start_trip` → `trips` row (JSON)
Validates: the caller is authenticated; there is no other active trip unless it is this same id; every `p_guardian_ids` entry has an accepted link with the caller; coordinates are in range; `p_started_at` is not more than 5 minutes in the future.

### 4.2 `end_trip` → `trips` row
Validates ownership and `p_ended_at >= started_at`. Calling it on an already completed trip returns that trip unchanged.

### 4.3 `ingest_location_points`
```
input : p_trip_id uuid, p_points jsonb (array ≤ 200), p_travelled_km numeric
output: { "accepted_ids": uuid[], "last_synced_at": timestamptz, "rejected": [{ "id": uuid, "reason": text }] }
```
1. The caller must own the trip. If not → `YB_TRIP_NOT_FOUND`.
2. Per point: reject (do not error the batch) if `recorded_at > now() + 5 min`, if `recorded_at < trips.started_at - 5 min`, if `recorded_at > ended_at + 5 min` for completed trips, or if coordinates are out of range.
3. `insert … on conflict (id) do nothing`. `accepted_ids` contains **both newly inserted and already-present ids**, so the client can safely mark retries as synced.
4. If the batch contains a point newer than `trips.last_point_at`, update `last_lat/lng/speed/battery/last_point_at` from that point. Always set `last_synced_at = now()`, and set `travelled_km = greatest(travelled_km, p_travelled_km)`.
5. The client marks **only `accepted_ids` and `rejected` ids** as done. Anything else stays `pending`.

### 4.4 Other RPCs
`respond_guardian_invite`, `revoke_guardian_link`, `set_trip_delay`, `trigger_sos`, `resolve_sos`, `delete_my_account`, `create_share_link`, `revoke_share_link`. Each follows the same pattern: ownership check, idempotency on a client id where one exists, stable error codes.

---

## 5. Realtime subscriptions (guardian side)

| Channel | Subscription | Updates |
|---|---|---|
| `trip:<trip_id>` | `postgres_changes` UPDATE on `public.trips` filter `id=eq.<trip_id>` | Position, speed, battery, `last_synced_at`, delay, status |
| `trip-events:<trip_id>` | INSERT on `public.trip_events` filter `trip_id=eq.<trip_id>` | Checkpoint crossed, low battery, completed |
| `sos:<user_id>` | INSERT/UPDATE on `public.sos_alerts` filter `user_id=eq.<yatri_id>` | SOS triggered / resolved |

Rules: subscribe only while the relevant screen is visible (FCM handles the background case). Resubscribe on reconnect, then **refetch the row** so no updates are missed during the gap. RLS applies to every message.

---

## 6. Edge Functions

| Function | Trigger | Does | Secrets |
|---|---|---|---|
| `notify` | Database webhooks: INSERT on `trip_events` (types `trip_started`, `checkpoint_crossed`, `low_battery`, `trip_completed`, `delay_reported`) and INSERT/UPDATE on `sos_alerts` | Finds the recipients (the trip's guardians from `trip_guardians`, or accepted guardians for SOS), loads their `device_tokens`, sends **FCM HTTP v1** messages (SOS = high priority, its own notification channel), and deletes tokens FCM reports as unregistered | `FCM_SERVICE_ACCOUNT_JSON`, service-role key (built in) |
| `sos-sms` (optional) | Called by `notify` for SOS | Sends SMS through a Nepal SMS gateway to guardians and the emergency contact | `SMS_GATEWAY_TOKEN` |
| `public-track` (later) | HTTPS GET | Token-based read-only trip view | — |

The webhook requests carry a shared secret header, which the function verifies before doing anything.

---

## 7. SMS fallback when offline

Android policy restricts the `SEND_SMS` permission to default SMS apps and approved exceptions. The app therefore:
1. **With data:** uses `trigger_sos` → Edge Function → push and (optionally) server SMS. No SMS permission is needed.
2. **Without data:** opens the system SMS composer (`sms:` URI via `url_launcher`). Recipients are the accepted guardians' phone numbers plus the emergency contact, and the body is prefilled. **The user taps Send.** The SOS is still recorded in Drift with `sms_sent_offline = true` and uploaded once data returns.
   Body format, reusing v1: `YB SOS|<name>|near <checkpoint or lat,lng>|<km> km|BAT <n>%|https://maps.google.com/?q=<lat>,<lng>`.
3. Periodic "progress by SMS" during a trip (v1's SMS channel) is **dropped**. It cannot be automatic without `SEND_SMS`. Guardians instead see "last synced X min ago" and an "offline" state.

---

## 8. Sync protocol (client)

Implemented in `lib/features/sync/` as a single `SyncEngine` (one at a time, guarded by a mutex).

**Triggers:** connectivity regained (`connectivity_plus`, then a real reachability check against Supabase); a timer every 30 s while a trip is active; app resume; the foreground tracking service after every N new points; and a WorkManager periodic job (≥ 15 min) to catch up after the app is killed.

**Order per run:**
1. Refresh the session if it has expired (a failure means stop and surface a "sign in again" state; data stays local).
2. **Outbox**, strictly in `seq` order: `start_trip` → `set_delay`/`event` → `end_trip` → `sos`/`resolve_sos`. A trip must exist on the server before its points are sent.
3. **Location points** per trip, `pending` ordered by `recorded_at ASC`, in batches of 200 → `ingest_location_points` → mark `accepted_ids` + `rejected` as synced.
4. **Trip events**, `pending` ordered by `occurred_at ASC` → upsert with `ignoreDuplicates`.
5. Save `last_synced_at` from the server response into Drift for the UI.

**Retry:** exponential backoff of 5 s → 10 s → … → max 5 min, with ±20% jitter. Each item keeps `attempts` and `last_error`. Network errors retry indefinitely. Validation errors (`YB_*` codes other than transient ones) move the item to a `failed` state that is visible in a diagnostics screen, so they never block the queue. A `23505` duplicate means **success**.

---

## 9. Error model (Flutter)

```dart
sealed class AppFailure { const AppFailure(); }
final class NetworkFailure      extends AppFailure {}        // SocketException, timeouts
final class SessionExpired      extends AppFailure {}        // 401 / refresh failed
final class PermissionDenied    extends AppFailure {}        // 42501 RLS
final class NotFound            extends AppFailure {}        // YB_*_NOT_FOUND, PGRST116
final class Conflict            extends AppFailure { final String code; }  // YB_ACTIVE_TRIP_EXISTS, 23505
final class ValidationFailure   extends AppFailure { final String code; }
final class UnexpectedFailure   extends AppFailure { final Object error; }
```
Repositories return `Future<Result<T, AppFailure>>` or throw typed failures that `AsyncNotifier` exposes as `AsyncError`. Screens render loading, error (with retry) and empty states for every async provider. That replaces v1's `main.dart` behaviour of turning any error into a full-screen crash.

---

## 10. Domain contracts (Flutter)

These replace v1's synchronous `TripRepository`:

```dart
abstract interface class AuthRepository {
  Stream<AuthState> authStateChanges();
  Future<void> requestOtp(String phoneE164);
  Future<void> verifyOtp(String phoneE164, String code);
  Future<void> signOut();
}
abstract interface class ProfileRepository {
  Stream<Profile?> watchMyProfile();             // Drift-backed
  Future<void> saveProfile(ProfileDraft draft);  // local + remote
}
abstract interface class GuardianRepository {
  Stream<List<GuardianLink>> watchMyGuardians();
  Stream<List<GuardianInvite>> watchMyInvites();
  Future<void> invite({required String phoneE164, required String name, String? relation});
  Future<void> respond(String linkId, {required bool accept});
  Future<void> revoke(String linkId);
}
abstract interface class TripRepository {
  Stream<Trip?> watchActiveTrip();
  Future<Trip> startTrip(TripDraft draft);       // writes Drift + outbox
  Future<void> endTrip(String tripId);
  Future<void> setDelay(String tripId, bool delayed);
  Stream<List<Trip>> watchHistory();
}
abstract interface class LocationTracker {        // foreground service + geolocator
  Stream<LocationFix> fixes();
  Future<void> start(String tripId);
  Future<void> stop();
}
abstract interface class FollowRepository {
  Stream<List<FollowedTrip>> watchFollowedTrips();   // REST + Realtime + Drift cache
  Stream<FollowedTripDetail> watchTrip(String tripId);
}
abstract interface class SosRepository {
  Future<SosResult> trigger({String? tripId, String? note});  // online → RPC; offline → SMS composer + queue
  Future<void> resolve(String sosId);
}
abstract interface class SyncEngine {
  Stream<SyncStatus> status();                   // pending counts, last synced, error
  Future<void> syncNow();
}
```
