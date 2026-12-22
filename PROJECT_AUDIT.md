# Yatra Bharosa — Project Audit

Audit date: 2026-12-22
Audited code: `../yatra-bharosa` (the v1 Flutter app). The `yatra-bharosa-v2` folder holds only `CLAUDE.md` and these planning documents. No code was changed during this audit.

---

## 1. Executive summary

The existing app is a **well-designed, high-fidelity clickable prototype**, not a working product. The UI, theme, navigation and Riverpod wiring are clean and worth keeping. **Every production capability is simulated:** authentication, GPS, distance, battery, connectivity, cloud sync, SMS, SOS, guardians and history.

| Area | State | Verdict |
|---|---|---|
| Visual design, theme, shared widgets | Complete, consistent | **Keep as-is** |
| Screens and navigation (go_router + ShellRoute) | Complete for the demo flow | **Keep, adjust redirects** |
| State management (Riverpod 3 Notifiers) | Works, but one large file | **Keep pattern, split by feature** |
| Domain and data models | UI-shaped (string time labels, `Color` in models) | **Rewrite as domain entities** |
| Backend (Supabase) | None. No package, no config, no calls | **Build from scratch** |
| Local storage (Drift) | None. In-memory maps, lost on app kill | **Build from scratch** |
| GPS and background tracking | Timer that adds 8 km every 20 s | **Replace** |
| Sync engine | Mock gateway that always succeeds, plus ordering and data-loss bugs | **Replace (keep the interface idea)** |
| SOS | UI and flow exist; delivery is mocked | **Keep UI, rebuild delivery** |
| Notifications (FCM) | None | **Build** |
| Maps (OSM/flutter_map) | Custom-painted placeholder | **Add flutter_map; keep painter as offline fallback** |
| Tests | 8 passing (4 unit, 4 widget), all against mocks | **Keep widget tests as UI regression; rewrite unit tests** |

**Baseline checks (run 2026-12-22, Flutter 3.50.1 / Dart 3.14.0):**
- `flutter analyze` — no issues found.
- `flutter test` — 8 of 8 passed.
- `flutter pub outdated` — minor updates only (go_router 18.2.1, material_ui 1.14.0, cupertino_icons 2.0.0).
- Git — the v1 repository has **no commits**. Every file is untracked.

---

## 2. Project structure

```
yatra-bharosa/
├── pubspec.yaml               name: yatra_bharosa, version 1.0.0+1, sdk ^3.14.0
├── analysis_options.yaml      flutter_lints, platform folders excluded
├── assets/                    logo.png, app_icon.png
├── android/                   Kotlin DSL Gradle, AGP 9.3.1, Kotlin 2.4.20, Java 17
├── ios/ linux/ macos/ web/ windows/   default scaffolding (Android is the only target)
├── lib/
│   ├── main.dart              error zone + ProviderScope + MaterialApp.router
│   ├── core/
│   │   ├── router/app_router.dart
│   │   ├── theme/app_colors.dart, app_theme.dart
│   │   └── widgets/           12 reusable widgets (see §8)
│   ├── data/
│   │   ├── models.dart        all entities and enums (401 lines)
│   │   ├── trip_repository.dart   TripRepository interface + MockTripRepository
│   │   └── app_providers.dart all providers and notifiers (487 lines)
│   ├── features/
│   │   ├── auth/              welcome, login, create_profile, profile_tab
│   │   ├── yatri/             start_travel, live_trip, trips
│   │   └── abhibhavak/        following, map, history
│   └── services/
│       ├── background_tracking_service.dart   fake ticker + TripProgressEvaluator
│       ├── connectivity_sync_service.dart     sync coordinator + mock gateways
│       ├── local_trip_storage.dart            in-memory storage
│       └── sos_emergency_service.dart
└── test/
    ├── background_sync_test.dart   4 unit tests
    └── widget_test.dart            4 widget tests at 390x844
```

About 6,970 lines of Dart in total. The largest files are `yatri_start_travel_screen.dart` (664), `trip_status_widgets.dart` (518), `app_providers.dart` (487) and `trip_repository.dart` (433).

---

## 3. Frontend implementation

### 3.1 Technology
- **UI library:** `package:material_ui` (the official decoupled Material library, 1.12.0) instead of `package:flutter/material.dart`. This is valid on Flutter ≥ 3.47. Keep it consistent in new code.
- **Fonts:** `google_fonts` (Inter), **fetched at runtime from fonts.gstatic.com**. `main.dart` suppresses the resulting network errors. This is an offline-first problem (see §6).
- **Design tokens:** `AppColors` (navy `#14305C`, teal `#1E7A68`, red `#B02A2A`, warning, neutral scale) and `AppTheme` (spacing, radii, 52 px buttons, 44 px minimum tap target, typography). Two persona themes: Yatri (white, teal accent) and Abhibhavak (light grey-blue, navy accent).

### 3.2 Screens

| Route | Screen | What it does today |
|---|---|---|
| `/welcome` | `WelcomeScreen` | Logo, "Create profile" and "I already have a profile" buttons |
| `/create-profile` | `CreateProfileScreen` | Name, phone, city, emergency contact. **Prefilled with "Sita Sharma"**. Photo is a toggle, not a picker |
| `/login` | `LoginScreen` | Phone + @gmail.com fields, then an OTP dialog that **accepts any 6 digits** and loads a hardcoded profile |
| `/yatri` | `YatriStartTravelScreen` | From/To pickers (bottom sheet + interactive Nepal mini map), checkpoint preview, guardian selection, add guardian by phone, Start travel |
| `/yatri/live` | `YatriLiveTripScreen` | Route map, speed gauge, distance stats, connectivity card, **demo buttons** ("Advance checkpoint", channel toggles), delay report, share link, checkpoint timeline, guardians, events, SOS, End travel |
| `/yatri/trips` | `YatriTripsScreen` | Past trips list (mock + this-session trips) |
| `/yatri/profile`, `/abhibhavak/profile` | `ProfileTabScreen` | Profile card, edit, sign out |
| `/abhibhavak` | `AbhibhavakFollowingScreen` | Followed Yatris (live / scheduled / no trip) |
| `/abhibhavak/map/:id` | `AbhibhavakMapScreen` | Route map, progress, checkpoints, events, Call (snackbar only), share link |
| `/abhibhavak/history` | `AbhibhavakHistoryScreen` | Mock arrivals history |

### 3.3 Navigation
- `go_router` 18 with a `ShellRoute` that wraps tabs in `AppShell` (mode-aware bottom navigation).
- The redirect guard checks only that `userProfileProvider` is non-null. That provider is in-memory, so **every cold start returns the user to `/welcome`**.
- `ModeSwitch` (Yatri / Abhibhavak) sits at the top of each tab and changes `appModeProvider` plus the route. The mode is not persisted.
- `/abhibhavak/map/:id` falls back to id `'sita'` and then to `yatris.first` when the id is unknown.

### 3.4 State management (Riverpod 3)
Every provider lives in `lib/data/app_providers.dart`:
- Plain `Provider`s for services (repository, storage, gateways, tracking, SOS).
- `Notifier`s: `AppModeNotifier`, `UserProfileNotifier`, `GuardiansNotifier`, `SelectedGuardianIdsNotifier` (**default `{'sunita','rajan'}`**), `SelectedOriginNotifier`, `SelectedDestinationNotifier` (**default `'Pokhara'`**), `ActiveTripNotifier`.
- Derived providers: `followedYatrisProvider`, `yatriHistoryProvider`, `abhibhavakHistoryProvider`.
- No `AsyncNotifier` and no `AsyncValue`, so **there are no loading or error states anywhere**. Everything is synchronous.

---

## 4. Backend and database integrations

| Expected (CLAUDE.md) | Found |
|---|---|
| Supabase / supabase_flutter | **Not present.** No dependency, URL, key or client |
| PostgreSQL schema, migrations, RLS | **Not present.** No `supabase/` folder |
| Supabase Auth | **Not present.** OTP is a local dialog |
| Supabase Realtime | **Not present** |
| Drift / SQLite | **Not present.** `InMemoryTripStorage` |
| Firebase Cloud Messaging | **Not present.** No `google-services.json`, no plugin |
| OpenStreetMap / flutter_map | **Not present.** `CustomPainter` placeholders |

Code comments still mention **Firebase/Firestore** as the planned backend (`TODO(firebase)` in `trip_repository.dart`). The target stack is now Supabase, so those TODOs are outdated.

**Supabase account check:** one project exists, "bnabeen's Project" (ref `czmkgyjzhihijndwfrjk`, region ap-northeast-1, Postgres 17, created 2026-11-29). Its status is **INACTIVE (paused)**, so its tables could not be listed. The app does not reference it. Decide whether to restore and reuse it or create a dedicated `yatra-bharosa` project. A dedicated project in a nearer region (for example ap-south-1, Mumbai) is recommended.

---

## 5. Incomplete, broken or dummy features

### 5.1 Dummy / simulated (violates CLAUDE.md rule 1 or 2)

| # | Where | Problem |
|---|---|---|
| D1 | `trip_repository.dart` `MockTripRepository` | All data is hardcoded: profile "Sita Sharma", guardians Sunita/Rajan/Anita with phone numbers, followed Yatris Sita/Mohan/Kiran, history |
| D2 | `trip_repository.dart` `getDestinations()` | 10 Nepal cities **with GPS coordinates and checkpoint names hardcoded in Dart** (rule 2) |
| D3 | `buildActiveTrip()` | A new trip **starts 44% complete** (`travelled = 88` for 200 km). The start time is fixed at "10:30 AM", checkpoint times are synthetic (10:30 + 2 h steps), speed is fixed at 48, battery at 82 |
| D4 | `_estimateDistanceKm()` | Distance is a table lookup or haversine × 1.42, with a silent fallback of 200 km |
| D5 | `LocalBackgroundTrackingService` | No GPS. Adds 8 km every 20 s, speed is `42 + (km*7)%24`, battery drops 4% per tick |
| D6 | `MockRemoteTripGateway` | Always returns `true`; nothing is uploaded |
| D7 | `MockSmsFallbackGateway` | Appends to an in-memory list; no SMS is sent |
| D8 | `LoginScreen` | Any 6-digit OTP succeeds, then `loadExistingProfile()` loads the mock profile |
| D9 | `CreateProfileScreen` | Prefills "Sita Sharma / +977 98XXXXXXXX / Kathmandu". The photo picker is a boolean toggle |
| D10 | `YatriLiveTripScreen` | Navigating to it with no active trip renders a **mock Kathmandu–Pokhara trip** |
| D11 | Live trip demo controls | "Advance checkpoint" and connectivity channel toggles in `ConnectivityStatusCard` are manual simulators |
| D12 | `followedYatrisProvider` | Injects **the current user's own trip** into the Abhibhavak list under id `'sita'` |
| D13 | `AbhibhavakMapScreen` | Share sheet uses a hardcoded checkpoint `'Mugling'` and ETA `'5:30 PM'`. The "Call" button shows only a snackbar |
| D14 | Tracking link | `https://yatrabharosa.app/track/<id>`. No such page exists, and the id format `YB-KAT-POK-101` is **guessable** |
| D15 | Start travel preview | Checkpoints are always computed with `totalDistanceKm: 200` |

### 5.2 Real bugs in the existing logic

| # | Where | Bug | Impact |
|---|---|---|---|
| B1 | `ConnectivitySyncService.dispatchTelemetry` (online branch) | Pushes only the current packet, then calls `markAllSynced(trip.id)` | Hidden today, because the manual toggle flushes first. With real connectivity detection, **any still-buffered packets would be marked synced without being uploaded: silent data loss** |
| B2 | Same, plus `flushPendingQueue` | Gateway return values (`Future<bool>`) are ignored; failures count as success | Data loss on any network error |
| B3 | `InMemoryTripStorage.enqueuePacket` | `insert(0, …)` stores newest first, and the flush iterates in that order | **Uploads arrive in reverse chronological order** (violates CLAUDE.md) |
| B4 | Packet / event ids | `'pkt-${millisecondsSinceEpoch}'` | Collisions are possible; no server-side dedupe key |
| B5 | Models | Times stored as display strings (`'10:30 AM'`) and not `DateTime` | No date, timezone or ordering; history cannot be sorted |
| B6 | `ActiveTripNotifier._handleSample` | Async with no serialisation; overlapping samples can overwrite each other's state | Lost updates under real GPS rates |
| B7 | `SosEmergencyService` | If offline, the SOS event is not queued for later upload. "Mark safe" notifies no one | Guardians never learn the SOS was resolved |
| B8 | `main.dart` | Any uncaught async error replaces the **whole app** with `StartupErrorScreen` | Once real network calls exist, one failed request could blank the app mid-trip |
| B9 | `yatriHistoryProvider` | Reads non-reactive storage and depends on a manual `invalidate` | Fragile; easy to show stale data |

### 5.3 Missing entirely
Persistent session, persistent profile, guardian consent or invitations, real permissions flow, foreground service, battery reading, connectivity detection, maps, notifications, last-synced time from server, trip history from server, account deletion, and a privacy policy.

---

## 6. Dependencies and configuration

**Current direct dependencies:** `material_ui ^1.1.0` (resolved 1.12.0), `cupertino_icons`, `google_fonts ^9.0.0`, `go_router ^18.1.5`, `flutter_riverpod ^3.5.0`. Dev dependencies: `flutter_lints ^6`, `flutter_launcher_icons`.

**Configuration findings**

| Item | Finding | Action |
|---|---|---|
| `AndroidManifest.xml` | Only the `INTERNET` permission. No location, foreground service, notifications or boot permissions | Add per feature (Roadmap Phase 6/10) |
| `build.gradle.kts` | Release build **signed with debug keys**. `applicationId` is `com.yatrabharosa.yatra_bharosa` (the Flutter default pattern) | Create an upload keystore (kept out of git); confirm the final application id **before the first Play upload** because it cannot change later |
| `minSdk` | `flutter.minSdkVersion` (default) | Pin explicitly (recommend 24+) once plugins are chosen |
| `google_fonts` runtime fetch | Fails offline; errors are hidden | Bundle Inter `.ttf` files in `assets/fonts` and set `GoogleFonts.config.allowRuntimeFetching = false` |
| `pubspec.yaml` description, README | Flutter template text | Rewrite |
| Environment config | None | Use `--dart-define-from-file=env/dev.json` (gitignored) for `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` |
| Desktop/web/iOS folders | Unused | Safe to leave. Removing them is optional and should be decided separately |
| Git | No commits in v1 | Commit the baseline before any change |

---

## 7. Security and architecture problems

### 7.1 Security
1. **No authentication.** Any 6 digits "log in". There is no session, so nothing can be authorised server-side.
2. **Guardians are added without consent.** Typing any phone number makes that person a "guardian" who would receive location and SOS data. The production design must use invitations that the guardian accepts after verifying their phone.
3. **Guessable public tracking link** (`YB-<ORI>-<DES>-101`). Any web link must use an unguessable, expiring, revocable token.
4. **PII in source.** Realistic names and phone numbers are hardcoded. Remove them from production code; keep only in test fixtures.
5. **Release signed with the debug key.** It must not ship.
6. **Planned `SEND_SMS` silent SMS from the device is a Play Store policy risk.** Google restricts `SEND_SMS` to default SMS handler apps and a few approved exception categories. Plan an **SMS composer intent** (the user taps Send) as the offline path, and **server-sent SMS via an Edge Function** when online. See API_DESIGN §7.
7. **Background location** (`ACCESS_BACKGROUND_LOCATION`) needs a Play Console declaration and review. Prefer a **foreground service of type `location` started while the app is visible**. That covers tracking with the screen off using only "while in use" permission. Request background permission only if a later feature truly needs it.
8. There are currently no secrets in the code. Keep it that way: only the Supabase URL and the publishable/anon key go in the app. The service-role key and FCM service account belong only in Edge Function secrets.

### 7.2 Architecture
1. **No domain layer.** Models mix domain data and presentation (`Guardian.avatarColor: Color`, `expectedTimeLabel: String`, `trackingLink` getter with a hardcoded domain).
2. **`app_providers.dart` is a god file** holding service wiring, state for five features and mock-merging logic.
3. **Services depend on concrete models and know about the UI** (event titles and messages are built in services).
4. **The mock is the production path.** `tripRepositoryProvider` returns `MockTripRepository` unconditionally. Fakes belong only in tests and provider overrides.
5. **Synchronous repository API** (`List<…> getX()`). Real data is async and streamed, so the interfaces must change to `Future`/`Stream`.
6. **There are good seams to keep:** `TripRepository`, `LocalTripStorage`, `RemoteTripGateway`, `SmsFallbackGateway` and `BackgroundTrackingService` are already interfaces injected through providers. The new architecture formalises them; it does not invent new ones.

---

## 8. What to reuse (and how)

| Asset | Reuse plan |
|---|---|
| `core/theme/*` | **As-is.** It is the design system |
| `core/widgets/*`: `AppCard`, `AppShell`, `PrimaryButton`, `StatusChip`, `StatCard`, `SpeedGauge`, `PersonTile`/`PersonAvatar`, `ModeSwitch`, `DashedBorderPainter` | **As-is** |
| `trip_status_widgets.dart`: `ConnectivityStatusCard`, `CheckpointTimelineCard`, `TripEventsCard`, `showFamilyTrackingLinkSheet` | Keep the visuals. Make `ConnectivityStatusCard` read-only (remove manual channel toggles from production builds) |
| `RouteMap` (CustomPainter) | Keep as the **offline fallback / schematic** view when map tiles are unavailable |
| `InteractiveNepalMap` | Keep as the offline place picker, fed from the cached `places` table instead of Dart constants |
| All 10 screens | Keep layouts. Swap data sources to async providers and add loading/error/empty states |
| `app_router.dart` | Keep the route tree. Change the redirect to auth session + profile state, and remove the `'sita'` fallback |
| `TripProgressEvaluator` | Keep the **checkpoint-crossing algorithm**, fed by real distance-along-route and `DateTime` |
| `formatSmsPayload` format (`YB|trip|cp|km|kmh|BAT`) | Reuse for the offline SMS body (add a maps link) |
| Provider interfaces | Keep as domain repository/gateway contracts (async versions) |
| `widget_test.dart` flows | Keep as UI regression tests, running against fake repositories via `ProviderScope.overrides` |
| `MockTripRepository` / mock gateways | Move to `test/fakes/`. **Remove from `lib/`** |

---

## 9. Decisions needed from you

These affect the plan. Each has a recommended default that the roadmap assumes.

1. **Where v2 code lives.** *Recommended:* copy `../yatra-bharosa` into `yatra-bharosa-v2` (keeping its git history once committed) and evolve it there, so v1 stays as a frozen reference.
2. **Login method.** Supabase phone OTP needs a paid SMS provider (Twilio, MessageBird, Vonage or Textlocal). Delivery to Nepal (NTC/Ncell) should be tested first. *Recommended:* phone OTP as the primary method, because family members find each other by phone. Google sign-in is a fallback if SMS cost or delivery is a problem. The current "phone **and** Gmail" requirement should be dropped.
3. **Guardians without the app.** *Recommended:* Phase 1 requires guardians to install the app and accept an invite, which keeps RLS simple. The no-install web link is a later phase, using token-based access.
4. **Supabase project.** Restore "bnabeen's Project" or create a new dedicated project. *Recommended:* a new project named `yatra-bharosa`, with a separate dev project or branch.
5. **Location data retention.** *Recommended:* keep raw GPS points for 30 days after a trip ends, then delete them and keep only the trip summary.
6. **Final Android application id.** It cannot change after the first Play upload.
