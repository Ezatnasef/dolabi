# Dolabi Database and Supabase Report

Date: 2026-12-02

## Environment and test status

| Check | Status | Result |
|---|---|---|
| Supabase staging configuration | BLOCKED | `supabase.env.example.json` contains placeholder values only; no staging values were available. |
| Local Supabase stack | BLOCKED | Docker is not installed and no usable local Supabase stack is available. Supabase project creation returned `Forbidden`. |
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
