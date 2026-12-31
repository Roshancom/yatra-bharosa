# Progress — Yatra Bharosa

_Last checked: 2026-12-22, branch `feat/foundation` (nothing committed yet)_

## Goal
An offline-first Android app for road travellers in Nepal: GPS trip tracking, location sharing with family (Abhibhavak), offline storage with sync, and SOS.

## Done
- **P0/P1:** audit and foundation (clean architecture, Riverpod, Drift, env config, typed errors, OSM).
- **P3 auth and profiles** (ADR-14 to ADR-17): email sign-up/verify/reset by code, sign-in/out, optional phone OTP, Keystore session, profiles with RLS.
- **P5/P6 trip recording** (ADR-18 to ADR-20): start/pause/resume/end with real GPS in a foreground service; SQLite per account; OSM route; history; handles permission revoked, location off, app killed and phone restart.
- **Trip planning on a real map** (ADR-24): place search, map pin or GPS for From and Destination; road route with distance and time.
- **Start travel in the browser** (ADR-25): records in the open tab; the trip stores the planned route and chosen family.
- **Family sharing, P4 and the P8 core** (ADR-21/22, DATABASE_DESIGN §8):
  - One-time invite codes (only hashed on the server), accept, and remove from either side.
  - Per-trip sharing with chosen family members, at Start or from Live trip, and stop sharing.
  - Points upload offline-first, deduplicated. Guardians see "Shared with you" and a live OSM view over Realtime, with last location, last synced time and connection status.
  - Access ends at once when sharing stops or the link is removed. Past trips stay in "Shared with you" (ADR-26; needs migration `20261230000000` on the server).
  - Enforced by forced RLS and validated RPCs. Family links alone grant nothing.
- **Offline-first sync** (ADR-23): points saved offline are sent oldest first, once each, when the network returns. Retries use backoff with timeouts, survive restarts, and show their status to the traveller. Family see "Catching up" with the position's time, never a stale position as live.
- **Checks:** `flutter analyze` is clean; 226 tests and 75 SQL checks pass; the debug APK builds; on the emulator, the GPS recorder and the airplane-mode offline → online sync test both pass.

## Unfinished
- **Supabase is not set up.** The only project is paused, so neither migration is applied. Real sign-in, Realtime and the **two-account, two-device sharing test have not been run.**
- **No physical-phone GPS test yet** (screen-off drive on a Xiaomi/Samsung).
- **Sharing limits:**
  - Uploads pause while the app process is removed (the tracker keeps recording) and resume when the app opens; only shared trips are uploaded.
  - A trip left shared on a phone that never comes back online stays visible to its guardians.
  - The guardian has no offline cache and no "Call" button.
- **Next phases:** background upload worker and unshared-trip backup (rest of P7), checkpoints and battery P9, SOS P10. Places and Abhibhavak history are still demo data.
