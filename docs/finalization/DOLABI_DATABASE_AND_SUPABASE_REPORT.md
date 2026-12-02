# Dolabi Database and Supabase Report

Date: 2026-12-02

## Environment and test status

| Check | Status | Result |
|---|---|---|
| Supabase staging configuration | BLOCKED | The only authenticated project is `Dolabi Project` (`xlhfwkodzfefsfnenijb`) and it is `INACTIVE`. It was not modified or used for test data. |
| Project creation | BLOCKED | A previous test-project creation returned `Forbidden`; project creation approval or owner-only organization access is required. |
| Local Supabase stack | BLOCKED | Docker is not installed and the executable is absent. `npx supabase 3.5.0 db push --dry-run` confirms it cannot reach `127.0.0.1:54322`. |
| PostgreSQL fallback | BLOCKED | PostgreSQL 17 was discovered and an installation attempt was made, but the winget package download was denied with HTTP 403. |
| Local two-user demo fallback | PASS | Development-only Demo User 1 and Demo User 2 selectors were implemented. Android SQLite is already account-database scoped. Web uses separate SharedPreferences-backed repositories keyed by account ID. |
| Demo account isolation in browser | PASS | User A created `Demo A Shirt`, signed out, refreshed, and reopened it. User B then opened an empty closet and did not see User A's item. |
| Migration files reviewed | PASS | Four SQL migration files were inspected statically. |
| Migration execution | NOT TESTED | No database instance was available. |
| Authentication with two test users | NOT TESTED | No accounts were created; credentials and staging environment were unavailable. |
| CRUD and persistence | NOT TESTED | No connected backend was available. |
| Live RLS isolation | NOT TESTED | SQL assertions exist but were not run against PostgreSQL/Supabase. |
| Storage upload/read isolation | NOT TESTED | Policies were reviewed statically; no live Storage requests were made. |

## Static migration review

The app's migrations define:

- `profiles`, `clothing_items`, `outfits`, `outfit_items`, and `planned_outfits`.
- `recommendation_history`.
- `try_on_jobs` and worker lease/claim/complete/fail functions.
- Laundry lifecycle timestamps on clothing items.
- User-scoped RLS policies for profile, wardrobe, outfits, planning, recommendations, and try-on job reads.
- Private `wardrobe-media` and `try-on-media` buckets with owner-path checks.

The try-on migration limits client grants to selected read columns and grants worker RPC execution to `service_role`; it does not place a service-role key in client code. These are static observations, not proof of deployed policy behavior.

## Existing isolation tests

`supabase/tests/try_on_jobs_rls.test.sql` contains 14 pgTAP assertions with synthetic owner A/B UUIDs. It checks row visibility, ownership constraints, client status-update denial, service-role worker access, and try-on media path access. The test suite remains **NOT TESTED** until run against a compatible local or staging database.

## Required next setup

Provide a dedicated non-production Supabase project or install/configure Supabase CLI plus Docker for local development. Then apply migrations, run the pgTAP test, and perform authenticated CRUD and Storage tests with two synthetic accounts. Do not use production data or a service-role key in Flutter.
