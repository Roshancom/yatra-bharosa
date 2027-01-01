# Yatra Bharosa — API Design

The app talks to Supabase through `supabase_flutter`. There is no custom REST server. The API surface is:

| Layer                              | Used for                                                                               |
| ---------------------------------- | -------------------------------------------------------------------------------------- |
| **Supabase Auth**                  | Phone OTP sign-in, session persistence and refresh                                     |
| **PostgREST (table reads/writes)** | Simple reads and owner-only writes, all guarded by RLS                                 |
| **Postgres RPC functions**         | Multi-row or invariant-protecting operations (start trip, ingest points, SOS, invites) |
| **Realtime `postgres_changes`**    | Live trip, event and SOS updates for guardians                                         |
| **Edge Functions (Deno)**          | Anything needing secrets or third parties: FCM push, server SMS, public tracking page  |
| **Storage**                        | Profile photos (private bucket)                                                        |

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

## 2. Authentication (implemented in P3)

| Step                                      | Call                                                                                               | Notes                                                                                                              |
| ----------------------------------------- | -------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| Register                                  | `auth.signUp(email, password)`                                                                     | With "Confirm email" on, returns no session; a code here is emailed                                                |
| Verify email                              | `auth.verifyOTP(type: OtpType.signup, email, token)`                                               | Returns a session. Resend: `auth.resend(type: OtpType.signup, email)`                                              |
| Sign in                                   | `auth.signInWithPassword(email, password)`                                                         | `invalid_credentials` -> `AuthFailure.invalidCredentials`; `email_not_confirmed` sends the user to the code screen |
| Forgot password                           | `auth.resetPasswordForEmail(email)`                                                                | Always succeeds, so account existence is not revealed                                                              |
| Reset password                            | `auth.verifyOTP(type: OtpType.recovery, ...)` then `auth.updateUser(password)`                     | Auth events are held back until done; on failure the user is signed out again                                      |
| Phone sign-in (when `PHONE_AUTH_ENABLED`) | `auth.signInWithOtp(phone)`, `auth.verifyOTP(type: OtpType.sms, phone, token)`                     | Needs an SMS provider configured in Supabase                                                                       |
| Session state                             | `auth.currentUser` at startup, `auth.onAuthStateChange` afterwards                                 | Drives `SessionNotifier` and the go_router redirect                                                                |
| Session storage                           | `SecureSessionStorage` (Android Keystore)                                                          | Restored after restart, works offline                                                                              |
| Has profile?                              | `from('profiles').select().eq('id', uid).maybeSingle()`                                            | null -> `/create-profile`; offline falls back to the cached copy                                                   |
| Create profile                            | `from('profiles').insert({id: uid, full_name, contact_phone, city, emergency_contact_phone})`      | `phone_e164` comes from a server trigger and cannot be sent                                                        |
| Update profile                            | `from('profiles').update({...}).eq('id', uid)`                                                     | RLS limits it to the caller's own row                                                                              |
| Sign out                                  | `auth.signOut()` (local scope) + clear cached profile                                              | Works offline: the local session is removed first                                                                  |
| Upload avatar                             | `storage.from('avatars').upload('$uid/avatar.jpg', file, upsert: true)`, then update `avatar_path` | Later phase                                                                                                        |
| Delete account                            | `rpc('delete_my_account')`                                                                         | Required by Play policy. Later phase. Cascades all user data                                                       |

Router guard (`authRedirect` in `app_router.dart`, ARCHITECTURE ADR-15): no session → `/welcome`; unverified email → `/verify-email`; no profile → `/create-profile`; otherwise → `/yatri` or `/abhibhavak` (last mode, stored in Drift `kv`).

---

## 3. Endpoint catalogue

### 3.1 Guardians

| Operation            | Call                                                                                                                                           | Input                                            | Output / behaviour                                                                                                              |
| -------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------- |
| List my guardians    | `from('guardian_links').select('id,display_name,relation,status,guardian:profiles!guardian_id(id,full_name,avatar_path)').eq('yatri_id', uid)` | —                                                | Pending and accepted links                                                                                                      |
| Invite guardian      | `from('guardian_links').insert({...})`                                                                                                         | `invited_phone_e164`, `display_name`, `relation` | `201`. A duplicate gives `23505`, shown as "already invited". **Never reveals whether the phone has an account**                |
| My pending invites   | `from('guardian_links').select('id,relation,created_at,yatri:profiles!yatri_id(full_name)').eq('status','pending')`                            | —                                                | RLS limits results to invites for my verified phone                                                                             |
| Accept / decline     | `rpc('respond_guardian_invite', {p_link_id, p_accept})`                                                                                        |                                                  | Sets `guardian_id = auth.uid()`, `status`, `responded_at`. Error `YB_INVITE_NOT_FOUND` if the invite is not mine or not pending |
| Revoke (either side) | `rpc('revoke_guardian_link', {p_link_id})`                                                                                                     |                                                  | `status = 'revoked'` and removes `trip_guardians` rows for active trips                                                         |
| People I follow      | `from('guardian_links').select('yatri:profiles!yatri_id(id,full_name,avatar_path)').eq('guardian_id', uid).eq('status','accepted')`            |                                                  | Feeds the Abhibhavak "Following" tab                                                                                            |

### 3.2 Reference data (offline cache)

| Operation        | Call                                                                                                                    | Notes                                               |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------- |
| Places           | `from('places').select().eq('is_active', true)`                                                                         | Cached in Drift; refreshed at most daily            |
| Route for a pair | `from('routes').select('*, route_checkpoints(*)').eq('origin_place_id', a).eq('destination_place_id', b).maybeSingle()` | null → trip without checkpoints, "approx." distance |

### 3.3 Trips (Yatri)

| Operation            | Call                                                                                                                                                                                        | Input                                                                                                                                                                        | Behaviour                                                                                                                                                                                                                                                                            |
| -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Start trip**       | `rpc('start_trip', {...})`                                                                                                                                                                  | `p_trip_id`, `p_route_id?`, origin/destination name + lat/lng, `p_started_at`, `p_expected_arrival_at?`, `p_total_distance_km?`, `p_guardian_ids uuid[]`, `p_start_event_id` | One transaction: insert `trips`, insert `trip_guardians` **only for accepted guardians** (others → `YB_GUARDIAN_NOT_LINKED`), insert a `trip_started` event. Fails with `YB_ACTIVE_TRIP_EXISTS` if another trip is active. Re-sending the same `p_trip_id` returns the existing trip |
| **Ingest points**    | `rpc('ingest_location_points', {p_trip_id, p_points, p_travelled_km})`                                                                                                                      | `p_points`: JSON array (≤ 200) of `{id, recorded_at, lat, lng, accuracy_m, speed_mps, heading_deg, altitude_m, battery_pct, is_mock}`                                        | See §4.3                                                                                                                                                                                                                                                                             |
| Report / clear delay | `rpc('set_trip_delay', {p_trip_id, p_delayed, p_event_id, p_occurred_at})`                                                                                                                  |                                                                                                                                                                              | Updates `is_delayed` and inserts a `delay_reported`/`delay_cleared` event, idempotent on `p_event_id`                                                                                                                                                                                |
| Record event         | `from('trip_events').upsert({...}, onConflict: 'id', ignoreDuplicates: true)`                                                                                                               | `checkpoint_crossed`, `low_battery`, `went_offline`, `back_online`                                                                                                           | Detected on the device so it works offline                                                                                                                                                                                                                                           |
| **End trip**         | `rpc('end_trip', {p_trip_id, p_ended_at, p_travelled_km, p_event_id})`                                                                                                                      |                                                                                                                                                                              | `status = 'completed'`, `ended_at`, inserts `trip_completed`. Idempotent. Points recorded before `ended_at` can still be ingested afterwards (offline catch-up)                                                                                                                      |
| My active trip       | `from('trips').select().eq('yatri_id', uid).eq('status','active').maybeSingle()`                                                                                                            |                                                                                                                                                                              | Restores state after a reinstall                                                                                                                                                                                                                                                     |
| My history           | `from('trips').select('id,origin_name,destination_name,started_at,ended_at,travelled_km,status').eq('yatri_id', uid).neq('status','active').order('started_at', ascending: false).range(…)` |                                                                                                                                                                              | Paged, 20 per page                                                                                                                                                                                                                                                                   |

### 3.4 Following (Abhibhavak)

| Operation                     | Call                                                                                                    | Notes                                                        |
| ----------------------------- | ------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------ |
| Followed active trips         | `from('trips').select('*, yatri:profiles!yatri_id(full_name,avatar_path)').eq('status','active')`       | RLS (`can_view_trip`) returns only trips shared with me      |
| Trip detail                   | `from('trips').select('*, route:routes(*, route_checkpoints(*))').eq('id', tripId).single()`            |                                                              |
| Route polyline                | `from('location_points').select('recorded_at,lat,lng').eq('trip_id', id).order('recorded_at').range(…)` | Fetch once, then append from Realtime `trips.last_*` updates |
| Events                        | `from('trip_events').select().eq('trip_id', id).order('occurred_at', ascending: false).limit(50)`       |                                                              |
| History                       | `from('trips')…neq('status','active')`                                                                  | The same RLS scope gives "trips shared with me"              |
| Active SOS of people I follow | `from('sos_alerts').select('*, user:profiles!user_id(full_name)').eq('status','active')`                |                                                              |

"Last synced" shown to guardians = `trips.last_synced_at` (server time), and "last GPS fix" = `trips.last_point_at`. Both are shown, so a gap between them reveals buffered offline data.

### 3.5 SOS

| Operation            | Call                                                                                                                             | Behaviour                                                                                                                                                                                     |
| -------------------- | -------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Trigger              | `rpc('trigger_sos', {p_id, p_trip_id?, p_triggered_at, p_lat, p_lng, p_accuracy_m, p_battery_pct, p_note?, p_sms_sent_offline})` | Idempotent on `p_id`. The insert fires a database webhook to the `notify` Edge Function (push to all accepted guardians) and to optional server SMS. Works **with or without** an active trip |
| Resolve ("I'm safe") | `rpc('resolve_sos', {p_id, p_resolved_at})`                                                                                      | `status = 'resolved'` and notifies guardians                                                                                                                                                  |

### 3.6 Devices

| Operation          | Call                                                                                                                                             |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| Register FCM token | `from('device_tokens').upsert({token, user_id: uid, platform: 'android', updated_at: now})` on sign-in and on `FirebaseMessaging.onTokenRefresh` |
| Unregister         | `from('device_tokens').delete().eq('token', token)` on sign-out                                                                                  |

### 3.7 Later phase: web tracking link

| Operation     | Call                                                                    | Behaviour                                                                                                                                                                                          |
| ------------- | ----------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Create        | `rpc('create_share_link', {p_trip_id, p_ttl_hours})`                    | Returns the **raw token once**. Only the SHA-256 hash is stored. Defaults to expiring 24 h after the trip ends                                                                                     |
| Revoke        | `rpc('revoke_share_link', {p_id})`                                      |                                                                                                                                                                                                    |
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

| Channel                 | Subscription                                                         | Updates                                                   |
| ----------------------- | -------------------------------------------------------------------- | --------------------------------------------------------- |
| `trip:<trip_id>`        | `postgres_changes` UPDATE on `public.trips` filter `id=eq.<trip_id>` | Position, speed, battery, `last_synced_at`, delay, status |
| `trip-events:<trip_id>` | INSERT on `public.trip_events` filter `trip_id=eq.<trip_id>`         | Checkpoint crossed, low battery, completed                |
| `sos:<user_id>`         | INSERT/UPDATE on `public.sos_alerts` filter `user_id=eq.<yatri_id>`  | SOS triggered / resolved                                  |

Rules: subscribe only while the relevant screen is visible (FCM handles the background case). Resubscribe on reconnect, then **refetch the row** so no updates are missed during the gap. RLS applies to every message.

---

## 6. Edge Functions

| Function               | Trigger                                                                                                                                                                      | Does                                                                                                                                                                                                                                                              | Secrets                                                 |
| ---------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------- |
| `notify`               | Database webhooks: INSERT on `trip_events` (types `trip_started`, `checkpoint_crossed`, `low_battery`, `trip_completed`, `delay_reported`) and INSERT/UPDATE on `sos_alerts` | Finds the recipients (the trip's guardians from `trip_guardians`, or accepted guardians for SOS), loads their `device_tokens`, sends **FCM HTTP v1** messages (SOS = high priority, its own notification channel), and deletes tokens FCM reports as unregistered | `FCM_SERVICE_ACCOUNT_JSON`, service-role key (built in) |
| `sos-sms` (optional)   | Called by `notify` for SOS                                                                                                                                                   | Sends SMS through a Nepal SMS gateway to guardians and the emergency contact                                                                                                                                                                                      | `SMS_GATEWAY_TOKEN`                                     |
| `public-track` (later) | HTTPS GET                                                                                                                                                                    | Token-based read-only trip view                                                                                                                                                                                                                                   | —                                                       |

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

Implemented in `lib/core/error/app_failure.dart` (see ARCHITECTURE.md ADR-07):

```dart
sealed class AppFailure implements Exception { String get userMessage; bool get isRetryable; }
// NetworkFailure, SessionExpiredFailure, PermissionDeniedFailure, NotFoundFailure,
// ConflictFailure(code), ValidationFailure(code), LocalStorageFailure,
// ConfigurationFailure, FeatureUnavailableFailure, UnexpectedFailure
```

Repositories wrap calls in `ErrorMapper.guard` and throw typed failures, which `AsyncNotifier` exposes as `AsyncError`. There is no separate `Result` type. Screens render loading, error (with retry) and empty states for every async provider. That replaces v1's `main.dart` behaviour of turning any error into a full-screen crash.

---

## 10. Domain contracts (Flutter)

These replace v1's synchronous `TripRepository`:

```dart
// Implemented in P3 (features/auth/domain/repositories). Failures are AppFailures.
abstract interface class AuthRepository {
  AuthUser? get currentUser;                     // restored session, no network
  Stream<AuthUser?> authStateChanges();          // sign-in / sign-out only
  Future<SignUpOutcome> signUpWithEmail({required String email, required String password});
  Future<void> signInWithEmail({required String email, required String password});
  Future<void> verifyEmail({required String email, required String code});
  Future<void> resendVerificationEmail(String email);
  Future<void> sendPasswordResetCode(String email);
  Future<void> resetPassword({required String email, required String code, required String newPassword});
  Future<void> requestPhoneOtp(String phoneE164);
  Future<void> verifyPhoneOtp({required String phoneE164, required String code});
  Future<void> signOut();
}
abstract interface class ProfileRepository {     // Supabase + local cache (offline start)
  Future<UserProfile?> fetchMyProfile(String userId);
  Future<UserProfile> createProfile(String userId, ProfileDraft draft);
  Future<UserProfile> updateProfile(String userId, ProfileDraft draft);
  Future<void> clearLocal();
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

## 11. Family sharing as implemented (P4/P8 core)

All calls are authenticated. Errors are `YB_*` codes (§9).

| RPC                                                                         | Who           | Does                                                                                                                                                  |
| --------------------------------------------------------------------------- | ------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| `create_family_invite(p_label, p_relation)` → `(id, code, expires_at)`      | traveller     | One-time code, valid 48 h, at most 10 open. Name and relation are required (`YB_INVALID_LABEL`, `YB_INVALID_RELATION`)                                                                                                            |
| `revoke_family_invite(p_invite)`                                            | inviter       | Cancels an unused invite                                                                                                                              |
| `accept_family_invite(p_code)` → `(status, link_id, traveller_name)`        | family member | `status` is ok, invalid, own, exists or rate_limited. Returns a status instead of raising, so failed attempts are recorded                            |
| `list_family()`                                                             | both          | Active links in both directions, with display names. A traveller also gets their guardians' contact and emergency numbers. A guardian gets only the contact number of a traveller they follow. `photo_path` is returned to both sides. Profiles stay private                                                                            |
| `remove_family_link(p_link)`                                                | either side   | Also revokes every share made through that link                                                                                                       |
| `share_trip(p_trip, p_origin, p_destination, p_started_at, p_guardian_ids, p_origin_lat?, p_origin_lng?, p_destination_lat?, p_destination_lng?)` | owner         | Creates the server trip on first use. Every guardian must have an active link (`YB_NOT_FAMILY`). The list becomes the exact set of people with access |
| `stop_trip_sharing(p_trip)`                                                 | owner         | Revokes all access; recording continues on the phone                                                                                                  |
| `end_shared_trip(p_trip, p_ended_at, p_arrived?)`                                       | owner         | Trip ended (`incomplete` when `p_arrived` is false, else `ended`); guardians keep read access                                                                                                                |
| `ingest_location_points(p_trip, p_points jsonb ≤ 500)` → `uuid[]`           | owner         | Stores valid points (skips invalid ones), ignores known ids, and returns the ids stored. Updates `last_*`, `last_synced_at` and `point_count`         |

**Profile photos** (Storage, private bucket `profile-photos`, JPEG, at most 2 MB): `<user>/<photo>.jpg` and `<user>/<photo>_thumb.jpg`. Only the owner uploads and deletes; the owner and people with an active family link read. `profiles.photo_path` holds the first path. `ProfilePhotoSync` uploads, saves the path, then deletes the old files.

**Guardian reads** (RLS): `trip_shares` (own rows) with embedded `trips`; `trips?id=eq.`; `location_points?trip_id=eq.&order=recorded_at`.

**Realtime**: one channel per watched trip, `trip-view:<id>`:

- `trips` UPDATE, filtered `id=eq.<id>`
- `location_points` INSERT, filtered `trip_id=eq.<id>`
- `trip_shares` changes, filtered `trip_id=eq.<id>`

The "Shared with you" list has its own channel, `shared-with-me:<n>`: `trip_shares` changes filtered `guardian_id=eq.<me>`, and `trips` UPDATE filtered to the active trips. Each event reloads the list; it also reloads every 30 s.

Realtime applies the same RLS. The app also reloads every 60 s, on app resume and after reconnecting.

**Client sync** (`TripShareSync`, scheduled by `SyncScheduler`, ADR-23): sharing decisions are stored locally first.

- Pending points of shared trips are sent oldest first, 200 per batch. Only returned ids are marked synced; refused ids are marked rejected.
- Then `stop_trip_sharing` or `end_shared_trip` is sent if pending, the latter only after the trip's last point.
- Triggers: a new point (3 s debounce), app start and resume, the network returning (immediate), retry with backoff and jitter (5 s up to 2 min), a 2 min poll, and sign-out.
- Every call has a 20 s timeout.

Guardians judge freshness by `last_point_at`; see ADR-23.
