# Yatra Bharosa — Development Roadmap

Based on `PROJECT_AUDIT.md`. The schema is in `DATABASE_DESIGN.md` and the contracts in `API_DESIGN.md`.

**Guiding rules (from CLAUDE.md):** keep the existing design and working UI; replace simulations with real implementations instead of adding more mocks; ship schema changes only as migrations with RLS tests; finish and test each phase before starting the next.

---

## 1. Order of development at a glance

```
P0 Baseline & setup
 └─ P1 Architecture refactor (no behaviour change)
     ├─ P2 Supabase foundation (schema, RLS, tests)
     │   └─ P3 Auth & profiles
     │       └─ P4 Guardian invites & linking
     │           └─ P5 Trip lifecycle (offline-first, outbox)
     │               └─ P6 Real GPS tracking (foreground + background)
     │                   └─ P7 Sync engine
     │                       ├─ P8 Guardian live view (Realtime + flutter_map)
     │                       │   └─ P9 Checkpoints, delay & battery events
     │                       └─ P10 SOS + push notifications (FCM)
     │                           └─ P11 History, polish & release hardening
     └─ (P1 also unblocks: bundled fonts, error states)
P12 (optional, later) No-install web tracking link
```

Why this order: identity (P3) has to exist before consent (P4), and consent before any data can be shared (P5). Points must persist locally (P5/P6) before sync (P7), and sync before guardians can see anything real (P8). SOS (P10) depends on guardians, location and push, so it comes after them. P8 and P10 can run in parallel once P7 is done.

---

## 2. Target code structure

The structure is feature-first, with clean architecture inside each feature. The existing `core/theme` and `core/widgets` move unchanged.

```
lib/
├── main.dart                     bootstrap: env, Supabase.initialize, Drift, Firebase, ProviderScope
├── app.dart                      YatraBharosaApp (from v1 main.dart)
├── core/
│   ├── config/env.dart           reads --dart-define values (URL, publishable key)
│   ├── database/                 Drift AppDatabase, tables, migrations
│   ├── error/                    AppFailure, ErrorMapper, ErrorReporter
│   ├── router/app_router.dart    (v1, new redirect logic)
│   ├── theme/                    (v1, unchanged)
│   ├── widgets/                  (v1, unchanged; AsyncValueView added)
│   └── utils/                    phone normaliser, geo math, time formatting
├── features/
│   ├── auth/        {domain, data, presentation}   welcome, login (OTP), create profile, profile tab
│   ├── guardians/   {domain, data, presentation}   guardian list, invite, pending invites
│   ├── places/      {domain, data}                 places/routes cache
│   ├── trips/       {domain, data, presentation}   start travel, live trip, my trips
│   ├── tracking/    {domain, data}                 LocationTracker, permissions, battery
│   ├── sync/        {domain, data}                 SyncEngine, outbox, connectivity
│   ├── following/   {domain, data, presentation}   abhibhavak following, map, history
│   ├── sos/         {domain, data, presentation}
│   └── notifications/ {data}                       FCM token, local notification channels
supabase/
├── config.toml
├── migrations/                   timestamped SQL
├── seed.sql                      places/routes/checkpoints (verified data)
├── functions/notify/, functions/public-track/
└── tests/database/*.test.sql     pgTAP RLS tests
test/
├── fakes/                        v1 Mock* classes moved here
├── unit/, widget/, integration/
env/dev.json, env/prod.json       gitignored
```

Layer rules: `presentation` (screens, widgets, Notifiers) → `domain` (entities, repository interfaces, use-case logic such as `TripProgressEvaluator`) ← `data` (Supabase/Drift implementations). Domain imports neither Flutter UI nor Supabase.

---

## 3. Dependencies to add

Add each one **in the phase that first needs it**, with `flutter pub add`, so you get the current stable version. Pin major versions in `pubspec.yaml`.

| Package | Phase | Purpose |
|---|---|---|
| `supabase_flutter` | P2/P3 | Auth, PostgREST, RPC, Realtime, Storage |
| `drift`, `drift_flutter` · dev: `drift_dev`, `build_runner` | P1/P5 | Local SQLite database |
| `uuid` | P5 | UUID v7 client ids |
| `phone_numbers_parser` | P3 | E.164 normalisation and validation (Nepal +977) |
| `image_picker` | P3 | Profile photo |
| `geolocator` | P6 | GPS fixes, permission status, Android foreground-notification location stream |
| `permission_handler` | P6 | Notification permission (Android 13+) and the permission rationale flow |
| `battery_plus` | P6 | Battery level |
| `flutter_foreground_task` *(only if needed)* | P6 | Fallback if geolocator's foreground service gets killed on OEM devices |
| `connectivity_plus` | P7 | Connectivity change triggers |
| `workmanager` | P7 | Periodic catch-up sync after the process is killed |
| `flutter_map`, `latlong2` | P8 | OpenStreetMap rendering |
| `firebase_core`, `firebase_messaging` | P10 | Push notifications |
| `flutter_local_notifications` | P10 | Foreground display and the high-priority SOS channel |
| `url_launcher` | P8/P10 | Call guardian (`tel:`), SMS composer (`sms:`) |
| dev: `mocktail` | P1 | Test doubles |

Tooling: Supabase CLI (local stack, migrations, `supabase test db`), Docker (for the local stack), and a Firebase project (FCM only).

**Not adding:** `firebase_auth` or `cloud_firestore` (Supabase replaces them), and `telephony`/`SEND_SMS` plugins (Play policy, see API_DESIGN §7).

---

## 4. Phases

Each phase lists its **files**, **database changes**, **tests** and **exit criteria**. A phase is done only when `flutter analyze` is clean, all tests pass, and the exit criteria have been checked on a real Android device where noted.

### P0 — Baseline and setup (½ day) — ✅ done 2026-12-22
- Copy `../yatra-bharosa` into `yatra-bharosa-v2/`, without `build/` or `.dart_tool/`, and keep `CLAUDE.md` and these docs. *(Needs your confirmation; see Audit §9.1.)*
- `git init`, then make the **first commit of the untouched v1 code** so every later change is reviewable.
- Bundle Inter font files in `assets/fonts/`, register them in `pubspec.yaml`, and set `GoogleFonts.config.allowRuntimeFetching = false`.
- Add `env/*.json` to `.gitignore`, create `core/config/env.dart`, and add the VS Code launch config with `--dart-define-from-file`.
- Rewrite the README and pubspec description.
- **Exit:** the app runs as it does in v1 with **airplane mode on** (fonts render). Analyzer is clean and 8/8 tests pass.

### P1 — Architecture refactor, no behaviour change (2–3 days) — ✅ done 2026-12-22 (see ARCHITECTURE.md; ADR-04 and ADR-05 record the deviations)
- Move code into the feature folders (§2). Split `app_providers.dart` per feature.
- Create domain entities that use `DateTime` (no `Color`, no time-label strings). Presentation mappers produce labels and avatar colours, for example colour derived from a hash of the id.
- Make repository interfaces async (`Future`/`Stream`, API_DESIGN §10).
- Move `MockTripRepository` and the mock gateways to `test/fakes/`. In `lib/`, providers throw `UnimplementedError` until each phase wires the real implementation. The app keeps running on fakes **only through `ProviderScope.overrides` in a `main_dev.dart`** during the transition.
- Add `AsyncValueView` (loading/error/empty) to `core/widgets`.
- Replace `main.dart`'s "any error → full-screen crash" with logging plus per-screen error states, and keep a true startup-failure screen.
- **Tests:** v1 widget tests pass unchanged against the fakes.
- **Exit:** same visible behaviour, new structure, no mock classes in `lib/` except behind `main_dev.dart`.

### P2 — Supabase foundation (2 days)
- `supabase init`, run the local stack, and create the project (decision: new `yatra-bharosa` project vs restoring the paused one).
- Migrations: enums, all tables from DATABASE_DESIGN §3 (except `share_links`), helper functions, RLS policies, column revokes, `updated_at` triggers, phone-sync trigger, Realtime publication, avatars bucket and its policies.
- Seed `places` / `routes` / `route_checkpoints` from **verified** coordinates.
- pgTAP RLS tests for every table (DATABASE_DESIGN §6).
- **Exit:** `supabase db reset && supabase test db` passes and `supabase db lint` is clean. The Supabase advisor reports no security warnings.

### P3 — Authentication and profiles (2–3 days) — 🟡 code done 2026-12-22, backend not applied yet
**Status.** Built per the later brief (email + password first, phone OTP "where configured"), which changes the plan below: see ARCHITECTURE ADR-14 to ADR-17. Done: registration, email verification and password reset by emailed code, email sign-in, optional phone OTP (`PHONE_AUTH_ENABLED`), Keystore session persistence, route protection, profile create/edit/cache, sign out, the `profiles` migration with RLS and its tests. **Still open:** apply the migration and configure Auth on a live Supabase project (supabase/README.md), then the device exit test below; real photo upload; account deletion.

(Original plan, kept for the open items:)
- Configure the SMS provider in Supabase Auth, and test delivery to NTC and Ncell numbers before building UI against it.
- `LoginScreen`: one phone field, then a real OTP request and verify, with a resend timer and error states. Remove the Gmail field and the any-6-digits dialog.
- Merge "Create profile" and "I already have a profile" into the same OTP flow. After verification, the router sends users with no profile to `CreateProfileScreen`. **Remove the "Sita Sharma" prefills**; the phone is shown read-only from the session.
- Real photo upload. Profile cached in Drift.
- Router redirect driven by `authStateChanges` + profile state. App mode persisted in `kv`.
- Sign out and account deletion.
- **Tests:** unit tests for phone normalisation, widget tests for login/profile with fake `AuthRepository`, and an integration test against the local Supabase.
- **Exit:** on a device, sign in with a real phone number, kill the app, reopen, and you are still signed in with your own profile.

### P4 — Guardian invites and linking (2 days)
> **Status (2026-12-22): implemented with one-time invite codes** instead of phone invites (DATABASE_DESIGN §8, ADR-21). The demo guardians and the default selection are removed. **Still open:** the two-device test on a live Supabase project, and an offline cache of the family list.
- The Start Travel "Add by phone number" dialog now **sends an invite** (`guardian_links` insert).
- Guardian list shows pending and accepted. Only accepted guardians are selectable for a trip. Remove the default `{'sunita','rajan'}` selection.
- Abhibhavak "Following" tab: pending invites section with Accept/Decline. Revoke from either side.
- Offline: the guardian list is read from the Drift cache. Sending an invite requires connectivity, with a clear message when offline.
- **Exit:** two real accounts on two devices. A invites B, B accepts, and both see the link. An unlinked third account sees nothing (verified by RLS tests too).

### P5 — Trip lifecycle, offline-first (3 days)
> **Status (2026-12-22): local part done.** Start/pause/resume/end, history and detail are on Drift and survive restarts. Still open: `outbox` (P7), places from the database, "Report delay".

- `TripRepository` writes trips to Drift plus the `outbox` (`start_trip`, `set_delay`, `end_trip`). The UI reads from Drift streams.
- Start Travel picks origin/destination from the cached `places` (the `InteractiveNepalMap` is fed from the database, with no Dart coordinates), loads the route and checkpoints when one exists, and shows "approx." distance otherwise. Remove the fixed 200 km preview.
- Live Trip starts at **0 km at the real start time**. Remove the "mock trip if navigated directly" fallback; without an active trip it redirects to `/yatri`.
- Remove the demo controls ("Advance checkpoint", channel toggles). Keep "Report delay" as a real user action.
- Active trip survives an app restart, read from Drift.
- **Exit:** start a trip in airplane mode, kill the app, reopen, and the trip is still active.

### P6 — Real GPS tracking (4–5 days, highest technical risk)
> **Status (2026-12-22): implemented with `flutter_foreground_task`** (ADR-18). Verified with unit/widget tests and on the emulator with simulated GPS. **Still open:** the physical-device screen-off spike on Xiaomi/Samsung, and battery level.

- Manifest: `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION`, `POST_NOTIFICATIONS`, `WAKE_LOCK`. `ACCESS_BACKGROUND_LOCATION` is **not** added unless the spike below proves it is needed.
- Permission flow: an explanatory screen before the system prompt, handling of denied and permanently denied, links to settings, and a request for a battery-optimisation exemption with an explanation.
- `LocationTracker` uses geolocator's position stream with an **Android foreground notification** ("Yatra Bharosa is sharing your trip"), started from the visible app. Settings: high accuracy, distance filter about 25 m, interval about 15 s. Make these configurable.
- Each fix becomes a Drift `local_location_points` row (UUID v7, UTC `recorded_at`, battery from `battery_plus`, `is_mock` flag). Distance is the sum of haversine segments, filtering fixes with accuracy over 50 m and impossible jumps.
- Serialise sample handling with a queue (fixes audit bug B6).
- **Spike first (day 1):** run a 2-hour screen-off test on at least one Xiaomi/Redmi and one Samsung device, since these are common in Nepal and have aggressive battery killers. If tracking stops, switch to `flutter_foreground_task`.
- **Exit:** a real road trip (or a long walk) records a continuous, ordered track with the screen off and airplane mode on throughout.

### P7 — Sync engine (3 days)
> **Status (2026-12-22): done for shared trips** (ADR-23).
> - Done: ordered batches, confirmed-id marking, dedupe, backoff with jitter, connectivity trigger, timeouts, status UI, restart persistence. Tested in unit, integration (SQLite file), SQL and emulator (airplane mode) runs.
> - **Not done:** uploading trips that are not shared (no server copy by design so far), a WorkManager job for when the app process is gone, and a run against a live Supabase.
- Implement `SyncEngine` exactly as in API_DESIGN §8: mutex, outbox before points before events, batches of 200 oldest-first, mark only server-confirmed ids, exponential backoff, typed failures.
- Triggers: connectivity change plus reachability check, a 30 s timer during trips, app resume, and a WorkManager 15-min periodic job.
- `ConnectivityStatusCard` becomes read-only: real online/offline state, pending count and **server** `last_synced_at`.
- **Tests:** unit tests with a fake gateway covering ordering, dedupe on retry, partial batch failure, `23505` treated as success, and the B1/B3 regressions. Integration test: 500 offline points sync once, in order, with no duplicates, against the local Supabase.
- **Exit:** an offline trip syncs completely after reconnecting. The server row count equals the local count, and `recorded_at` order is preserved.

### P8 — Guardian live view (3 days)
> **Status (2026-12-22): core implemented** (ADR-21/22).
> - Shared trips are uploaded (a subset of P7). Guardians see "Shared with you" and a live OSM view over Realtime, with last location, last synced time, connection status and a revocation screen. The demo Following and Map screens are removed.
> - **Still open:** the two-device test on a live Supabase project, the "Call" button, an offline snapshot cache, and real Abhibhavak history.
- `FollowRepository`: REST plus Realtime (API_DESIGN §5), with a Drift snapshot cache for when the guardian is offline.
- Rebuild `followedYatrisProvider` from real data. **Remove the own-trip injection and the `'sita'` ids.**
- `AbhibhavakMapScreen`: `flutter_map` with OSM tiles, using a proper `userAgentPackageName` and respecting the OSM tile usage policy (no bulk prefetching). The polyline comes from `location_points`, and the marker from `trips.last_*`. Keep `RouteMap` as the schematic fallback when tiles fail to load.
- Show "Last GPS fix" and "Last synced" times. "Call" uses `tel:` via `url_launcher`.
- **Exit:** device A on a trip, device B (guardian) sees movement within about 30 s while online, and sees an accurate "last synced N min ago" while A is offline.

### P9 — Checkpoints, delay and battery events (2 days)
- Feed the reused `TripProgressEvaluator` with real distance along the route and checkpoint geofences (`radius_m`), using `DateTime`.
- Generate `checkpoint_crossed`, `low_battery` (≤ 15%), `went_offline`/`back_online` and `delay_reported` events into Drift, then sync them.
- `TripEventsCard` renders events from `type` + `payload`. This is ready for a Nepali translation later.
- ETA: `expected_arrival_at` from the route's typical duration, updated from recent average speed.
- **Exit:** a test route with seeded checkpoints produces each crossing event once, in order.

### P10 — SOS and push notifications (3–4 days)
- Firebase project, `google-services.json` (not secret, but per-environment), FCM token registration (`device_tokens`).
- Edge Function `notify` with a database webhook and FCM HTTP v1, a high-priority SOS channel, and cleanup of stale tokens.
- `SosRepository`: write to Drift and the outbox first. If online, call the `trigger_sos` RPC. If offline, open the **SMS composer** prefilled with the location and recipients. SOS also works **outside a trip** (add an entry point on the Yatri home screen).
- "Mark safe" calls `resolve_sos` and notifies guardians.
- Guardian side: a full-screen SOS alert when the app is open, and a high-priority notification when it is not.
- **Exit:** SOS from device A reaches device B as a push within seconds when online. When offline, the SMS composer opens with correct content, and the SOS row appears on the server after reconnecting.

### P11 — History, polish and release hardening (3–4 days)
- My trips and Abhibhavak history read from the server, paged, cached in Drift. Remove the mock history.
- Data retention `pg_cron` job (30 days, pending your confirmation). In-app privacy policy and consent screen. Data-safety answers for Play.
- Release signing with an upload keystore (gitignored), the final `applicationId`, `minSdk` pinned, R8 enabled and checked.
- Accessibility pass (tap targets are already 44 px+), and a Nepali localisation scaffold (`flutter_localizations`, ARB files).
- Crash reporting (optional, for example Sentry). Never log coordinates or phone numbers.
- **Exit:** a signed release build passes a full end-to-end script on two devices: sign up, link, trip offline/online, guardian view, SOS, end trip, history.

### P12 — Optional: no-install web tracking link
`share_links` table, `create_share_link`/`revoke_share_link` RPCs, and the `public-track` Edge Function plus a minimal static page. The existing `showFamilyTrackingLinkSheet` UI is reused with a real tokenised URL.

---

## 5. Files that change (v1 → v2)

| v1 file | Fate |
|---|---|
| `core/theme/*`, `core/widgets/*` (except below) | Unchanged |
| `core/widgets/trip_status_widgets.dart` | `ConnectivityStatusCard` made read-only. Event rendering driven by `type` |
| `core/widgets/route_map.dart`, `interactive_nepal_map.dart` | Kept. Fed from real data. Map screens add `flutter_map` beside them |
| `core/router/app_router.dart` | Redirect rewritten (auth + profile). `'sita'` fallback removed |
| `main.dart` | Split into bootstrap + `app.dart`. Error handling replaced |
| `data/models.dart` | Replaced by domain entities per feature, plus presentation mappers |
| `data/trip_repository.dart` | Interface → domain (async). Mock → `test/fakes/` |
| `data/app_providers.dart` | Split per feature |
| `services/background_tracking_service.dart` | Ticker deleted. `TripProgressEvaluator` → `trips/domain` |
| `services/connectivity_sync_service.dart` | Replaced by `sync/` (payload format reused for SOS SMS) |
| `services/local_trip_storage.dart` | Replaced by Drift |
| `services/sos_emergency_service.dart` | Replaced by `sos/` |
| `features/auth/login_screen.dart` | Real OTP. Gmail field removed |
| `features/auth/create_profile_screen.dart` | Prefills removed, real photo, phone read-only |
| `features/yatri/*` | Same layouts. Real data, demo buttons removed |
| `features/abhibhavak/*` | Same layouts. Real data, invites section, real Call |
| `android/app/src/main/AndroidManifest.xml` | Permissions, foreground service declaration, FCM |
| `android/app/build.gradle.kts` | Signing, application id, minSdk, google-services plugin |
| `test/*` | Widget tests kept with fakes. Unit tests rewritten for the real engine |

---

## 6. Risks and mitigations

| Risk | Mitigation |
|---|---|
| OEM battery killers stop tracking | P6 device spike first; battery-optimisation exemption flow; `flutter_foreground_task` fallback; a guardian-side "last synced" staleness warning |
| SMS OTP delivery or cost in Nepal | Test the provider in P3 before building UI; Google sign-in as a fallback option |
| Play review of location / foreground service | Foreground-service-only design (no background location permission), clear in-app disclosure, a demo video for the Play declaration |
| Checkpoint data quality | Seed only verified coordinates; trips without a route still work ("approx." distance) |
| OSM tile policy / offline maps | No bulk prefetch; schematic `RouteMap` fallback; evaluate a commercial tile provider before scaling |
| Clock skew on devices | Server stores `received_at`; RPC rejects far-future timestamps; ordering uses device time within a trip |

---

## 7. Estimated effort

About 6–7 weeks for one developer for P0–P11, including device testing. P6 (tracking) and P7 (sync) carry most of the uncertainty and deserve the most testing time.

## 8. Immediate next step

Confirm the decisions in `PROJECT_AUDIT.md` §9, then start **P0**.
