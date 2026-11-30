# Dolabi (دولابي)

Dolabi is a bilingual smart-wardrobe application built with Flutter. It
supports wardrobe management, outfit planning, local clothing classification,
Supabase accounts and synchronization, weather-aware recommendations, and
manual CatVTON virtual try-on. A remote CatVTON job/worker integration is
present as disabled scaffolding; it is not production-verified.

## Current status

### Completed

- Arabic and English UI with RTL support.
- Light and dark themes.
- Supabase email/password registration, sign-in, and password reset.
- Local SQLite storage on mobile and an in-memory repository on Web.
- Wardrobe item creation, editing, deletion, search, filters, sorting, grid/list
  views, favorites, laundry status, bulk actions, and photo previews.
- Outfit suggestions, outfit builder, saved outfits, wear tracking, planner
  calendar, reminders, laundry rotation, statistics, and profile settings.
- Phase 2 explainable stylist rules for university, business, wedding, and
  existing occasions, including weather-aware style signals.
- Supabase synchronization for:
  - wardrobe items and metadata;
  - favorites, laundry status, wear counts, and dates;
  - outfits, outfit-item links, and planned outfits;
  - profile data and profile photos;
  - private `wardrobe-media` Storage files with signed URLs.
- Account-scoped local SQLite databases and recommendation history.
- Row-level security policies defined in Supabase migrations; live policy
  deployment and two-account isolation still require staging verification.
- On-device TFLite clothing classifier for six labels:
  `tops`, `bottoms`, `dresses`, `outerwear`, `shoes`, and `accessories`.
- Direct exported-TFLite evaluation: **84.75%** (`289/341` fixed validation
  images). Earlier **87.68%** figures are not the direct exported-artifact
  result and should not be used as its accuracy.
- Web image handling using image bytes and platform-specific photo previews.
- A manual, user-initiated CatVTON workflow using a pinned Kaggle notebook.
  The remote CatVTON job and worker code is present but its feature flag is
  off by default. The paid Replicate path is disabled.

### Still requires final verification

- Supabase staging verification for auth, deployed RLS, storage, sync, and
  account deletion.
- Local Supabase migration/RLS and Edge Function tests; the tests are prepared
  but were not run because the Supabase CLI, PostgreSQL, and Deno are absent.
- CatVTON manual Kaggle inference: a 2026-11-29 synthetic test result was
  supplied as execution evidence, but raw PNG/log artifacts are not archived
  in this repository, so it is not independently reproduced here. Latest APK
  result import/save/reopen remains unverified. No personal images are uploaded
  automatically, and Kaggle requires an explicit user-controlled transfer.
- Clean worker-container dependency resolution and GPU inference. The current
  worker package list is not a complete transitive lock.
- Android device/emulator runtime testing and owner-controlled release signing.
- iPhone testing currently uses the Flutter Web preview; a native iOS build
  requires macOS and Xcode.
- Public account-deletion request URL, privacy review, and store preparation.

## Requirements

- Flutter 3.47.9 or a compatible stable Flutter SDK.
- Dart 3.13.7 or a compatible SDK.
- Android Studio and an Android SDK for Android builds.
- macOS and Xcode for native iOS builds.
- A Supabase project for accounts and synchronization.

The Android application ID and iOS bundle ID are `com.dolabi.app`.

## Local setup

Install dependencies:

```powershell
flutter pub get
```

Create the local Supabase configuration:

```powershell
Copy-Item supabase.env.example.json supabase.env.json
```

Fill `supabase.env.json` with the Supabase project URL and publishable key.
This file is ignored and must not contain a `service_role` key.

Apply the migration
[`supabase/migrations/20261105173000_wardrobe_sync.sql`](supabase/migrations/20261105173000_wardrobe_sync.sql)
to the Supabase project. It creates the profile, wardrobe, outfit, planner,
RLS, and private Storage configuration.

Run checks:

```powershell
flutter analyze
flutter test
```

## Run the application

Desktop/browser preview:

```powershell
flutter run -d chrome --dart-define-from-file=supabase.env.json
```

Web preview on the local network:

```powershell
flutter run -d web-server `
  --web-hostname 0.0.0.0 `
  --web-port 7358 `
  --dart-define-from-file=supabase.env.json
```

Open `http://127.0.0.1:7358` on the computer. To test from an iPhone on the
same Wi-Fi, find the computer IPv4 address with `ipconfig` and open:

```text
http://<computer-ip>:7358
```

Example:

```text
http://192.168.1.16:7358
```

The iPhone and computer must use the same Wi-Fi network. Use `Ctrl+F5` after
restarting the Web server to avoid an old browser bundle.

Android:

```powershell
flutter run -d android --dart-define-from-file=supabase.env.json
```

## Supabase and Manual CatVTON

Supabase migrations and Edge Functions are source configuration only until
verified against an authorized staging project. Do not deploy migrations or
functions to production as part of local development.

The legacy `virtual-try-on` Edge Function is intentionally disabled and returns
HTTP 410. Do not configure a Replicate token or invoke a paid inference path.
The separate `try-on-jobs` Edge Function and Python worker implement remote
CatVTON job scaffolding. The Flutter remote feature flag remains disabled by
default; the backend has not been deployed or verified against a live Supabase
project. Do not enable the flag or deploy without the outstanding security,
storage, deletion, retention, and end-to-end gates.
The current zero-cost candidate is the manually run CatVTON Kaggle notebook:
[`ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`](ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb).
Dolabi does not automatically upload wardrobe or personal photos. A user who
chooses to transfer images to Kaggle must do so manually and review its
third-party data handling. The latest supplied 2026-11-29 CatVTON snapshot
reports successful synthetic inference, but raw output/log evidence is not
archived in this repository and latest APK mobile persistence remains blocked.

## Machine-learning model

The training pipeline is under `ml/`. The shipped model and metadata are:

- `assets/models/dolabi_clothing_classifier.tflite`
- `assets/models/labels.txt`
- `assets/models/metrics.json`

The model has six supported labels. The direct exported-TFLite evaluation
recorded in `assets/models/validation-report.json` is `289/341` (84.75%);
older `0.8768` figures are not the direct exported-artifact result. Automatic
tags are applied only when model confidence is at least `0.65`; manual editing
remains available.

Phase 2 architecture and resource evaluation are documented in
[`docs/PHASE2_AI_EVALUATION_AND_PLAN.md`](docs/PHASE2_AI_EVALUATION_AND_PLAN.md).

Phase 2 Stage 2 now includes local and Supabase-backed recommendation history,
like/dislike feedback, 1–5 star ratings, selected/worn tracking, repetition
limits, and rejection-aware ranking. The database migration is
[`supabase/migrations/20261106210000_recommendation_history.sql`](supabase/migrations/20261106210000_recommendation_history.sql).
FashionCLIP remains a backend benchmark candidate and is not integrated into
production until it demonstrates measurable value over the current recommender.
The standalone benchmark and manifest format are documented in
[`ml/FASHIONCLIP_BENCHMARK.md`](ml/FASHIONCLIP_BENCHMARK.md).

The detached outfit compatibility scorer, bounded candidate generator, and
50% evidence eligibility policy are experimental and are not connected to
production providers or screens. The generator exposes strict eligible
results separately from ineligible diagnostic candidates. When no strict
candidate qualifies, it may expose structurally valid fallback suggestions in
a separate score-less result collection; these are not compatibility-ranked
and must not be presented as confirmed compatible outfits.

Training instructions and dataset licensing information are in
[`ml/README.md`](ml/README.md) and [`ml/DATASET.md`](ml/DATASET.md).

## Architecture

```text
lib/
  core/
    l10n/              Generated Arabic/English localization
    router/            GoRouter routes and navigation
    services/          Auth, classifier, weather, recommendations, try-on
    theme/             Material 3 theme and spacing
  features/
    auth/              Supabase email authentication
    closet/            Wardrobe repository, screens, filters, item editor
    home/              Dashboard and daily recommendations
    outfits/           Suggestions, outfit builder, wear tracking
    planner/           Calendar and planned outfits
    profile/           Profile, settings, backup and restore
    stats/             Wardrobe analytics
    try_on/            Virtual Try-On UI and consent flow
  providers/           Riverpod dependencies
  shared/
    models/            Wardrobe, outfit, planner, and profile models
    widgets/           Reusable UI and platform photo previews
ml/                    Classifier training pipeline and dataset notes
supabase/
  migrations/          Database, RLS, and Storage schema
  functions/            Secure backend functions
backend/catvton_worker/ Isolated CatVTON remote worker (not deployed)
test/                   Unit and widget tests
```

## Validation

Useful local validation commands are:

```powershell
flutter analyze
flutter test
flutter build web --dart-define-from-file=supabase.env.json --no-wasm-dry-run
```

Latest local validation: 129 Flutter tests passed, one existing test was
skipped, `flutter analyze --no-pub lib test` reported no issues, and 22 Python
worker tests passed. The Android debug APK also built successfully; device
runtime remains untested. These checks do not validate Supabase/PostgreSQL RLS,
Edge Functions, Docker, GPU inference, or production readiness. See
[`docs/finalization/FULL_REGRESSION_REPORT.md`](docs/finalization/FULL_REGRESSION_REPORT.md)
and the CatVTON worker README for exact outcomes and remaining limits.

## Privacy and security

- Supabase publishable keys may be used by the client; never ship a
  `service_role` key.
- The legacy `virtual-try-on` Edge Function is disabled; do not configure a
  Replicate token.
- Migrations define user-scoped RLS policies and a private media bucket; live
  deployment and policy enforcement still require staging verification. A
  two-user pgTAP test is available at
  [`supabase/tests/try_on_jobs_rls.test.sql`](supabase/tests/try_on_jobs_rls.test.sql),
  but has not been executed.
- The remote CatVTON feature flag is off by default. If explicitly enabled in a
  controlled test build, consent is required before uploading the temporary
  try-on photo; it is kept separate from the profile photo.
- Worker read grants last five minutes. Supabase's signed-upload API currently
  issues a two-hour upload token; the worker requests it immediately before
  result upload and scopes it to one object with upsert disabled. This remains
  a credential-lifetime limitation, not a five-minute grant.
- A browser `blob:` URL is temporary and is never treated as a permanent
  Supabase Storage path.
- Dolabi never automatically uploads wardrobe photos to Kaggle. Any transfer
  to the manual CatVTON workflow is initiated by the user.

## Remaining release checklist

1. Verify Supabase auth, RLS, Storage, sync, and account deletion on disposable
   staging.
2. Verify classifier and core user journeys on a separate Android device.
3. Configure owner-controlled release signing and build signed APK/AAB.
4. Recover Kaggle access and verify real CatVTON inference using explicitly
   user-supplied test images and legitimate free resources.
5. Publish the account-deletion request resource and complete owner-approved
   privacy, accessibility, and store release checks.
