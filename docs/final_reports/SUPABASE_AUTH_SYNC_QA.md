# Supabase Authentication and Sync QA

Generated: 2026-11-13

## Verdict: BLOCKED

No disposable non-production Supabase environment was confirmed. No Supabase, Deno, or Docker CLI is installed. No authentication, sync, storage, RLS, or two-account test was run. Production was not contacted.

Evidence: [environment preflight](../03_SUPABASE_AUTH_SYNC_QA/safe_test_environment_preflight_20261113.txt). Required external setup: a disposable Supabase project with test-only URL/publishable key configured locally, migrations applied, test inbox/account(s), storage bucket/policies, and Edge Function logs. Never send secrets in chat or use production accounts/data.

## Code and Migration Inspection

- [auth_service.dart](../../dolabi_app/lib/core/services/auth_service.dart) implements registration, sign-in, password reset email, session user access, and sign-out.
- [wardrobe_sync migration](../../dolabi_app/supabase/migrations/20261105173000_wardrobe_sync.sql) creates user-scoped tables and `auth.uid()` RLS policies; `wardrobe-media` is private and object paths are scoped to the current UID.
- [recommendation history migration](../../dolabi_app/supabase/migrations/20261106210000_recommendation_history.sql) also scopes records by user.
- [SupabaseWardrobeRepository](../../dolabi_app/lib/features/closet/data/supabase_wardrobe_repository.dart) reads/writes local SQLite and Supabase. It writes local data before remote writes but has no durable retry/outbox. No conflict-resolution behavior was verified.
- Local SQLite tables and SharedPreferences entity mappings are not scoped by account. Local rows and the single local profile can persist across sign-out/account changes; the authenticated `getItems` path merges local items and may upsert unmapped local rows to the active user. Treat multi-account data isolation as a high-priority release blocker until it is safely tested and fixed or disproven.
- The app's local and remote deletion paths do not establish complete local/remote image object cleanup. Storage orphan behavior remains a data lifecycle risk.
- No in-app account-deletion implementation was found in the inspected source, and no web deletion-request resource was supplied or confirmed. This matters because in-app account creation exists.

## Required Runtime Test Matrix

| Test | Status | Why |
|---|---|---|
| Register / sign in / password reset / logout | BLOCKED | No disposable project and test inbox |
| Session persistence | BLOCKED | Requires real disposable auth session and app restart |
| User-scoped read/write and RLS isolation | BLOCKED | Requires two disposable test accounts |
| Image upload/download and signed URL expiry | BLOCKED | Requires storage project and test images |
| Sync/retry/conflict behavior | BLOCKED | Requires disposable remote service and simulated network failures |
| Account switching/local data isolation | BLOCKED | Requires two-account runtime reproduction; code indicates unscoped local state |

Do not treat migration policies or mocked/widget tests as evidence of live RLS, session persistence, or synchronization.
