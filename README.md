# Yatra Bharosa

Offline-first Android travel-safety app for road travellers in Nepal: trip sharing with family (Abhibhavak), offline location buffering, and SOS.

**Status:** foundation plus authentication and profiles (roadmap P0, P1, P3; see `PROGRESS.md`). Sign-in needs a configured Supabase project (`supabase/README.md`). The UI is complete. Features without a production backend run on demo data in dev builds only. See `ARCHITECTURE.md` ADR-04.

## Getting started

```bash
cp env/example.json env/dev.json      # fill SUPABASE_* once a project exists
flutter pub get
dart run build_runner build           # Drift code generation
flutter run --dart-define-from-file=env/dev.json
```

Checks: `flutter analyze` and `flutter test`.

## Documents

| File                     | Contents                                                       |
| ------------------------ | -------------------------------------------------------------- |
| `CLAUDE.md`              | Project rules                                                  |
| `PROJECT_AUDIT.md`       | Audit of the v1 prototype                                      |
| `DEVELOPMENT_ROADMAP.md` | Phases P0–P12 and order of work                                |
| `PROGRESS.md`            | Short status: what is done and what is open                    |
| `supabase/README.md`     | Migrations, RLS tests, required Auth dashboard settings        |
| `ARCHITECTURE.md`        | Layers, dependency injection, error handling, decisions (ADRs) |
| `DATABASE_DESIGN.md`     | Supabase schema, RLS, Drift schema                             |
| `API_DESIGN.md`          | Auth, RPCs, Realtime, Edge Functions, sync protocol            |

Inter font: SIL Open Font License, see `assets/fonts/OFL.txt`.

start project: flutter run -d chrome --web-port=3000 --dart-define-from-file=env/dev.json
