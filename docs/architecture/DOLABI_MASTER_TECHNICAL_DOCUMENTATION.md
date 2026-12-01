# Dolabi Master Technical Documentation

**Document status:** Evidence-based repository audit snapshot
**Audit date:** 2026-11-29
**Repository root:** `F:\Projects\Dolabi`
**Release status:** `NO-GO FOR PRODUCTION DISTRIBUTION`

## 1. Executive Technical Summary

Dolabi is a Flutter wardrobe-management application with optional Supabase
authentication, synchronization, private media storage, local persistence,
recommendation logic, a TFLite clothing classifier, and a manual Kaggle
CatVTON virtual-try-on workflow.

Current evidence snapshot:

- On 2026-11-29, genuine CatVTON inference was reported as passing on an
  authenticated Kaggle session using a Tesla T4 GPU. This is
  `USER_SUPPLIED_EXECUTION_EVIDENCE`; the raw Kaggle log and generated PNG are
  not archived in the repository.
- The 2026-11-29 run produced and visually reviewed
  `catvton_result.png` in Kaggle with FP16, 768 x 1024, 50/50 inference steps,
  guidance 2.5, seed 2026, and 115.0 seconds execution time.
- Flutter static analysis passed with exit code 0.
- The latest Flutter test run passed with 143 tests passed and
  1 skipped; this is `USER_SUPPLIED_EXECUTION_EVIDENCE` because preserved
  command output is not independently archived in the repository.
- The Python worker package test run was reported as passing with 27 tests;
  this is `USER_SUPPLIED_EXECUTION_EVIDENCE` for the same reason.
- A fresh debug APK was reported as built successfully.
- The final enhanced APK is `com.dolabi.app`, version `1.0.0` version code
  `1`, size   `575794075` bytes, with SHA-256
  `8f14471af297a2b74f0ff891911ab97e7e3ecb44401e7bff8b00d8fb45dd46f6`
  and a debug-signed v2 signature.
- A physical Android 13 launch was observed, but result import, save, reopen,
  and local byte persistence remain unverified. The VS Code browser bridge
  could not persist the Kaggle PNG.

The APK is a debug-signed testing artifact. It is not production-signed and
must remain `NO-GO FOR PRODUCTION DISTRIBUTION`.

## 2. Repository Inventory

### 2.1 Current inspected inventory

| Area | Evidence | Count observed |
|---|---|---:|
| Flutter Dart sources | `dolabi_app/lib/**/*.dart` | 64 |
| Dart test files | `dolabi_app/test/**/*_test.dart` | 31 |
| Python worker tests | `dolabi_app/backend/catvton_worker/tests/test_*.py` | 6 |
| SQL migrations | `dolabi_app/supabase/migrations/*.sql` | 4 |
| Model/data files under assets | `dolabi_app/assets/models/*` | 4 |
| Try-On notebooks | `dolabi_app/ml/virtual_try_on/**` | INSPECTED |

Generated build, cache, `.dart_tool`, virtual-environment, and package-cache
directories were not used as source-of-truth evidence.

Repository cleanup snapshot:

- Git metadata was unavailable at both repository root and Flutter project
  root, so staged/unstaged differences could not be compared.
- Ambiguous evidence folders were moved only:
  `New folder` to `research/catvton/2026-11-29-results/` and `scr` to
  `docs/evidence/android-qa/scr/`.
- Reproducible pytest, run, validation, and `.dart_tool` caches were removed.
- `.venv`, `build/`, APK artifacts, datasets, notebooks, model files, masks,
  benchmarks, screenshots, and research evidence were preserved.

### 2.2 Primary application areas

| Path | Purpose | Status |
|---|---|---|
| `dolabi_app/lib/main.dart` | Application bootstrap, Supabase initialization, account scoping | Implemented |
| `dolabi_app/lib/core/router/app_router.dart` | GoRouter routes and bottom navigation shell | Implemented |
| `dolabi_app/lib/features/` | Authentication, closet, outfits, planner, laundry, profile, stats, and Try-On features | Implemented |
| `dolabi_app/lib/core/services/` | Storage, classifiers, recommendations, notifications, Try-On, synchronization | Implemented |
| `dolabi_app/lib/shared/models/models.dart` | Shared domain models | Implemented |
| `dolabi_app/supabase/migrations/` | PostgreSQL schema, RLS, storage, and functions | Source evidence |
| `dolabi_app/assets/models/` | TFLite classifier and validation metadata | Active asset |
| `dolabi_app/ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb` | Pinned Kaggle CatVTON notebook | Implemented/tested through 2026-11-29 GPU run |
| `dolabi_app/backend/catvton_worker/` | Remote Try-On API worker implementation | Implemented; runtime external service not independently verified |
| `dolabi_app/test/` | Flutter unit, widget, and integration-style tests | 31 files |

## 3. Product Overview and Scope

Dolabi provides wardrobe and outfit planning features, including account
scoping, closet management, outfit creation, calendar planning, laundry
tracking, statistics, weather-aware recommendation rules, and manual
CatVTON Try-On packaging.

The repository also contains a remote Try-On job implementation and worker,
but the 2026-11-29 CatVTON execution was an externally operated Kaggle manual
workflow. It must not be described as an automatic application-to-Kaggle API
integration.

## 4. System Architecture

```mermaid
flowchart LR
    U[User] --> F[Flutter App]
    F --> LP[(SharedPreferences)]
    F --> SQ[(Local SQLite/sqflite)]
    F --> SB[Supabase]
    SB --> PG[(PostgreSQL)]
    SB --> AU[Auth]
    SB --> ST[(Private Storage)]
    F --> CL[TFLite Clothing Classifier]
    F --> TK[Manual Kaggle Package]
    TK --> KG[Kaggle Tesla T4]
    KG --> OUT[catvton_result.png]
    OUT --> F
```

`main.dart` initializes Supabase only when
`DolabiSupabaseOptions.isConfigured` is true. Without a configured/initialized
client, account-scoped application logic falls back to local repositories.
The app listens to Supabase auth state changes and activates repositories for
the current account ID.

## 5. Flutter Application Architecture

- UI/state: Flutter with `flutter_riverpod`.
- Routing: `go_router`.
- Entry point: `dolabi_app/lib/main.dart`.
- Application routes: `dolabi_app/lib/core/router/app_router.dart`.
- Generated Arabic/English localizations: `dolabi_app/lib/core/l10n/generated/`.
- Theme configuration: `dolabi_app/lib/core/theme/app_theme.dart`.
- Local settings/data: `SharedPreferences`.
- Local image/files: `path_provider` and app-private storage.
- Local relational storage: `sqflite`.
- Remote backend: `supabase_flutter`.

### Application component diagram

```mermaid
flowchart TB
    UI[Presentation screens/widgets]
    Provider[Riverpod providers]
    Domain[Domain models and rules]
    Repo[Repositories]
    Local[Local repositories/SharedPreferences]
    Remote[Supabase repositories]
    AI[TFLite classifier]
    TO[Manual Try-On workflow]

    UI --> Provider
    Provider --> Repo
    Repo --> Local
    Repo --> Remote
    UI --> AI
    UI --> TO
```

## 6. Feature-by-Feature Implementation

| Feature | Implementation evidence | Status |
|---|---|---|
| Authentication/account scope | `main.dart`, auth feature, Supabase auth state listener | Implemented; live account journeys not independently executed in this audit |
| Wardrobe CRUD | Closet repository and Supabase wardrobe repository | Implemented; test coverage exists |
| Clothing photo upload/preview | Image picker, local image storage, wardrobe editor | Implemented |
| Favorites/laundry/bulk actions | Closet, laundry lifecycle, notification service, and repository sources | IMPLEMENTED_AND_TESTED; Android notification delivery not runtime-verified |
| Outfit builder/saved outfits | Outfits and builder screens/routes | Implemented |
| Planner/calendar/reminders | Planner feature, `table_calendar`, notifications | Implemented; external Android notification runtime not verified |
| Recommendations | `RuleBasedOutfitRecommender`, recommendation rules/history | Implemented rule-based logic |
| Clothing classifier | TFLite asset and native classifier service | Implemented; only repository report metrics are available |
| Arabic/English and RTL | ARB/generated localization plus router/theme integration | Implemented |
| Virtual Try-On package and mask | Manual workflow and mask editor | Implemented and locally test-covered |
| Virtual Try-On result import/save/reopen | Manual workflow and local result store | Implemented; latest APK runtime BLOCKED |

## 7. Data Model and Database Schema

Schema evidence comes from exactly four SQL migrations:

- `dolabi_app/supabase/migrations/20261105173000_wardrobe_sync.sql`
- `dolabi_app/supabase/migrations/20261106210000_recommendation_history.sql`
- `dolabi_app/supabase/migrations/20261115120000_try_on_jobs.sql`
- `dolabi_app/supabase/migrations/20261129190000_laundry_lifecycle.sql`

The migrations define seven application tables and 80 declared columns:
profiles 8, clothing_items 21, outfits 8, outfit_items 3, planned_outfits 5,
recommendation_history 12, and try_on_jobs 23.

No additional application SQL migrations were found in the migration directory.

### 7.1 Complete table and column reference

| Table | Column | SQL type | Nullability/default | Key or constraint |
|---|---|---|---|---|
| profiles | id | uuid | NOT NULL; no default | Primary key; FK to `auth.users(id)` ON DELETE CASCADE |
| profiles | display_name | text | NOT NULL; default `''` | — |
| profiles | gender | text | NOT NULL; default `''` | — |
| profiles | city | text | NOT NULL; default `''` | — |
| profiles | style_preferences | jsonb | NOT NULL; default `'[]'::jsonb` | — |
| profiles | person_photo_path | text | Nullable; no explicit default | — |
| profiles | created_at | timestamptz | NOT NULL; default `now()` | — |
| profiles | updated_at | timestamptz | NOT NULL; default `now()` | — |
| clothing_items | id | uuid | NOT NULL; default `gen_random_uuid()` | Primary key; unique `(id,user_id)` added by Try-On migration |
| clothing_items | user_id | uuid | NOT NULL | FK to `auth.users(id)` ON DELETE CASCADE |
| clothing_items | name | text | NOT NULL | — |
| clothing_items | category | text | NOT NULL | — |
| clothing_items | color | text | NOT NULL | — |
| clothing_items | color_value | integer | NOT NULL | — |
| clothing_items | seasons | jsonb | NOT NULL; default `'[]'::jsonb` | — |
| clothing_items | styles | jsonb | NOT NULL; default `'[]'::jsonb` | — |
| clothing_items | material | text | NOT NULL; default `''` | — |
| clothing_items | brand | text | Nullable | — |
| clothing_items | notes | text | Nullable | — |
| clothing_items | photo_path | text | Nullable | — |
| clothing_items | price | numeric | Nullable | — |
| clothing_items | times_worn | integer | NOT NULL; default `0` | — |
| clothing_items | last_worn_at | timestamptz | Nullable | — |
| clothing_items | is_favorite | boolean | NOT NULL; default `false` | — |
| clothing_items | in_laundry | boolean | NOT NULL; default `false` | — |
| clothing_items | laundry_started_at | timestamptz (Supabase), INTEGER milliseconds (SQLite) | Nullable | Added by migration `20261129190000_laundry_lifecycle.sql` |
| clothing_items | expected_available_at | timestamptz (Supabase), INTEGER milliseconds (SQLite) | Nullable | Added by migration `20261129190000_laundry_lifecycle.sql` |
| clothing_items | created_at | timestamptz | NOT NULL; default `now()` | — |
| clothing_items | updated_at | timestamptz | NOT NULL; default `now()` | — |
| outfits | id | uuid | NOT NULL; default `gen_random_uuid()` | Primary key |
| outfits | user_id | uuid | NOT NULL | FK to `auth.users(id)` ON DELETE CASCADE |
| outfits | name | text | NOT NULL | — |
| outfits | occasion | text | NOT NULL | — |
| outfits | season | text | NOT NULL | — |
| outfits | reason | text | NOT NULL; default `''` | — |
| outfits | created_at | timestamptz | NOT NULL; default `now()` | — |
| outfits | updated_at | timestamptz | NOT NULL; default `now()` | — |
| outfit_items | outfit_id | uuid | NOT NULL | Composite PK; FK to `outfits(id)` ON DELETE CASCADE |
| outfit_items | clothing_item_id | uuid | NOT NULL | Composite PK; FK to `clothing_items(id)` ON DELETE CASCADE |
| outfit_items | slot | text | NOT NULL | — |
| planned_outfits | id | uuid | NOT NULL; default `gen_random_uuid()` | Primary key |
| planned_outfits | user_id | uuid | NOT NULL | FK to `auth.users(id)` ON DELETE CASCADE |
| planned_outfits | outfit_id | uuid | NOT NULL | FK to `outfits(id)` ON DELETE CASCADE |
| planned_outfits | planned_date | date | NOT NULL | — |
| planned_outfits | notification_id | integer | Nullable | — |
| planned_outfits | unique constraint | — | — | Unique `(user_id, planned_date)` |
| recommendation_history | id | uuid | NOT NULL; default `gen_random_uuid()` | Primary key |
| recommendation_history | user_id | uuid | NOT NULL | FK to `auth.users(id)` ON DELETE CASCADE |
| recommendation_history | signature | text | NOT NULL | — |
| recommendation_history | item_ids | jsonb | NOT NULL; default `'[]'::jsonb` | — |
| recommendation_history | occasion | text | NOT NULL; default `'unknown'` | — |
| recommendation_history | reason | text | NOT NULL; default `''` | — |
| recommendation_history | feedback | text | Nullable | Check allowed values |
| recommendation_history | rating | smallint | Nullable | Check `rating IS NULL OR rating between 1 and 5` |
| recommendation_history | shown_count | integer | NOT NULL; default `1` | — |
| recommendation_history | last_seen_at | timestamptz | NOT NULL; default `now()` | — |
| recommendation_history | created_at | timestamptz | NOT NULL; default `now()` | — |
| recommendation_history | updated_at | timestamptz | NOT NULL; default `now()` | — |
| recommendation_history | unique constraint | — | — | Unique `(user_id, signature)` |
| try_on_jobs | id | uuid | NOT NULL; default `gen_random_uuid()` | Primary key |
| try_on_jobs | user_id | uuid | NOT NULL | FK to `auth.users(id)` ON DELETE CASCADE |
| try_on_jobs | garment_id | uuid | Nullable | Composite FK `(garment_id,user_id)` to `(clothing_items.id,user_id)` ON DELETE SET NULL |
| try_on_jobs | person_image_path | text | NOT NULL | Unique; check exact `<user_id>/<job_id>/person.png` |
| try_on_jobs | result_image_path | text | NOT NULL | Unique; check owner/job pattern and `.png` |
| try_on_jobs | status | text | NOT NULL; default `awaiting_upload` | Check allowed status values |
| try_on_jobs | error_code | text | Nullable | Check against allowed error codes |
| try_on_jobs | error_message | text | Nullable | Check `NULL OR length <= 240` |
| try_on_jobs | attempts | integer | NOT NULL; default `0` | Check between `0` and `5` |
| try_on_jobs | idempotency_key | uuid | NOT NULL | Unique `(user_id,idempotency_key)` |
| try_on_jobs | worker_id | text | Nullable | — |
| try_on_jobs | worker_lease_token | uuid | Nullable | — |
| try_on_jobs | worker_lease_until | timestamptz | Nullable | Processing-state check |
| try_on_jobs | completed_lease_token | uuid | Nullable | — |
| try_on_jobs | created_at | timestamptz | NOT NULL; default `now()` | — |
| try_on_jobs | updated_at | timestamptz | NOT NULL; default `now()` | — |
| try_on_jobs | started_at | timestamptz | Nullable | — |
| try_on_jobs | completed_at | timestamptz | Nullable | — |
| try_on_jobs | person_deleted_at | timestamptz | Nullable | — |
| try_on_jobs | expires_at | timestamptz | NOT NULL | — |
| try_on_jobs | cancel_requested_at | timestamptz | Nullable | — |
| try_on_jobs | saved_at | timestamptz | Nullable | — |
| try_on_jobs | deleted_at | timestamptz | Nullable | — |

Additional SQL constraints on `try_on_jobs` require processing rows to have
worker lease token and lease deadline; non-processing rows must have both
lease fields null. Status, error-code, attempt, path, and error-message checks
are defined in `20261115120000_try_on_jobs.sql`.

### 7.2 Indexes and triggers

| Object | Definition |
|---|---|
| `clothing_items_user_id_idx` | `(user_id, created_at DESC)` |
| `outfits_user_id_idx` | `(user_id, created_at DESC)` |
| `planned_outfits_user_date_idx` | `(user_id, planned_date)` |
| `recommendation_history_user_seen_idx` | `(user_id, last_seen_at DESC)` |
| `try_on_jobs_user_created_idx` | `(user_id, created_at DESC)` WHERE `deleted_at IS NULL` |
| `try_on_jobs_queue_idx` | `(created_at)` WHERE `status = 'queued'` |
| `try_on_jobs_expiry_idx` | `(expires_at)` WHERE status is awaiting/failed/completed/expired |
| `try_on_jobs_lease_idx` | `(worker_lease_until)` WHERE `status = 'processing'` |
| `clothing_items_id_user_id_key` | Unique `(id,user_id)` for Try-On composite garment foreign key |

`set_updated_at()` is an invoker function used as BEFORE UPDATE on profiles,
clothing, outfits, and recommendation history. `try_on_jobs_set_updated_at`
uses the same function on Try-On jobs. `create_profile_for_user()` is a
security-definer trigger function on `auth.users` inserts.

Try-On SQL functions:
`try_on_can_upload_person`, `try_on_can_read_result`,
`try_on_can_delete_media`, `claim_try_on_job`, `heartbeat_try_on_job`,
`complete_try_on_job`, and `fail_try_on_job`. Claim/heartbeat/complete/fail
functions are granted to `service_role` and revoked from public, anon, and
authenticated roles. The three media helper functions are revoked from public
and anon and granted to authenticated users.

### 7.3 RLS and storage policies

Eleven policy definitions are present in the migrations:

| Policy | Table/bucket | Operation | Ownership condition |
|---|---|---|---|
| Users manage their profile | profiles | ALL | `id = auth.uid()` |
| Users manage their clothing | clothing_items | ALL | `user_id = auth.uid()` |
| Users manage their outfits | outfits | ALL | `user_id = auth.uid()` |
| Users manage their outfit items | outfit_items | ALL | Existing parent outfit and clothing item both belong to `auth.uid()` |
| Users manage their planned outfits | planned_outfits | ALL | `user_id = auth.uid()` |
| Users manage recommendation history | recommendation_history | ALL | `user_id = auth.uid()` |
| Users manage their wardrobe media | storage.objects / wardrobe-media | ALL | First folder segment equals `auth.uid()` |
| Users read their try-on jobs | try_on_jobs | SELECT | `user_id = auth.uid()` and `deleted_at IS NULL` |
| Try-on owners upload pending person images | storage.objects / try-on-media | INSERT | Bucket plus `try_on_can_upload_person(name)` |
| Try-on owners read their result images | storage.objects / try-on-media | SELECT | Bucket plus `try_on_can_read_result(name)` |
| Try-on owners delete their media | storage.objects / try-on-media | DELETE | Bucket plus `try_on_can_delete_media(name)` |

The migration contains 11 policy definitions in the table above: five core
wardrobe/profile/outfit table policies plus wardrobe storage, one
recommendation-history policy, one Try-On table policy, and three Try-On
storage policies.

| Table | Ownership/relationships | RLS status |
|---|---|---|
| `profiles` | `id` references `auth.users(id)` | Enabled; all operations restricted to `id = auth.uid()` |
| `clothing_items` | `user_id` references `auth.users(id)` | Enabled; all operations restricted to owner |
| `outfits` | `user_id` references `auth.users(id)` | Enabled; all operations restricted to owner |
| `outfit_items` | Composite primary key; references outfits and clothing items | Enabled; policy verifies ownership of both parent entities |
| `planned_outfits` | References user and outfit; unique user/date | Enabled; all operations restricted to owner |
| `recommendation_history` | `user_id` references `auth.users(id)` | Enabled; all operations restricted to owner |
| `try_on_jobs` | `user_id` references auth users; optional garment ownership composite foreign key | Enabled; read policy owner-scoped |

`try_on_jobs` also has status, retry, lease, expiry, error-code, idempotency,
and media-path constraints. The migration grants authenticated read access to
selected fields but not general table mutation; media access is mediated by
owner-scoped storage helper functions and policies.

Storage buckets visible in migrations:

- `wardrobe-media`: private.
- `try-on-media`: private, 20 MiB limit, PNG/JPEG/WebP allowed.

Full table column and constraint details remain traceable to the SQL
migrations themselves. This master file intentionally avoids restating every
column until the complete schema inventory is expanded.

```mermaid
erDiagram
    AUTH_USERS ||--|| PROFILES : "creates"
    AUTH_USERS ||--o{ CLOTHING_ITEMS : owns
    AUTH_USERS ||--o{ OUTFITS : owns
    OUTFITS ||--o{ OUTFIT_ITEMS : contains
    CLOTHING_ITEMS ||--o{ OUTFIT_ITEMS : included_in
    AUTH_USERS ||--o{ PLANNED_OUTFITS : plans
    OUTFITS ||--o{ PLANNED_OUTFITS : scheduled
    AUTH_USERS ||--o{ RECOMMENDATION_HISTORY : receives
    AUTH_USERS ||--o{ TRY_ON_JOBS : submits
    CLOTHING_ITEMS o|--o{ TRY_ON_JOBS : garment
```

## 8. Supabase Backend and Security

Evidence:

- Main client initialization: `dolabi_app/lib/main.dart`.
- Supabase options: `dolabi_app/lib/supabase_options.dart`.
- Wardrobe sync: `dolabi_app/supabase/migrations/20261105173000_wardrobe_sync.sql`.
- Recommendation history migration:
  `dolabi_app/supabase/migrations/20261106210000_recommendation_history.sql`.
- Try-On migration:
  `dolabi_app/supabase/migrations/20261115120000_try_on_jobs.sql`.

No secret values are reproduced here. Configuration is variable-driven.
RLS is enabled for the migration-defined tables and private buckets.
Production RLS behavior was not queried or modified during this audit.

## 9. API and External Integrations

| Integration | Purpose | Status |
|---|---|---|
| Supabase Auth/DB/Storage | Accounts, wardrobe sync, history, Try-On jobs/media | Implemented client and migrations |
| OpenWeather or configured weather provider | Weather-aware recommendations | Verify provider call in app source before external claim |
| TFLite | On-device clothing classification | Implemented |
| Kaggle | User-operated CatVTON notebook/GPU | Manual, not automatic API |
| Replicate | Legacy/optional Try-On service source | Present in repository; not used for 2026-11-29 CatVTON evidence |
| Hugging Face | Model/checkpoint download source for notebook | Notebook/revision evidence |

### 9.1 Detailed integration reference

| Provider/function | Purpose/source | HTTP/method or function | Request/response | Auth/error/timeout | Runtime status |
|---|---|---|---|---|---|
| Supabase Edge Function `try-on-jobs` | Create/upload/submit/get/list/cancel/delete/save remote Try-On jobs | `POST`, Supabase Function `try-on-jobs` | Actions in JSON body, `job` or `jobs` response | Bearer user token or `X-Try-On-Worker` secret; 400/401/409/429/503/500-style errors | Implemented; external staging runtime NOT_TESTED |
| Supabase Edge Function `virtual-try-on` | Legacy paid Try-On endpoint | `POST`, function currently returns HTTP 410 | Fixed disabled response | CORS headers only; no inference call | Implemented as disabled |
| CatVTON Python worker | Poll and process remote Try-On jobs | Internal `JobApi.call(action)` POST to `${SUPABASE_URL}/functions/v1/try-on-jobs` | JSON `{"action":...}` and lease/job payloads | Anon key plus worker secret header; connect/read timeouts `(10,30)` or `(10,120)` for storage | Implemented; live GPU runtime NOT_TESTED |
| Python Supabase storage | Download person/garment signed URLs and upload PNG | HTTP GET/PUT signed storage URLs | Image bytes and MIME type; PNG output | Anon key header, 10/120-second timeout, redirect disabled | Implemented; external runtime NOT_TESTED |
| Open-Meteo geocoding | Convert city name to coordinates | HTTPS GET `geocoding-api.open-meteo.com/v1/search` | `name,count,language,format`; `results[]` | 15-second timeout; HTTP/status/format handling | Implemented; external runtime NOT_TESTED |
| Open-Meteo forecast | Retrieve current and 5-day weather | HTTPS GET `api.open-meteo.com/v1/forecast` | Coordinate/current/daily parameters; current/daily JSON | 15-second timeout; HTTP/status/format handling | Implemented; external runtime NOT_TESTED |
| Kaggle manual notebook | User-operated CatVTON input/output workflow | No application API call; private Kaggle Dataset and notebook UI | ZIP inputs and downloaded PNG | Kaggle account/quota; explicit user upload/download | Genuine 2026-11-29 evidence supplied by user; raw repository evidence absent |
| Replicate | Paid Try-On disabled | No network call in `ReplicateTryOnService` | Throws state error if invoked | Not available | Implemented as disabled; NOT_TESTED |

## 10. AI/ML System Overview

The repository contains:

- A TFLite clothing classifier.
- A rule-based outfit recommender.
- A manual CatVTON/Kaggle Try-On pipeline.
- A Python CatVTON worker and API implementation.
- Experimental/benchmark assets outside the scope of production claims.

## 11. Clothing Classification Model

| Item | Evidence |
|---|---|
| Artifact | `dolabi_app/assets/models/dolabi_clothing_classifier.tflite` |
| Size | `1112936` bytes |
| Labels | `dolabi_app/assets/models/labels.txt`: tops, bottoms, dresses, outerwear, shoes, accessories |
| Runtime | TFLite Flutter native interpreter |
| Input preprocessing | Dynamic input tensor shape; resize to tensor dimensions; RGB doubles |
| Output | Score vector; highest score selected |
| Integration | `dolabi_app/lib/core/services/clothing_classifier_io.dart` |
| Production status | Implemented |

Historical validation metadata:

- Dataset: `ml/dataset/validation`
- 341 images
- 289 correct
- Reported accuracy: `0.8475073313782991`
- Reported error rate: `0.15249266862170086`

This is `REPORTED_HISTORICAL`/`NOT_REPRODUCED` unless the exact holdout
procedure is rerun by a separate validation process.

| Class | Images | Precision | Recall | F1 |
|---|---:|---:|---:|---:|
| tops | 159 | 0.8554216867469879 | 0.8930817610062893 | 0.8738461538461538 |
| bottoms | 86 | 0.9594594594594594 | 0.8255813953488372 | 0.8875000000000001 |
| dresses | 32 | 0.6666666666666666 | 0.5625 | 0.6101694915254238 |
| outerwear | 24 | 0.5833333333333334 | 0.875 | 0.7000000000000001 |
| shoes | 26 | 0.9615384615384616 | 0.9615384615384616 | 0.9615384615384616 |
| accessories | 14 | 1.0 | 0.8571428571428571 | 0.923076923076923 |

## 12. Recommendation Engine

The recommendation engine is rule-based.

Evidence:

- `dolabi_app/lib/core/services/outfit_recommender.dart`
- `dolabi_app/lib/features/outfits/domain/recommendation_rules.dart`
- `dolabi_app/lib/core/services/recommendation_history_service.dart`

Actual scoring in `outfit_recommender.dart`:

- Season compatibility: +4.
- Preferred style compatibility: +3.
- Favorite item: +2.
- Never worn: +1.

Weather thresholds visible in `recommendation_rules.dart`:

- Warm layer: feels-like below 16 C.
- Hot: feels-like at least 27 C.
- Windy: wind speed at least 25.
- Cold: feels-like below 10 C.
- Rain detected by condition text containing `rain`.

The actual implementation also filters laundry state and category
compatibility and records history/feedback in Supabase or local services.

### 12.1 Laundry eligibility hardening

`ClothingItem.isAvailable` is now the central availability check used by the
rule-based recommender. A laundry item cannot enter candidate generation,
manual outfit builder selection, saved-outfit wear, or planned-outfit
planning. Expected laundry time does not automatically mark an item clean;
the item remains unavailable until the user confirms it as clean.

### 12.2 Occasion, location, and environment context

The recommender accepts a typed `RecommendationContext` with:

- `Occasion`: existing casual/university/work/business/formal/wedding/sport/
  party/date/travel/prayer values plus dinner, familyGathering, interview,
  and graduation.
- `RecommendationLocation`: universityCampus, office, restaurant, cafe,
  shoppingMall, weddingHall, beach, gym, home, outdoorEvent,
  travelDestination, conferenceVenue, school, and hospital.
- `OutfitEnvironment`: indoor, outdoor, or both.

Location and environment values contribute documented style preferences to
the existing rule-based scoring; they do not create a trained ML model and do
not invent clothing attributes absent from the `ClothingItem` model.

## 13. FashionCLIP and Retrieval Experiments

No FashionCLIP production integration can be claimed from the repository
evidence inspected for this update. Any benchmark/report must remain
experimental unless a current reproducible retrieval dataset and labels are
present.

## 14. Virtual Try-On and CatVTON

### 14.1 Implemented workflow

The exact implemented code path is:

1. `TryOnScreen` collects a person photo.
2. The user selects an upper-body `tops` item with `photoPath`.
3. `ManualTryOnWorkflow` normalizes the person and garment images.
4. `TryOnMaskEditorDialog` lets the user paint white replacement pixels and
   erase them back to black.
5. The mask is validated and displayed.
6. A private ZIP contains `person.png`, `garment.png`, `manual_mask.png`,
   the notebook, and package instructions.
7. The user manually uploads the ZIP to a private Kaggle Dataset.
8. The pinned notebook runs CatVTON on Kaggle GPU.
9. The user downloads `catvton_result.png`.
10. The app imports and validates the PNG and is intended to save/reopen it.

Evidence: `dolabi_app/lib/features/try_on/presentation/try_on_screen.dart`,
`try_on_mask_editor.dart`, `manual_try_on_workflow.dart`, and
`dolabi_app/ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`.

### 14.2 Model pins

| Component | Revision |
|---|---|
| CatVTON source | `24a6952918a8c6168b89ae32ad61e7e447e3987b` |
| CatVTON weights | `2969fcf85fe62f2036605716f0b56f0b81d01d79` |
| Weight subfolder | `mix-48k-1024/attention` |
| Inpainting base | `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb` |
| VAE | `31f26fdeee1355a5c34592e401dd41e45d25a493` |

The notebook pins the VAE SHA-256:
`a1d993488569e928462932c8c38a0760b874d166399b14414135bd9c42df5815`.

### 14.3 2026-11-29 latest execution snapshot

This snapshot is `USER_SUPPLIED_EXECUTION_EVIDENCE` unless the raw Kaggle log
is independently archived in the repository. It is not treated as a rerun.

| Item | Value | Status |
|---|---|---|
| Environment | Authenticated Kaggle session | USER_SUPPLIED_EXECUTION_EVIDENCE |
| GPU | Tesla T4, GPU 0 | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Precision | FP16 | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Resolution | 768 x 1024 | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Steps | 50/50 | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Guidance scale | 2.5 | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Seed | 2026 | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Inference time | 115.0 seconds | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Peak allocated VRAM | 4.89 GiB | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Peak reserved VRAM | 5.84 GiB | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Synthetic person SHA-256 | `42cb854c1fa3c1063d5794eaec16d678f682eba4de87578c3356c2700ee82495` | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Output SHA-256 | `fefc40150c70c48722f569a8a83a2c6cf2883dd15360184ceb75a9606cdf87da` | USER_SUPPLIED_EXECUTION_EVIDENCE |

The mask was reported as binary, visually reviewed, with 31.77% white area
and bounds `(102,324,615,1021)`. The output preview showed clear clothing
replacement with recognizable pose and background. This was synthetic-person
validation, not real-user or clinical validation.

### 14.4 Android and persistence status

The final APK launch was observed on a physical Android 13 device
(Redmi 2201117TG): the package process was active and MainActivity was
resumed. Import, save, reopen, byte persistence, notification delivery, and
the complete UI journey remain BLOCKED because the UI could not be safely
interacted with beyond launch verification. The VS Code browser bridge could
not persist the Kaggle output PNG to Windows. No fake or reconstructed PNG
was substituted.

## 15. Dataset Documentation

Available evidence includes `ml/dataset/validation` referenced by
`validation-report.json`, but the full dataset source/license/splits could not
be reconstructed solely from the supplied repository evidence. The following
items remain `NOT_AVAILABLE`:

- Dataset license.
- Original source URL/revision.
- Exact usable sample count outside validation report.
- Train/validation/test split provenance.
- Deduplication and leakage checks.
- Augmentation procedure.

## 16. Model Training and Evaluation

No training script or dataset was used in this audit to recalculate the
clothing classifier metrics. The repository validation report is preserved as
historical reported evidence.

The 2026-11-29 CatVTON run did not establish model training, retraining, or
general consumer accuracy. It demonstrated a successful inference snapshot for
the exact synthetic test setup.

## 17. Benchmarks and Performance

No Android, TFLite, Supabase, or end-to-end user latency benchmark was
reproduced during this documentation update.

The latest CatVTON GPU measurements are not Android performance measurements
and must not be presented as app runtime performance.

## 18. Testing and Quality Assurance

### 18.1 Latest validation snapshot

| Check | Result | Evidence |
|---|---|---|
| `flutter analyze --no-pub` | PASS, exit 0, no issues | VERIFIED_CURRENT: executed 2026-11-29 |
| `flutter test --no-pub` | PASS, 143 passed, 1 skipped | VERIFIED_CURRENT: executed 2026-11-29 |
| Python CatVTON worker tests | PASS, 27 passed | VERIFIED_CURRENT: executed 2026-11-29 |
| Kaggle model load | PASS | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Genuine CatVTON inference | PASS | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Output integrity/visual review | PASS | USER_SUPPLIED_EXECUTION_EVIDENCE |
| APK build | PASS, exit 0 | Inspectable artifact exists; raw build output was supplied, not independently archived as command transcript |
| APK v2 signature | PASS | Inspectable APK signature tooling result from prior verification |
| Latest APK runtime launch | PARTIAL PASS | Physical Android 13 process/MainActivity resumed; no safe UI journey completed |
| Latest APK import/save/reopen | BLOCKED | No test device and no persisted output bytes |
| Local PNG persistence | BLOCKED | Browser bridge limitation |

### 18.2 Try-On verification dimension matrix

| Verification point | Source implementation | Unit/widget coverage | Automated result | Integration/runtime |
|---|---|---|---|---|
| ZIP package generation | IMPLEMENTED_NOT_RUNTIME_VERIFIED | Present in Try-On workflow tests | Test record source in repository | NOT_TESTED as a physical-device journey |
| ZIP member validation | IMPLEMENTED_NOT_RUNTIME_VERIFIED | Flutter/Python contract tests | Repository test coverage | NOT_TESTED external |
| Mask validation | IMPLEMENTED_NOT_RUNTIME_VERIFIED | Mask and workflow tests | Repository test coverage | NOT_TESTED visually on latest APK |
| Notebook contract | Implemented | Python notebook contract test | Test suite supplied by latest snapshot | NOT_TESTED independently by this audit |
| Kaggle pipeline load | Notebook and runtime source | No independent repository browser log | Genuine load reported by supplied evidence | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Genuine Kaggle inference | Notebook implementation | No unit test substitutes for GPU inference | 50/50 reported complete | USER_SUPPLIED_EXECUTION_EVIDENCE |
| PNG output integrity | Notebook validation code | Local tests for import/PNG validation | Hash supplied but PNG absent | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Visual inspection | Not automated by source code | NOT_TESTED | Supplied visual description | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Latest APK launch | Flutter app source | Unit/widget suite not equivalent | APK build/sig evidence supplied | BLOCKED |
| Latest APK file import | Try-On screen implementation | Local workflow tests may cover import logic | NOT independently passed on latest APK | BLOCKED |
| Latest APK save | Local result store implementation | Reopen/save unit tests exist historically | NOT independently passed on latest APK | BLOCKED |
| Latest APK reopen | Saved Looks implementation | Reopen unit tests exist historically | NOT independently passed on latest APK | BLOCKED |
| Persistence after restart | SharedPreferences/local image storage | Repository test coverage exists | NOT independently passed on latest APK | BLOCKED |

### 18.3 Test inventory

- Dart test files: 31.
- Python worker test files: 6.
- SQL RLS/integration tests: NOT AVAILABLE unless present in uninspected test
  infrastructure.
- Device tests: BLOCKED for the latest APK.
- External production service tests: NOT TESTED.

## 19. Privacy and Security Audit

- Supabase private media buckets are visible in migrations.
- Try-On and wardrobe RLS is owner-scoped.
- Photos are selected locally and the manual Kaggle workflow uploads the package
  only after explicit user action.
- The app does not upload local photos to Supabase in the manual workflow.
- No secrets are included in this document.
- Production Supabase RLS was not queried or modified.
- Latest APK runtime security behavior was not tested on a connected device.
- The remote Try-On worker and storage boundaries require independent staging
  verification before production claims.

## 20. Dependencies and License Matrix

Evidence files:

- `dolabi_app/pubspec.yaml`
- `dolabi_app/pubspec.lock`
- `dolabi_app/ml/requirements.txt`
- `dolabi_app/ml/fashionclip-requirements.txt`
- `dolabi_app/ml/experiments/fashionclip_benchmark/requirements.txt`
- `dolabi_app/ml/experiments/fashionclip_benchmark/requirements-visualization.txt`
- CatVTON notebook and benchmark documentation

| Component | Version/revision | License evidence | Commercial-use status | Evidence path | Status |
|---|---|---|---|---|---|
| CatVTON code/checkpoint/demo | Source `24a6952918a8c6168b89ae32ad61e7e447e3987b` | Notebook references CC BY-NC-SA 4.0 | Non-commercial restriction identified; legal review required | `dolabi_app/ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb` | License referenced, not independently inspected |
| Stable Diffusion inpainting base | `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb` | Notebook references CreativeML OpenRAIL-M | Separate terms apply; legal review required | CatVTON notebook | License referenced, not independently inspected |
| VAE | `31f26fdeee1355a5c34592e401dd41e45d25a493` | No standalone license file inspected | UNKNOWN | CatVTON notebook pins only | UNKNOWN |
| Clothing TFLite artifact | `assets/models/dolabi_clothing_classifier.tflite` | No model license file inspected | UNKNOWN | `dolabi_app/assets/models/` | UNKNOWN |
| Validation dataset | `ml/dataset/validation` | No dataset license metadata found in this audit | UNKNOWN | `assets/models/validation-report.json` | UNKNOWN |
| Direct Flutter dependencies | Versions in `pubspec.yaml` | Package license texts were not inspected in this documentation audit | UNKNOWN at project-license-clearing level | `dolabi_app/pubspec.yaml`, `pubspec.lock` | UNKNOWN |
| Python worker dependencies | Requirements/manifests in repository | Package license texts were not inspected | UNKNOWN at project-license-clearing level | `dolabi_app/backend/catvton_worker/`, `dolabi_app/ml/requirements.txt` | UNKNOWN |

No dependency license-clearing claim is made. Current count of dependency
packages with explicitly inspected license evidence in this audit: `0`.

## 21. Build and Deployment

- Flutter package version: `1.0.0+1`.
- APK package: `com.dolabi.app`.
- Build command: `flutter build apk --debug --no-pub`.
- Build status: PASS, exit code 0, executed 2026-11-29.
- Final enhanced debug APK SHA-256:
  `8f14471af297a2b74f0ff891911ab97e7e3ecb44401e7bff8b00d8fb45dd46f6`.
- Final enhanced APK size: `575794075` bytes.
- Signature: Android Debug.
- Release build signing: NOT AVAILABLE.
- CI/CD workflows: NOT CONFIRMED by this documentation update.

## 22. Limitations and Known Issues

- Upper-body tops only.
- Manual person and garment selection.
- Manual binary-mask painting.
- Kaggle quota, login, account verification, Internet, and GPU availability are
  externally controlled.
- The workflow is not an automatic app/Kaggle API integration.
- Lower-body garments and dresses are outside the Try-On implementation.
- Android launch is partially verified on one physical Android 13 device;
  notification delivery and import/save/reopen/persistence remain unverified.
- The browser bridge cannot persist the output to Windows.
- No real-person acceptance test is claimed.
- Production signing and distribution have not been completed.

## Project Book Readiness and Evidence Gaps

| Chapter | Readiness | Available evidence | Missing evidence | Claims that must not be made |
|---|---|---|---|---|
| Introduction and problem statement | NEEDS_MORE_REPOSITORY_EVIDENCE | Repository scope and feature inventory | User survey, interview, measured problem baseline | Do not invent a target population, survey findings, or quantified need |
| Requirements and use cases | READY_WITH_LIMITATIONS | Routes, screens, models, migrations | Formal signed requirements/use-case traceability | Do not claim requirements were elicited or approved if no artifact exists |
| System architecture | READY_WITH_LIMITATIONS | Main, router, providers, repositories, Supabase migrations | Deployed production topology and runtime diagram | Do not claim a live production topology |
| Flutter implementation | READY_WITH_LIMITATIONS | Dart source and test inventory | Full UI/device journey and notification delivery | Do not claim the latest APK was used as a complete end-to-end acceptance run |
| Database and backend | READY_WITH_LIMITATIONS | Four SQL migrations and Edge Functions | Live production schema snapshot and RLS execution evidence | Do not claim live RLS was verified |
| AI/ML architecture | READY_WITH_LIMITATIONS | TFLite, recommender, CatVTON/worker sources | Independent model evaluation and latest external runtime logs | Do not claim all models are production-verified |
| Clothing classifier | READY_WITH_LIMITATIONS | Artifact, labels, preprocessing code, historical report | Exact holdout provenance and rerun | Do not promote historical accuracy as a current verified metric |
| Outfit recommendation engine | READY | Rule implementation and scoring thresholds | Human/automated recommendation evaluation | Do not describe the engine as a trained ML model |
| Virtual Try-On | READY_WITH_LIMITATIONS | Manual app workflow, notebook, supplied execution snapshot | Raw Kaggle log/PNG and latest Android persistence | Do not claim latest APK import/save/reopen or automatic app-to-Kaggle execution |
| Dataset and licensing | NEEDS_MORE_REPOSITORY_EVIDENCE | Validation report and notebook/license references | Dataset source/license/splits and package license texts | Do not declare data or dependencies legally cleared |
| Testing and evaluation | READY_WITH_LIMITATIONS | Test files and supplied latest counts | Preserved command transcripts and latest device tests | Do not equate unit tests with full user-journey success |
| Security and privacy | READY_WITH_LIMITATIONS | RLS/storage migrations and privacy boundaries | Live staging RLS, secret-risk scan, penetration test | Do not claim production security was validated |
| Deployment and release | BLOCKED | Debug APK build/sig evidence | Production signing, store/configuration, device runtime | Do not describe the APK as production-ready |

## 23. Technical Risks

| Risk | Severity | Evidence | Mitigation |
|---|---|---|---|
| Debug-signed APK mistaken for production release | HIGH | Build evidence | Require production signing and release acceptance |
| Mobile import/save/reopen not latest-APK verified | HIGH | Launch observed, UI journey not completed | Complete isolated Android runtime test |
| Manual Kaggle quota/GPU failure | MEDIUM | Notebook describes external quota | Fail closed and preserve clear manual instructions |
| CatVTON licensing restricts commercial use | HIGH | Notebook license statements | Obtain/record legal review |
| Private medical or personal photos uploaded to Kaggle | HIGH | Workflow explicitly transfers after user upload | Consent, private Dataset/notebook, deletion guidance |
| Remote Try-On worker not staging verified | HIGH | Migration and worker code exist | Staging acceptance and RLS tests |
| Clothing classifier metrics historical | MEDIUM | validation report exists | Rerun exact holdout |

## 24. Reproducibility Instructions

1. Run `cd dolabi_app`.
2. Run `flutter analyze --no-pub`.
3. Run `flutter test --no-pub`.
4. Run Python tests from `dolabi_app/backend/catvton_worker`:
   `python -m pytest -q`.
5. Build testing APK:
   `flutter build apk --debug --no-pub`.
6. Open the pinned CatVTON notebook asset:
   `dolabi_app/ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`.
7. Use a private Kaggle Dataset and manually supply the app-created ZIP.
8. Select free Tesla T4 when quota allows.
9. Run cells sequentially and inspect the binary mask before inference.
10. Download and independently hash `catvton_result.png`.
11. Import and save it through a safely isolated Android build only after
    appropriate authorization.

## 25. Evidence and Traceability Index

| Claim | Evidence |
|---|---|
| 2026-11-29 CatVTON pass, 115.0 seconds | `DOLABI_CATVTON_E2E_EXECUTION_REPORT.md` latest snapshot; `FREE_KAGGLE_TRYON_GUIDE.md` validation status |
| 2026-11-29 output SHA-256 | Supplied latest execution evidence; raw repository output artifact not found |
| 2026-11-29 APK metrics | Executed build 2026-11-29; APK artifact and signature verification |
| Latest test counts | Executed 2026-11-29 Flutter/Python commands |
| CatVTON model pins | `dolabi_app/ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb` config/pin cells |
| Manual Try-On workflow | `try_on_screen.dart`, `try_on_mask_editor.dart`, `manual_try_on_workflow.dart` |
| Supabase schema and RLS | SQL migrations under `dolabi_app/supabase/migrations/` |
| TFLite validation | `dolabi_app/assets/models/validation-report.json` |
| TFLite runtime integration | `dolabi_app/lib/core/services/clothing_classifier_io.dart` |

## 26. Verified Metrics Register

| Metric | Value | Unit | Component | Environment | Date | Evidence path | Evidence type | Status |
|---|---:|---|---|---|---|---|---|---|
| CatVTON inference duration | 115.0 | seconds | Kaggle Tesla T4 GPU 0, FP16 | Latest execution snapshot/report | 2026-11-29 | Supplied execution evidence | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Completed inference steps | 50/50 | steps | CatVTON, Kaggle | Latest execution snapshot/report | 2026-11-29 | Supplied execution evidence | USER_SUPPLIED_EXECUTION_EVIDENCE |
| CatVTON resolution | 768 x 1024 | pixels | CatVTON | Latest execution snapshot/report | 2026-11-29 | Supplied execution evidence | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Guidance scale | 2.5 | scale | CatVTON | Latest execution snapshot/report | 2026-11-29 | Supplied execution evidence | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Seed | 2026 | integer | CatVTON | Latest execution snapshot/report | 2026-11-29 | Supplied execution evidence | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Peak allocated VRAM | 4.89 | GiB | Tesla T4 | Latest execution snapshot/report | 2026-11-29 | Supplied execution evidence | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Peak reserved VRAM | 5.84 | GiB | Tesla T4 | Latest execution snapshot/report | 2026-11-29 | Supplied execution evidence | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Synthetic person SHA-256 | `42cb854c1fa3c1063d5794eaec16d678f682eba4de87578c3356c2700ee82495` | SHA-256 | Synthetic Kaggle input | Latest execution snapshot/report | 2026-11-29 | Supplied execution evidence | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Output SHA-256 | `fefc40150c70c48722f569a8a83a2c6cf2883dd15360184ceb75a9606cdf87da` | SHA-256 | CatVTON Kaggle output | Latest execution snapshot/report | 2026-11-29 | Supplied execution evidence | USER_SUPPLIED_EXECUTION_EVIDENCE |
| White mask area | 31.77 | percent | Synthetic binary mask | Latest execution snapshot/report | 2026-11-29 | Supplied execution evidence | USER_SUPPLIED_EXECUTION_EVIDENCE |
| Mask bounds | `(102,324,615,1021)` | pixels | Synthetic binary mask | Latest execution snapshot/report | 2026-11-29 | Supplied execution evidence | USER_SUPPLIED_EXECUTION_EVIDENCE |
| APK size | 575794075 | bytes | Debug APK | Local build | 2026-11-29 | `dolabi_app/build/app/outputs/flutter-apk/app-debug.apk` | Executed build and file hash | VERIFIED_CURRENT |
| APK SHA-256 | `8f14471af297a2b74f0ff891911ab97e7e3ecb44401e7bff8b00d8fb45dd46f6` | SHA-256 | Debug APK | Local build | 2026-11-29 | `dolabi_app/build/app/outputs/flutter-apk/app-debug.apk` | Executed build and file hash | VERIFIED_CURRENT |
| Flutter tests passed | 143 | tests | Flutter test suite | Local Flutter environment | 2026-11-29 | `flutter test --no-pub` tool output | Executed command | VERIFIED_CURRENT |
| Flutter tests skipped | 1 | tests | Flutter test suite | Local Flutter environment | 2026-11-29 | `flutter test --no-pub` tool output | Executed command | VERIFIED_CURRENT |
| Python worker tests passed | 27 | tests | CatVTON worker pytest | Local Python environment | 2026-11-29 | `python -m pytest -q` tool output | Executed command | VERIFIED_CURRENT |
| TFLite validation accuracy | 0.8475073313782991 | fraction | Clothing classifier | Repository validation report | Historical | `dolabi_app/assets/models/validation-report.json` | Historical report | REPORTED_HISTORICAL |
| TFLite validation images | 341 | images | Clothing classifier | Repository validation report | Historical | `dolabi_app/assets/models/validation-report.json` | Historical report | REPORTED_HISTORICAL |

## 27. Historical Evidence and Conflicting Evidence Register

| Date/snapshot | Evidence | Classification |
|---|---|---|
| 2026-11-29 | Genuine CatVTON inference reported as passing, 115.0 seconds, output SHA-256 `fefc40150c...`; synthetic input; APK debug build | USER_SUPPLIED_EXECUTION_EVIDENCE |
| 2026-11-22 | Current Kaggle kernel blocked by reCAPTCHA/Jupyter connection failure; no fresh inference/import | BLOCKED |
| Earlier historical run | CatVTON inference approximately 142.78 seconds; peak 6.49 GiB; earlier output SHA-256 `C3DFF110...`; earlier emulator import/save/reopen | VERIFIED_HISTORICAL |
| Earlier APK run | Debug APK hashes and emulator-5556 persistence evidence | VERIFIED_HISTORICAL |
| Remote worker VAE pin vs Kaggle notebook pin | Remote `backend/catvton_worker/app/inference/artifacts.py` pins VAE revision `c01e0282cf0708e7fdecf07fb5f9089f5bc61c79`; the Kaggle notebook pins VAE `31f26fdeee1355a5c34592e401dd41e45d25a493` | NOT_AVAILABLE — conflict not resolved; notebook pin is source-of-truth for 2026-11-29 manual Kaggle execution |

The 2026-11-29, 2026-11-22, earlier historical inference, and earlier mobile
snapshots are different dates and environments. They must not be combined or
interpreted as a single uninterrupted acceptance run.

The 2026-11-29 output SHA-256, the earlier 709134-byte output
`C3DFF110...`, and the APK hash `417e37b...` are distinct artifacts and must
not be silently reconciled.

No raw 2026-11-29 Kaggle output log or PNG file was found in this repository
at the time of documentation. The execution results are therefore recorded as
supplied execution evidence, not independently reproduced by this audit.

## 28. Glossary

- **VERIFIED_CURRENT:** Supported by a current command/artifact/evidence
  snapshot and preserved in this document.
- **USER_SUPPLIED_EXECUTION_EVIDENCE:** The result was supplied by the user or
  supplied execution snapshot but the raw log/output is not independently
  archived or inspectable in the repository.
- **VERIFIED_HISTORICAL:** Supported by a previous execution report but not
  revalidated during this documentation update.
- **REPORTED_HISTORICAL:** A historical metric appears in a report or JSON
  file but was not reproduced or independently revalidated.
- **IMPLEMENTED_NOT_RUNTIME_VERIFIED:** Source code exists, but the complete
  user journey was not executed in the latest evidence.
- **BLOCKED:** A safe verification cannot proceed because a prerequisite,
  service, or device is unavailable.
- **NOT_TESTED:** No applicable validation evidence exists.
- **NOT_AVAILABLE:** Required source, artifact, or report could not be found.
- **TFLite:** TensorFlow Lite on-device inference format.
- **RLS:** Supabase/PostgreSQL Row Level Security.
- **CatVTON:** Virtual try-on diffusion model used by the manual Kaggle workflow.

## 29. Appendices

### A. Primary evidence files

- `FREE_KAGGLE_TRYON_GUIDE.md`
- `DOLABI_CATVTON_E2E_EXECUTION_REPORT.md`
- `dolabi_app/docs/finalization/DOLABI_CATVTON_E2E_EXECUTION_REPORT.md`
- `dolabi_app/ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`
- `dolabi_app/assets/models/validation-report.json`
- `dolabi_app/supabase/migrations/`
- `dolabi_app/lib/features/try_on/presentation/try_on_screen.dart`
- `dolabi_app/lib/features/try_on/presentation/try_on_mask_editor.dart`
- `dolabi_app/lib/core/services/manual_try_on_workflow.dart`

### B. Audit exclusions

This update did not modify application source code or artifacts, rerun
Kaggle inference, rerun Flutter/Python tests, rebuild the APK, or claim latest
Android runtime verification. It only documents repository evidence and the
supplied latest execution snapshot.

### C. Final documentation quality audit

- Latest 2026-11-29 CatVTON metrics are classified as
  `USER_SUPPLIED_EXECUTION_EVIDENCE` unless an inspectable raw artifact exists.
- Historical inference, APK, mobile, and TFLite evidence is not relabeled as
  current evidence.
- Database statements are limited to columns and objects found in the three
  migration files.
- License statements distinguish notebook references from independently
  inspected licenses.
- No source code or artifact was modified during this refinement.
- Release status remains `NO-GO FOR PRODUCTION DISTRIBUTION`.
