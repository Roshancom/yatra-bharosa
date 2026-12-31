# Yatra Bharosa — Architecture

This document describes how the app is structured and records **why** each foundational decision was made (ADRs). It covers roadmap phases **P0** (baseline) and **P1** (architecture foundation). The broader plan lives in `DEVELOPMENT_ROADMAP.md`, the schema in `DATABASE_DESIGN.md`, and the backend contracts in `API_DESIGN.md`.

---

## 1. Layers and folders

```
lib/
├── main.dart                 → calls bootstrap()
├── app/                      Composition root and app shell
│   ├── bootstrap.dart        env validation, error handlers, Drift, Supabase, ProviderScope
│   ├── app.dart              YatraBharosaApp (MaterialApp.router + mode theme)
│   ├── app_shell.dart        bottom-navigation shell (mode aware)
│   ├── startup_error_screen.dart
│   └── router/               app_router.dart (go_router), app_routes.dart (path constants)
├── core/                     Cross-cutting, feature-agnostic code
│   ├── config/app_env.dart   AppEnv + appEnvProvider
│   ├── database/             Drift AppDatabase, tables, KeyValueStore, providers
│   ├── di/demo_binding.dart  bindDemoUntilImplemented()
│   ├── domain/               shared kernel: AppMode, GeoPoint
│   ├── error/                AppFailure, ErrorMapper, ErrorReporter, provider observer
│   ├── map/                  MapTileConfig, OsmMapView (flutter_map + OSM)
│   ├── network/              Supabase initialisation + supabaseClientProvider
│   ├── presentation/         AvatarPalette
│   ├── theme/                AppColors, AppTheme (unchanged from v1)
│   └── widgets/              reusable widgets (v1) + state_views.dart
└── features/<feature>/
    ├── domain/               entities/, repositories/ (interfaces), services/ (pure logic)
    ├── data/                 implementations (demo/ for prototype sources)
    ├── presentation/         screens/, widgets/, controllers/ (Riverpod notifiers)
    └── <feature>_di.dart     composition root: binds domain interfaces to data implementations
```

Features: `auth`, `guardians`, `places`, `trips`, `following`, `settings`.

**Dependency rule** (enforced by review; see ADR-03):

```
presentation ──► domain ◄── data
      │                       │
      └──► <feature>_di.dart ─┘        core/* may be used by any layer;
                                       core never imports features (except app/)
```

- `domain/` imports only Dart, other `domain/` code and `core/domain` or `core/error`. It never imports Flutter UI, Riverpod, Supabase, Drift or map packages.
- `data/` implements domain interfaces and may use any infrastructure package.
- `presentation/` reads repositories **only through providers** declared in `<feature>_di.dart`, never by constructing a data class.
- `app/` is the only place that knows every feature (router, bootstrap).

---

## 2. Architecture decision records

### ADR-01 — Evolve the v1 prototype in place; keep v1 frozen

**Decision.** `yatra-bharosa-v2` started as an exact copy of `../yatra-bharosa`, committed unchanged as the baseline (`main`, commit `e7511a6`). The foundation work is on branch `feat/foundation`. v1 is never modified.
**Why.** The audit found the UI and design worth keeping and every backend capability simulated. Evolving the code keeps the design pixel-identical. The baseline commit makes every later change reviewable, since v1 had no commits.

### ADR-02 — Feature-first folders, clean-architecture layers inside each feature

**Decision.** Structure the code as in §1.
**Why.** Features (trips, guardians, SOS, ...) are developed one roadmap phase at a time. Keeping a feature's three layers together means a phase touches mostly one folder, and a feature's data source can be swapped without touching its screens.

### ADR-03 — Riverpod is the dependency-injection container

**Decision.** No service locator (`get_it`) and no codegen (`riverpod_generator`). Each feature has a `<feature>_di.dart` declaring `Provider<Interface>` bindings. Infrastructure (`AppEnv`, `AppDatabase`, `SupabaseClient`, `ErrorReporter`) is provided by `core` providers and overridden in `bootstrap()` and in tests via `ProviderScope.overrides`.
**Why.** Riverpod is already the state-management choice (CLAUDE.md), and using it for DI gives one mechanism for scoping, disposal (`ref.onDispose`) and test overrides. Manual providers avoid a build step for every provider change, since `build_runner` is used only for Drift.
**Consequence.** Tests replace any dependency with `provider.overrideWithValue(fake)`. See `test/helpers/test_app.dart`.

### ADR-04 — Prototype data sources are explicit "demo" bindings behind a flag

**Decision.** The v1 mocks became `Demo*` classes in `features/*/data/demo/`, each documented with the roadmap phase that replaces it. Providers bind them through `bindDemoUntilImplemented(...)`, which returns the demo source only when `USE_DEMO_DATA=true`. Otherwise it throws `FeatureUnavailableFailure`. `AppEnv` **refuses `USE_DEMO_DATA=true` in prod**.

| Binding                                                                         | Demo source                                                        | Replaced in             |
| ------------------------------------------------------------------------------- | ------------------------------------------------------------------ | ----------------------- |
| ~~`profileRepositoryProvider`~~                                                 | ~~`DemoProfileRepository`~~                                        | done in P3 (see ADR-14) |
| `guardianRepositoryProvider`                                                    | `DemoGuardianRepository`                                           | P4                      |
| `placeRepositoryProvider`, `tripRepositoryProvider`, `localTripStorageProvider` | `DemoPlaceRepository`, `DemoTripRepository`, `InMemoryTripStorage` | P5                      |
| `backgroundTrackingServiceProvider`                                             | `SimulatedBackgroundTrackingService`                               | P6                      |
| `remoteTripGatewayProvider`                                                     | `DemoRemoteTripGateway`                                            | P7                      |
| `followingRepositoryProvider`                                                   | `DemoFollowingRepository`                                          | P8                      |
| `smsFallbackGatewayProvider`                                                    | `DemoSmsFallbackGateway`                                           | P10                     |

**Why.** CLAUDE.md rule 1 forbids dummy functionality in production. Deleting the mocks now would break every screen before the real features exist, and the brief says not to build those features yet. This keeps the existing UI working in dev while making it impossible to ship fabricated data. In a prod build the screens fail with "not available yet" instead of showing fake people.
**Deviation from the roadmap.** DEVELOPMENT_ROADMAP P1 suggested moving mocks to `test/fakes` with a `main_dev.dart`. A single entrypoint plus an env flag that is validated at startup is simpler and gives the same guarantee. Demo classes still compile into release binaries until each is deleted in its phase.

### ADR-05 — Prototype repository contracts stay synchronous until their phase

**Decision.** The interfaces extracted from v1 (`TripRepository`, `GuardianRepository`, `PlaceRepository`, `FollowingRepository`, `ProfileRepository`) keep v1's synchronous signatures and string time labels. Each phase replaces its interface with the async contract from API_DESIGN §10, and adds loading and error states via `AsyncValueView`.
**Why.** Making everything async now would force loading and error states into every screen for data that is still fake. That is behaviour change with no user value, and it conflicts with "do not implement all business features yet". New code (settings) already follows the async pattern.
**Known debt** (tracked in PROJECT_AUDIT §5.2): string time labels (B5), the sync ordering and data-loss bugs (B1–B3), and unserialised sample handling (B6). All are fixed when P5–P7 replace these classes, not patched in demo code.

### ADR-06 — Environment configuration via `--dart-define-from-file`

**Decision.** `AppEnv.fromEnvironment()` reads compile-time values (`APP_ENV`, `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `USE_DEMO_DATA`, `OSM_TILE_URL`, `OSM_USER_AGENT_PACKAGE`) from `env/<flavour>.json`. `env/*.json` is gitignored and `env/example.json` is committed. `AppEnv.parse` validates everything at startup:

- URL and key must be set together, and the URL must be https (http only for a local dev stack).
- `sb_secret_…` keys and JWTs with `role: service_role` are **rejected**, so a secret can never ship (CLAUDE.md security rule).
- prod requires Supabase and forbids demo data.
- The tile URL must be an https `{z}/{x}/{y}` template.

**Why.** There are no secrets in Dart source and no `.env` file bundled as an asset (assets are readable from the APK). Misconfiguration fails at startup with a named key, never mid-trip. Flavours (`dev`/`staging`/`prod`) need no Gradle flavour setup yet.
**Run:** `flutter run --dart-define-from-file=env/dev.json`, or use the VS Code launch config in `.vscode/launch.json`.

### ADR-07 — Centralised error handling with typed failures

**Decision.**

- `AppFailure` is a sealed hierarchy: `Network`, `SessionExpired`, `PermissionDenied`, `NotFound`, `Conflict`, `Validation`, `LocalStorage`, `Configuration`, `FeatureUnavailable` and `Unexpected`. Each has a safe `userMessage` and an `isRetryable` flag.
- `ErrorMapper.map` is the **only** place that knows third-party exception types: socket, timeout and TLS errors, `http.ClientException`, Supabase `AuthException`/`PostgrestException`/`StorageException`, SQLite/Drift, and Riverpod's `ProviderException` wrapper. It also handles our RPC convention (`YB_<CODE>: …` → typed failure). Repositories wrap calls in `ErrorMapper.guard`.
- Repositories **throw** failures rather than returning `Result` types, because Riverpod's `AsyncValue` already models success and error. Screens render errors with `AsyncValueView` / `ErrorStateView`.
- `ErrorReporter` is an interface; the default `LoggingErrorReporter` uses `dart:developer`. `bootstrap()` installs `FlutterError.onError`, `PlatformDispatcher.onError` and a release-mode `ErrorWidget.builder`. `ErrorReportingProviderObserver` reports every failing provider.
- v1's behaviour of "replace the whole app with an error screen on any error" is removed. Only startup failures show `StartupErrorApp`.

**Why.** One failed network call during a trip must never blank the screen (audit B8). Typed failures let the sync engine (P7) decide what to retry. Reporting goes through one interface, so crash reporting can be added later without touching call sites. Reporters must never log phone numbers or coordinates.

### ADR-08 — Drift as the local store, schema versioned from day one

**Decision.** There is one `AppDatabase` (`core/database`), opened with `drift_flutter`'s `driftDatabase(name: 'yatra_bharosa')` in `bootstrap()` and injected via `appDatabaseProvider`. Schema v1 contains only `key_value_entries` (settings). The schema is snapshotted with `dart run drift_dev make-migrations` into `drift_schemas/`, and migration tests are generated into `test/drift/` once version 2 exists. `PRAGMA foreign_keys = ON` runs on open. Times are stored as UTC epoch-ms integers.
**Why.** Offline-first (CLAUDE.md) needs a durable local store before any trip data exists. Versioning from the start makes the P5 tables a normal migration. The domain tables (trips, points, outbox) are deliberately **not** created yet, so they are designed with their feature.
**First real slice.** `settings` (domain interface → `DriftSettingsRepository` → `AppModeNotifier`) persists the Yatri/Abhibhavak mode, proving the whole stack end to end.

### ADR-09 — Supabase is initialised but optional until P2/P3

**Decision.** `initializeSupabase(env)` runs in `bootstrap()` only when URL and key are configured. Data code reaches the client only via `supabaseClientProvider`, which throws `ConfigurationFailure` when Supabase isn't configured. The publishable key is used (`anonKey` is deprecated in supabase_flutter 2.18). Debug logging is off in release builds.
**Why.** No Supabase project has been chosen yet (PROJECT_AUDIT §9.4), and the app must still run for UI work. Going through a provider keeps tests free of the `Supabase.instance` singleton.

### ADR-10 — OpenStreetMap preparation

**Decision.**

- `core/map/OsmMapView` wraps `flutter_map` with the tile settings from `MapTileConfig`: the URL template is configurable via `OSM_TILE_URL`, the user-agent package name is the app id, and an always-visible "© OpenStreetMap contributors" attribution is shown.
- It takes the domain `GeoPoint`, so `latlong2` stays inside `core/map`.
- It is **not** wired into screens yet. P8 does that, and the custom-painted `RouteMap` stays as the offline fallback.
- There is no tile prefetching.

**Why.** It respects the OSM tile usage policy (identifying user agent, attribution, no bulk downloads) and lets a commercial or self-hosted tile provider be swapped in through config.

### ADR-11 — Offline-safe typography

**Decision.** The four Inter weights the app uses (400/500/600/700) are bundled in `assets/fonts/` under google_fonts' naming convention. Each file's SHA-256 was verified against the hash pinned in `google_fonts` 9.0.0, and the OFL licence is included. `GoogleFonts.config.allowRuntimeFetching = false` is set in `bootstrap()` and in tests.
**Why.** v1 downloaded fonts at runtime and hid the errors, so the app looked different offline. The design is unchanged.

### ADR-12 — Presentation-only concerns leave the domain

**Decision.** `Guardian` and `FollowedYatri` no longer carry Flutter `Color`. `AvatarPalette.at(index)` assigns teal, navy, then muted by list position, which reproduces v1's colours exactly. `AppMode` and `GeoPoint` form a tiny shared kernel in `core/domain`.
**Why.** It keeps the domain free of Flutter so it can be unit-tested and reused by background isolates (P6).

### ADR-13 — Navigation

**Decision.** Keep go_router with the v1 route tree. Paths live in `AppRoutes` (no string literals in screens). The dead `'sita'` fallback on the map route was removed. Since P3 the redirect guard is driven by the session (ADR-15).

### ADR-14 — Authentication: email + password, codes instead of links, phone OTP behind a flag (P3)

**Decision.** Sign-in is **email and password** through Supabase Auth. Email verification and password reset use the **code here ** Supabase emails (`{{ .Token }}` in the email templates; see supabase/README.md), typed into the app. **Phone OTP** exists (`PhoneLoginScreen`) but is only shown when `PHONE_AUTH_ENABLED=true`, because it needs an SMS provider configured in Supabase. There is **no demo sign-in**: without Supabase config `UnavailableAuthRepository` refuses every request, and prod builds cannot start without Supabase.
**Why codes, not links.** Links need Android App Links or a custom scheme, a redirect-URL allow-list and `detectSessionInUri`, which widens the attack surface. Codes need no platform setup and work when the email is opened on another device. `detectSessionInUri` is switched off.
**Where.** `AuthRepository` (domain) -> `SupabaseAuthRepository` (data, over `GoTrueClient`) -> `SessionNotifier` (presentation). Supabase failures become `AuthFailure(reason)` in `ErrorMapper`. Their messages are deliberately generic: wrong password and unknown email read the same, and a reset request never says whether the address has an account.
**Password reset detail.** After the recovery code is verified Supabase signs the user in. The repository holds back auth events until the new password is saved, so the router cannot open the app on the half-finished flow. If the password is refused it signs out again.

### ADR-15 — Session state, route protection and offline start (P3)

**Decision.** `sessionProvider` (an `AsyncNotifier<SessionState>`) is the single source of truth: `SignedOut`, `NeedsVerification`, `NeedsProfile` or `SignedIn(user, profile)`. `authRedirect()` in `app_router.dart` is the only route guard:

| Session                                | Allowed                                                                                                 |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| loading, or failed with nothing cached | `/splash` only (shows loading, or an error with Retry / Sign out)                                       |
| signed out                             | `AppRoutes.publicRoutes` (welcome, login, phone login, register, verify-email, forgot / reset password) |
| signed in, email not verified          | `/verify-email`                                                                                         |
| verified, no profile                   | `/create-profile`                                                                                       |
| verified with profile                  | everything except the public routes (those send to home)                                                |

**Session persistence.** `supabase_flutter` stores and refreshes the session. We replace its default SharedPreferences store with `SecureSessionStorage` (Android Keystore through `flutter_secure_storage`). An undecryptable entry, for example after a backup restore, is discarded instead of crashing. The restored user is available synchronously from `currentUser`, so an offline start does not sign anyone out.
**Offline profile.** `DefaultProfileRepository` keeps the last profile in the Drift key-value table (`ProfileCache`, one entry, ignored for any other user id). If the profile fetch fails with a `NetworkFailure`, the cached copy is used. With no cache the splash shows a retry, and the session is kept. Sign-out clears the cache.

### ADR-16 — Profiles table and RLS (P3)

**Decision.** `public.profiles` (migration `20261222000000_create_profiles.sql`): one row per auth user, RLS enabled **and forced**, select / insert / update only on the caller's own row, no delete policy (the row goes with its auth user), no `anon` access. Column privileges stop clients writing `id`, `created_at` and `phone_e164`. `phone_e164` is the SMS-verified phone, copied from `auth.users` by triggers, so nobody can claim another person's number for guardian matching later. The number the user types is stored separately as the unverified `contact_phone`, for display.
**Repository.** The client inserts when creating and updates when editing (never `upsert`, which would need update rights on `id`).
**Tests.** `supabase/tests/run_rls_tests.sh` applies the migrations to a throwaway local PostgreSQL cluster (with a minimal mock of Supabase's `auth` schema) and runs 19 positive and negative checks as `anon` and `authenticated`.
**Not applied remotely yet.** The only Supabase project is paused; applying means restoring it, which needs the owner's decision.

### ADR-17 — Test doubles live in `test/fakes`

**Decision.** `FakeAuthRepository` and `FakeProfileRepository` replace the old demo profile. They behave like the real services: codes are required, wrong credentials are refused, the session survives while the same instance is reused (a simulated restart). They are never compiled into the app.

### ADR-18 — GPS recording in a foreground service, separate from the UI (P5/P6)

**Decision.** Trip recording runs in an Android foreground service (`flutter_foreground_task`, type `location`) with its own Dart isolate. The service reads GPS (`geolocator`) and writes each accepted fix straight to SQLite. The UI never records: it reads the same tables and refreshes when the service signals `pointRecorded` (`AppDatabase.notifyUpdates`).

- **Layers:** `domain/tracking` is plain Dart. It holds `TrackPointFilter` (accuracy > 50 m, out-of-order, > 70 m/s jumps, jitter below max(5 m, accuracy/2), 60 s heartbeat), `TripRecorder` and `TripTrackingCoordinator` (start/pause/resume/end/reconcile). `data/device` holds the geolocator and foreground-service adapters and the task handler. `data/local` holds `DriftRecordedTripRepository`.
- **Permissions:** only "while in use" location is requested. The service is started from the visible app, so it keeps receiving location in the background without `ACCESS_BACKGROUND_LOCATION`. "Approximate only" (Android 12+) is treated as a blocking problem with its own message.
- **GPS source:** geolocator always uses Android's LocationManager (`forceLocationManager`), never Google's fused provider. On the emulator the fused provider's settings check failed with a false "location disabled" in the service, which has no Activity. In the app it opened Google's "location accuracy" dialog, and dismissing the dialog resumed the app, which asked again, in an endless loop.
- **Interruptions:**
  - _App swiped away:_ the service keeps running (`stopWithTask: false`).
  - _App killed:_ on the next open, `reconcile()` restarts recording in a new segment.
  - _Permission revoked:_ Android kills the process, and on the next open the trip is paused with reason `permissionRevoked` and a banner.
  - _Location switched off:_ a banner appears and recording continues when it comes back.
  - _Phone restart:_ Android 14+ forbids starting a location service at boot, so `BootReceiver.kt` posts a "tap to continue recording" notification. It reads a flag the service keeps in shared preferences.
- **Segments:** every resume or interruption starts a new segment. Distance is never counted across a gap, and the map draws one line per segment.

### ADR-19 — Recorded trips are local-first and per account

**Decision.** Schema v2 adds `local_trips` and `local_location_points` (DATABASE_DESIGN §7). Every state change is one transaction that starts with a conditional `UPDATE`. That takes SQLite's write lock before any read, so two isolates cannot race (WAL, busy timeout 5 s). `appendPoint` stores a point only if the trip is recording the point's segment and the point is newer than the last one. Ids are UUID v7, so re-sending a point is a no-op. `local_trips.owner_id` scopes every screen read to the signed-in user (`forOwner`). Only the tracker and start-up reconciliation use the device-wide view, because one phone has one GPS recorder. Signing out ends the active trip. `sync_status` columns are ready for P7.

### ADR-20 — What the trip screens no longer pretend

**Decision.** The simulated tracker, `ActiveTripNotifier`, demo trip history, "Advance checkpoint", the connectivity switcher, the mock trip shown when no trip exists, the fake share link and the SOS button were removed from the Yatri live screen. They come back as real features in P7 to P10. The Start screen no longer pre-fills Kathmandu → Pokhara or requires selecting demo Abhibhavak. The traveller's own trip is no longer injected into the Abhibhavak "Following" list.

### ADR-21 — Family sharing: consent per trip, enforced in PostgreSQL (P4/P8 core)

**Decision.** Being family (`family_links`, created by accepting a one-time invite code) grants **no** location access. A guardian reads a trip and its points only while that trip is shared with them (`trip_shares`), and their link is active (`can_view_trip`, used by RLS and therefore by Realtime). Every write is a validated `security definer` RPC, and clients have no write grants. Feature code is in `lib/features/family/`:

- `domain`: entities, `FamilyRepository`, `TripSharingRemote`, `SharedTripRepository`, and `TripShareSync`.
- `data/supabase`: the RPC and Realtime adapters.
- `presentation`: the Family screen, Shared-with-you, the live view and the trip sharing card.

The providers have no demo fallback: without Supabase they fail with `ConfigurationFailure`.

### ADR-22 — Sharing is offline-first; the viewer never keeps revoked data

**Decision.** The phone records whatever the network does.

- **Starting** to share needs the server, because access is granted only after validation. A failure leaves the trip recording and is shown to the user.
- **Stop** and **end** are written locally first (`stop_pending`; a shared trip that ended) and sent when online. Sign-out tries to send them first and warns if it can't.
- **Uploads** run in the app's main isolate (`shareSyncLifecycleProvider`). If Android removes the app process while the tracker keeps recording, points wait in SQLite until the app is opened. A background upload worker is left for P7.
- **On the guardian side**, `SharedTripViewNotifier` drops every position from memory as soon as access ends (share revoked or link removed), then shows why from the share row.
- **Connection status** combines the Realtime channel state with the freshness of `last_synced_at`: current up to 2 min, delayed up to 10 min, stale after that.

### ADR-23 — Offline-to-online sync: backoff, connectivity hint, honest freshness

**Decision.**

- **When to sync:** `SyncScheduler` (plain Dart) decides when `TripShareSync` runs:
  - new points, debounced 3 s;
  - app start (for points left from before a restart) and app resume;
  - a network appearing (immediate, backoff reset);
  - failures, retried with exponential backoff and ±20 % jitter (5 s doubling to 2 min; 2 min while Android reports no network);
  - a 2 min safety poll.
    One pass runs at a time.
- **Connectivity is a hint:** `connectivity_plus` often reports "mobile" with no internet on weak signal, so only a successful call proves the server is reachable.
- **Timeouts and partial progress:** every remote call has a 20 s timeout. A timed-out upload that did reach the server is harmless to resend, because the server ignores ids it already has and returns them as confirmed. Confirmed points stay confirmed when a later batch fails, and the next pass continues from the oldest pending point.
- **Persistence and status:** everything unsent lives in SQLite (`sync_status`, `last_uploaded_at_ms`), so it survives restarts. `SyncStatus` (idle / syncing / offline / retrying, last success, next retry) drives the traveller's sharing card.
- **Family side:** freshness is judged by `last_point_at` (when the phone _recorded_ the position), not `last_synced_at`. While a backlog arrives, the view shows "Catching up" and "Last known position from HH:MM", never "Live". The server keeps `last_*` at the newest `recorded_at`, so late points cannot move the marker backwards.

### ADR-24 — Trip planning on a real map: Photon search, OSRM routes

**Decision.**

- From and Destination open a full-screen `PlacePickerScreen` (search, tap, drag under a centre pin, or GPS). `InteractiveNepalMap`, with its fixed city list, is gone.
- `PlaceSearchRepository` (Photon) and `RouteRepository` (OSRM) live in `features/places` and are real in every flavour. `PHOTON_URL` and `OSRM_URL` select the servers.
- `RoutePreview` appears only when both places have a position, and frames the whole route.
- Places are held in memory until the trip starts; the trip then stores both names, both positions, and the planned distance and time (local schema v4).
- From needs a map position before the trip can start (the profile's city is only a name). Offline, it can still be tapped on the map or taken from GPS; the destination may be entered by name (no route).

**Why.** `flutter_map` is Flutter's counterpart to Leaflet and was already the project's map. The default servers are public community services with no uptime guarantee, and they receive the searched text and chosen coordinates; use own or paid servers before a wide release.

### ADR-25 — Trip recording in the browser

**Decision.** `trips_di.dart` picks the GPS and recorder by platform. Android keeps `GeolocatorLocationService` and the foreground service. The web build uses `BrowserLocationService` and `BrowserTrackingService`, which records in the open page with the same `TripRecorder` rules.

**Why.** `geolocator` and `flutter_foreground_task` throw on the web for the calls Android needs, so Start travel always failed in a browser. Browsers cannot record in the background: recording stops when the tab closes and continues in a new segment when it is opened again, and the live screen says so. Android remains the target.

**Errors.** Platform errors while starting become `TrackingFailure`. Web debug builds also print errors to the browser console with server code and response text, without URLs or SQL parameters.

---

### ADR-26 — "Shared with you" lists past trips and updates itself

**Decision.**

- A trip that ends stays readable for the guardians it was shared with (migration `20261230000000`). Their access ends only when the traveller stops sharing or the family link is removed. Everyone else never had any.
- Because ending no longer revokes, `TripShareSync` always sends a pending "stop" before "end".
- `SharedWithMeNotifier` reloads on Realtime changes of the guardian's own `trip_shares` and of the active trips, every 30 s while the list is open, and on app resume. A failed load is shown as an error and never as an empty list.
- Live location (position, freshness, Realtime) is shown only while the trip is active. A past trip shows its places, times and route.
- The server trip stores the positions of From and Destination, so guardians see the planned road route too.

**Why.** The list was loaded once and ending a trip hid it, so a guardian who looked before the start or after the end saw "No trips shared with you".

## 3. How to add a feature (pattern to follow)

1. **Domain:** add entities and an `abstract interface class XRepository` with `Future`/`Stream` methods (API_DESIGN §10).
2. **Data:** implement it with Supabase and/or Drift, wrapping every call in `ErrorMapper.guard`. Add Drift tables through a schema-version bump and `make-migrations`. Add Supabase changes only as migrations with RLS tests.
3. **DI:** bind it in `<feature>_di.dart`. If a demo binding existed, delete the `bindDemoUntilImplemented` call and the `Demo*` class.
4. **Presentation:** use an `AsyncNotifier` or `StreamProvider` and render it with `AsyncValueView`.
5. **Tests:** unit-test the repository (in-memory Drift with `AppDatabase(NativeDatabase.memory())`, faked Supabase), and widget-test the screen with provider overrides.

---

## 4. Testing

| Suite            | Location                                                                                     | What it covers                                                                                                                                                                   |
| ---------------- | -------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| App flows        | `test/widget/app_flow_test.dart`                                                             | Welcome → register → profile → start trip → live → end → My trips → Abhibhavak "Shared with you"; mini-map selection                                                             |
| Trip recording   | `test/unit/features/trips/`                                                                  | Haversine and point filter, Drift repository (transitions, ordering, per-account scoping, cross-isolate refresh), recorder, coordinator and reconcile                            |
| Trip UI          | `test/widget/trip_tracking_test.dart`                                                        | Current location, permission denied / blocked, live updates from the tracker, pause/resume, location off, resume after restart, revoked permission, history and detail, sign-out |
| Drift migrations | `test/drift/`                                                                                | v1 → v2 → v3 upgrades keep data (generated by `make-migrations`)                                                                                                                 |
| Trip services    | `test/unit/trip_services_test.dart`                                                          | v1 sync/checkpoint/SOS logic (demo implementations)                                                                                                                              |
| Config           | `test/unit/core/app_env_test.dart`                                                           | Env parsing, prod rules, secret-key rejection                                                                                                                                    |
| Errors           | `test/unit/core/error_mapper_test.dart`                                                      | Exception → `AppFailure` mapping, `guard`                                                                                                                                        |
| Local DB         | `test/unit/core/key_value_store_test.dart`                                                   | Current Drift schema, FK pragma, KV store, settings repository                                                                                                                   |
| DI               | `test/unit/features/dependency_injection_test.dart`                                          | Demo vs unavailable bindings, no sign-in without Supabase, mode persistence                                                                                                      |
| Auth domain      | `test/unit/features/auth/phone_and_validators_test.dart`                                     | E.164 normalisation, form validators                                                                                                                                             |
| Auth data        | `test/unit/features/auth/supabase_auth_repository_test.dart`, `profile_repository_test.dart` | Supabase calls (mocked `GoTrueClient`), error mapping, event filtering, password-reset flow, profile cache / offline fallback                                                    |
| Session          | `test/unit/features/auth/session_controller_test.dart`                                       | Restore after restart, offline start, sign-in/out, profile save                                                                                                                  |
| Auth UI          | `test/widget/auth_flow_test.dart`                                                            | Route protection, sign-in / sign-up / verify / reset, restart persistence, sign-out, profile edit, phone OTP                                                                     |
| RLS              | `supabase/tests/run_rls_tests.sh`                                                            | `profiles` and family-sharing policies, RPC validation and privileges on a local PostgreSQL (A traveller / B family / C stranger)                                                |
| Family sharing   | `test/unit/features/family/`                                                                 | `TripShareSync` (share, offline queue, stop/end later, rejected points, dedupe) and the guardian live view (merge, revocation wipes data, ended/unlinked, reconnect, freshness)  |
| Sync scheduler   | `test/unit/features/family/sync_scheduler_test.dart`                                         | Backoff and jitter cap, connectivity restored → immediate pass, debounce, "Retry now", backlog continuation, no overlap, safety poll (`fake_async`)                              |
| Offline → online | `test/integration/offline_to_online_sync_test.dart`                                          | Real SQLite file: 30 min offline, app restart, flaky reconnection (failed call + lost response); order, no duplicates, status, "catching up" never live; stop sharing offline    |
| Device sync      | `integration_test/offline_sync_device_test.dart` via `tool/run_offline_sync_device_test.sh`  | Real `connectivity_plus` with airplane mode toggled by adb, restart, upload driven by the network-back event                                                                     |
| Family UI        | `test/widget/family_sharing_test.dart`                                                       | Invite code, accept / wrong code, remove link, share at start or from Live trip, sharing failure, stop sharing, guardian live view until revoked, stale traveller                |
| Device           | `integration_test/secure_session_storage_test.dart`                                          | Keystore session storage on an Android device (`flutter test integration_test -d <device>`)                                                                                      |
| Device GPS       | `integration_test/trip_tracking_device_test.dart` via `tool/run_trip_device_test.sh`         | Real geolocator + foreground service + SQLite file: recording, background, pause/resume/end (simulated GPS on the emulator)                                                      |
| UI states        | `test/widget/core/state_views_test.dart`                                                     | Loading, error (safe message + retry), empty                                                                                                                                     |
| Trip planning    | `test/widget/trip_planning_test.dart`, `test/unit/features/places/` | Place picker, route preview, offline and error cases; Photon / OSRM parsing |
| Map              | `test/widget/core/osm_map_view_test.dart`                                                    | Tile config from env, map + attribution render                                                                                                                                   |

`test/helpers/test_app.dart` builds the app exactly as `bootstrap()` does, with test doubles.

---

## 5. Commands

```bash
cp env/example.json env/dev.json             # first time only
flutter pub get
dart run build_runner build                   # after changing Drift tables
dart run drift_dev make-migrations            # after bumping schemaVersion
flutter analyze
flutter test
flutter run --dart-define-from-file=env/dev.json
flutter build apk --debug --dart-define-from-file=env/dev.json
```
