# Changelog

## 2026-11-30

### Repository structure and AI data

- Made `application/dolabi_app/` the authoritative Flutter application.
- Organized canonical virtual try-on notebooks and classification data under
  `ai/`, and moved recommendation review data under `ai/datasets/`.
- Consolidated root-level project reports into `docs/`.
- Excluded local backups, account-level evidence, and private try-on images
  from Git publication.

## 2026-11-29

### Smart wardrobe enhancement

- Added persistent laundry lifecycle fields and SQLite/Supabase migration support.
- Added 24-hour laundry notifications, mark-clean actions, expired-time UI,
  and restart reconciliation.
- Centralized unavailable-item eligibility across recommender and outfit paths.
- Added occasion/location/environment recommendation context.
- Added regression tests for laundry transitions and recommendation eligibility.
- Updated Arabic and English strings and generated localization files.

### Repository cleanup and validation

- Added a root README and repository documentation entry points.
- Moved the ambiguous root `New folder` into
  `research/catvton/2026-11-29-results/`.
- Moved the ambiguous root `scr` Android QA evidence directory into
  `docs/evidence/android-qa/scr/`.
- Removed only reproducible temporary caches:
  `.pytest_cache`, `dolabi_app/.pytest_cache`, `dolabi_app/.run-tmp`,
  `dolabi_app/.validation-tmp`, and `dolabi_app/.dart_tool`.
- Preserved `.venv`, `build/`, APK artifacts, notebooks, datasets, model files,
  benchmark outputs, masks, screenshots, and existing evidence directories.
- Applied Dart formatting to eight files where `dart format` reported changes.
- Re-ran dependency resolution, Flutter analysis, Flutter tests, Python worker
  tests, and a debug APK build.

### Release status

Android runtime/import/save/reopen verification remains blocked because no ADB
device is attached. The project remains
`NO-GO FOR PRODUCTION DISTRIBUTION`.
