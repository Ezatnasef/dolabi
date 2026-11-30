# Dolabi Finalization Baseline

Generated: 2026-11-14  
Scope: `dolabi_app` and its Android, Web, Supabase, model, and Kaggle assets.  
No production service was contacted and no user data was used.

## Repository structure

The workspace root is `F:\Projects\Dolabi`; the Flutter application root is
`dolabi_app`. The workspace root has no Git metadata, so a repository-wide
history or clean/dirty diff cannot be verified. The app contains:

- `lib/`: Flutter UI, Riverpod providers, routing, services, data, and
  localization.
- `test/`: 25 Dart test files under `unit/` and `widget/`.
- `android/`, `ios/`, and `web/`: platform configuration and entry points.
- `supabase/migrations/` and `supabase/functions/`: schema/RLS migrations and
  Edge Functions.
- `assets/models/`: shipped TFLite model and evaluation metadata.
- `ml/`: classifier research, datasets/experiments, and both CatVTON and
  historical IDM-VTON Kaggle notebooks. This directory also contains large
  local research environments and caches; those are not release assets.
- `docs/` and root Markdown files: project, AI, privacy, and Try-On guidance.

## Architecture observed

- Flutter 3.47.9 / Dart 3.13.7; Riverpod and GoRouter.
- Native local data uses SQLite; separate database files are selected for the
  guest scope and each authenticated UUID. Web uses an in-memory repository.
- Supabase Auth and a `SupabaseWardrobeRepository` provide remote profile,
  wardrobe, outfit, plan, and private Storage operations.
- Recommendation history and reminders use account-specific identifiers.
- TFLite is packaged for on-device clothing classification.
- CatVTON is a manual user-controlled Kaggle workflow; no hosted inference is
  configured. The legacy `virtual-try-on` Edge Function returns HTTP 410.

## Baseline checks actually executed

| Check | Status | Evidence |
|---|---|---|
| Full-root analyzer (`flutter analyze --no-pub`) | BLOCKED | Command made no visible progress and was stopped; no result is claimed. |
| Flutter source/test analyzer | PASS | `cd F:\Projects\Dolabi\dolabi_app; flutter analyze --no-pub lib test` — exit 0, no issues, 55.3 seconds. |
| Flutter tests | PASS | `cd F:\Projects\Dolabi\dolabi_app; flutter test --no-pub --concurrency=1` — exit 0, 124 tests passed. |
| Debug APK build | PASS | `flutter build apk --debug --no-pub` completed under JDK 20 and a temporary 2 GiB Gradle heap. APK integrity and v2 signature checks passed; see [Android report](./ANDROID_RELEASE_REPORT.md) for a native-library warning. |
| Release APK/AAB | NOT TESTED | Not started in this baseline. |
| Supabase live checks | NOT TESTED | No staging account or live request was made. |
| Android device/emulator | BLOCKED | `adb devices -l` returned no devices. |
| CatVTON notebook syntax | PASS | JSON parsed and all 9 Python code cells compiled. No model or image was processed. |

Historical reports are treated as dated supporting evidence, not as fresh
results. The most relevant are:

- `DOLABI_RELEASE_EVIDENCE_2026/08_FINAL_REPORTS/ACCOUNT_DELETION_AND_FINAL_VALIDATION_20261113.md`
- `dolabi_app/CATVTON_ZERO_COST_TEST_REPORT.md`
- `DOLABI_RELEASE_EVIDENCE_2026/20261114_163721_KAGGLE_RECOVERY/RECOVERY_REPORT.md`

## Existing configuration and integration state

- Android application ID: `com.dolabi.app`; version `1.0.0+1`; minimum SDK 24,
  compile SDK 37, target SDK 36 (project Flutter defaults).
- Release signing is conditional on all four `DOLABI_UPLOAD_*` environment
  values. None were present during this audit. No owner signing key was
  supplied or modified.
- The temporary Flutter JDK/Gradle heap settings used for the successful debug
  build were restored to JDK 17 and the original 8 GiB heap afterward.
- Android Gradle wrapper is 8.14.0, Android Gradle Plugin 8.11.1, and Kotlin
  Gradle Plugin 2.2.20. Flutter printed upcoming compatibility warnings for
  these versions during the debug build attempt.
- Supabase migrations define user-scoped tables and a private
  `wardrobe-media` bucket. Deployment and effective live policies are unknown.
- Account deletion has local UI/service code and a `delete-account` Edge
  Function, but function deployment and remote completion are unverified.
- Kaggle was previously blocked before its editor loaded; no GPU preflight,
  downloads, or inference occurred.
- The shipped TFLite artifact is 1,112,936 bytes; its SHA-256 is
  `9F7463FF991CC8FD88CF6B5583E06518BBFABC437C7241B0031E1B0B79C887B1`.

## Existing limitations

1. Supabase auth, RLS, Storage, sync, and deletion are not live-verified.
2. There is no durable sync outbox/retry mechanism in the inspected repository.
3. There is no confirmed public account-deletion request URL.
4. No owner release signing configuration or connected runtime device exists.
5. Classifier on-device performance and CatVTON real inference are unverified.
6. This workspace has no Git metadata; the full historical set of modified
   files cannot be reconstructed.

## Changes made during this finalization

No application source, data, credentials, migrations, or model files were
changed. `README.md` was corrected to describe the disabled paid inference path,
manual CatVTON status, and distinction between prior and direct TFLite metrics.
The 12 reports in this folder are the other deliverables.
