# Dolabi Final Project Audit

## Executive summary

**Release verdict: NO-GO.** The current local Flutter source and automated test
suite are in good shape, and a weather-related recommendation regression was
fixed with a focused test. The active recommendation path is still the
existing deterministic rule-based engine. A separate candidate generator,
compatibility scorer, and evidence-eligibility policy are tested but are not
connected to the user-facing recommender. There are no human relevance labels,
so no measured evidence justifies switching production ranking.

The final local checks passed: `flutter analyze --no-pub lib test` found no
issues; the full Flutter suite passed **160 tests with 1 skipped**; the
recommendation-focused Flutter selection passed **70 tests**; recommendation
evaluation Python tests passed **10**; CatVTON worker pytest passed **27** and
unittest passed **22**. Both debug and release APK builds and a release AAB
build completed. The debug APK is debug-signed; the release APK and AAB are
**unsigned** because owner upload-signing variables were not supplied. No
artifact was installed or distributed.

No production Supabase, user data, live account, Android device, or paid
inference service was used. Live backend, device, notification delivery,
owner signing, and model inference on Android remain unverified.

## Architecture map

| Area | Production path and key files | Test / verification path | Status and boundary |
|---|---|---|---|
| App bootstrap, state, routes | [main.dart](./dolabi_app/lib/main.dart), [app_providers.dart](./dolabi_app/lib/providers/app_providers.dart); Riverpod and GoRouter | `test/unit`, `test/widget` | Native app scopes local data per guest/account; web uses a separate in-memory repository. |
| Authentication and local mode | `features/auth`, `core/services/auth_service.dart`, `main.dart` account scope | auth and SQLite unit/widget tests | Local isolation tests pass; live auth and account switching need staging/device verification. |
| Wardrobe, search, images, favorites | `features/closet`, `features/closet/data/wardrobe_repository.dart`, `core/services/local_image_storage.dart` | closet, repository, image widget/unit tests | Local CRUD is covered; full search/filter/device image journey was not performed. |
| Recommendations and history | `core/services/outfit_recommender.dart`, `features/outfits/domain/recommendation_rules.dart`, `core/services/recommendation_history_service.dart`, `features/outfits/presentation/outfits_screen.dart` | recommender, history, weather, impression, and export tests | Rule-based engine is active. Experimental scorer/generator/policy remain detached. |
| Outfit builder and saved outfits | `features/outfits` plus wardrobe repository | builder and saved-outfit widget/unit tests | Automated local behavior covered; no device journey. |
| Planner and calendar | `features/planner`, planned-outfit repository methods | planner unit/widget tests | Local coverage exists; reminders and calendar behavior not device-verified. |
| Laundry and reminders | `features/laundry`, `core/services/laundry_lifecycle.dart`, `core/services/reminder_service.dart` | lifecycle/reminder unit/widget tests | Laundry availability feeds recommendations; Android notification delivery is unverified. |
| Profile and statistics | `features/profile`, `features/stats`; settings persisted by repository | profile/statistics widget/unit tests | English/Arabic and profile light/dark widget checks pass; no whole-app visual review. |
| Weather | `core/services/weather_service.dart` (Open-Meteo) and providers | `weather_service_test.dart`, recommender weather tests | Invalid/incomplete response handling is tested; actual network behavior is not a staging test. |
| Classifier | `core/services/clothing_classifier*.dart`, `assets/models/dolabi_clothing_classifier.tflite` | classifier tests and frozen dataset evaluation | Shipped TFLite input float32 `[1,224,224,3]`, output float32 `[1,6]`; labels are tops, bottoms, dresses, outerwear, shoes, accessories. 289/341; Android latency/runtime remain unknown. |
| Virtual Try-On | `features/try_on`, manual import flow, Supabase function/worker scaffolding; notebooks under `ml/virtual_try_on` | worker pytest/unittest and Flutter flow tests | Current CatVTON use is a manual Kaggle workflow; remote production inference is not enabled or verified. |
| Backend and persistence | SQLite repository, `supabase/migrations`, `supabase/functions` | local repository tests and static SQL review | Live RLS, storage, sync, auth, and deletion are unverified. |
| Platform/localization | `android/`, `ios/`, `web/`, generated ARB localization | Flutter tests, ARB key comparison | Builds complete; no device install, accessibility, or full RTL/LTR review. |

Data flow, in brief: app bootstrap selects the guest or authenticated local
repository and settings scope; feature providers read/write through repository
interfaces; authenticated repository operations can also call Supabase.
Recommendation requests use wardrobe items, selected occasion, style/context,
and optional weather, then persist shown/feedback history locally and attempt
account-scoped remote history writes. The shipped classifier runs through the
Flutter TFLite service. Try-On currently requires user-controlled external
Kaggle inference followed by local result import.

## Work completed and bugs fixed

- Fixed strong-wind layering in the active recommender: moderate, non-hot
  strong wind now adds an outerwear slot, while hot strong wind does not.
- Hardened weather parsing to reject negative wind speeds and fractional
  weather codes; added incomplete/invalid response regression tests.
- Added a reproducible human-review CSV exporter and evaluator that compares
  actual output from the active rule engine and the experimental candidate
  generator without changing the production provider.
- Added profile widget checks for LTR English, RTL Arabic, and light/dark
  rendering at a phone-sized viewport.
- Added a pinned pytest development requirement and documented worker test
  setup.

The exporter generated [42 candidate rows across 11 review scenarios](./DOLABI_RECOMMENDATION_HUMAN_REVIEW.csv);
human labels remain blank. No compatibility weights, production ranking
behavior, production model, database schema, credentials, or user data were
changed.

## Validation results

| Check | Result |
|---|---|
| Flutter analyzer | PASS — `flutter analyze --no-pub lib test`, no issues. A full-root analyzer run is not claimed; earlier full-root attempt made no progress and was stopped. |
| Full Flutter tests | PASS — 160 passed, 1 skipped. |
| Recommendation-focused Flutter tests | PASS — 70 passed, including weather, history, candidate generation, scoring, eligibility, and CSV export. |
| Python recommendation evaluation tests | PASS — 10 passed. One attempted command used a nonexistent test filename; rerun with the actual test paths passed. |
| CatVTON worker | PASS — pytest 27 passed; unittest 22 passed. Tests use generated/local fixtures, not a deployed worker or GPU. |
| Shipped TFLite evaluation | PASS — 289/341 = 84.75% on the existing fixed validation set. Dresses: 18/32 = 56.25%. |
| Debug APK | PASS — built, 530,357,005 bytes; APK v2 signature verifies. Not installed. |
| Release APK | BUILD PASS / SIGNING BLOCKED — 93,547,972 bytes; CRC verified; unsigned. |
| Release AAB | BUILD PASS / SIGNING BLOCKED — 87,503,070 bytes; archive valid, no owner signing metadata. |
| Security review | No substantiated exploitable vulnerability found in the bounded static review; live controls and dependency scan remain unverified. |

Flutter emitted upcoming-support warnings for Gradle 8.14.0, Android Gradle
Plugin 8.11.1, and Kotlin 2.2.20. No broad toolchain upgrade was attempted.
The shipped model is 1,112,936 bytes (SHA-256
`9F7463FF991CC8FD88CF6B5583E06518BBFABC437C7241B0031E1B0B79C887B1`) and was
not modified. No on-device latency or memory measurement was performed.

## Required release gates

1. Owner-controlled upload signing and a new version code; verify signatures
   without sharing the key.
2. Authorized Supabase staging project and two disposable accounts to verify
   deployed RLS, Storage, sync, deletion, and recommendation-history isolation.
3. Demonstrate live reconnect/conflict behavior for the implemented SQLite
   native outbox and finalize the staging-proven conflict policy.
4. Physical-device or disposable-emulator checks for authentication, images,
   classifier, recommendations, laundry, planner, notifications, permissions,
   and account switching. No Appium/ADB install workflow was used.
5. Human relevance review before production recommender changes; validate
   model/license/privacy obligations and owner-approved privacy/deletion
   disclosures.

See [recommendation report](./DOLABI_RECOMMENDATION_ENGINE_FINAL_REPORT.md),
[test coverage](./DOLABI_TEST_COVERAGE_REPORT.md),
[security audit](./DOLABI_SECURITY_AUDIT.md),
[release readiness](./DOLABI_RELEASE_READINESS.md), and
[remaining blockers](./DOLABI_REMAINING_BLOCKERS.md).
