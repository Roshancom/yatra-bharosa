# Supabase backend

Everything the server needs is in `migrations/`. Nothing is created by hand in
the dashboard except the **Auth settings** below, which SQL cannot change.

## Migrations

| File | What it does |
|---|---|
| `20261222000000_create_profiles.sql` | `public.profiles`, its triggers, RLS policies and column privileges (P3) |
| `20261223000000_family_sharing.sql` | Family invites and links, shared trips, location points, their RLS policies, RPCs and Realtime |
| `20261229000000_require_invite_relation.sql` | `create_family_invite` requires a name and a relation |

Apply with the Supabase CLI (`supabase link`, then `supabase db push`). The
project must be active; the project that exists today is **paused**, so nothing
has been applied yet.

## Testing the policies locally

```bash
supabase/tests/run_rls_tests.sh
```

Needs the PostgreSQL server binaries (`initdb`, `pg_ctl`) and `psql`. It starts
a throwaway cluster in a temp directory, loads a minimal mock of Supabase's
`auth` schema (`tests/support_mock_supabase.sql`), applies every migration and
runs `tests/profiles_rls_test.sql` (19 checks as `anon` and `authenticated`).
Nothing is left behind. Add a test file for every new table's policies.

## Auth settings to configure (Dashboard -> Authentication)

| Setting | Value | Why |
|---|---|---|
| Providers -> Email | enabled | email + password sign-in |
| **Confirm email** | **on** | users cannot sign in before verifying their address |
| Minimum password length | 8 (the app also requires a letter and a digit) | matches the app's validator |
| Email OTP length | 6 | the app accepts 6 to 10 digits |
| Providers -> Phone | enable only with an SMS provider (e.g. Twilio) | needed for phone OTP; then build with `PHONE_AUTH_ENABLED=true` |
| Sessions | keep refresh-token rotation on (default) | |
| Rate limits | keep the defaults or lower them | blunts guessing of codes and passwords |

### Email templates (Authentication -> Email Templates)

The app asks for a **code**, not a link. Put the token in the templates:

- **Confirm signup:** `Your Yatra Bharosa verification code is {{ .Token }}`
- **Reset password:** `Your Yatra Bharosa password reset code is {{ .Token }}`

If a template only contains `{{ .ConfirmationURL }}`, users get a link the app
cannot use.

## Keys

The app ships only `SUPABASE_URL` and the **publishable** key (see
`env/example.json`). The service-role / secret key never goes into the app,
the repository or a `--dart-define`; `AppEnv` refuses it at startup.
