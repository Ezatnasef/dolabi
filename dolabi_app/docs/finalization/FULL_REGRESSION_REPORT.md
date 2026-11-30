# Full Regression Report

Generated: 2026-11-14

## Test and analysis outcomes

| Command/check | Status | Result |
|---|---|---|
| `flutter analyze --no-pub` | BLOCKED | Full-root command made no visible progress and was stopped. |
| `flutter analyze --no-pub lib test` | PASS | Exit 0; no issues; 55.3 seconds. |
| `flutter test --no-pub --concurrency=1` | PASS | Exit 0; 124 tests passed; 0 failures reported. |
| CatVTON notebook JSON/Python syntax check | PASS | JSON parsed; all 9 Python code cells compiled. |
| Debug APK build | PASS | `flutter build apk --debug --no-pub` completed; APK ZIP integrity and v2 signature pass. Build logged an `llvm-strip` section-table warning for armeabi-v7a; runtime remains untested. |
| Release APK / AAB builds | NOT TESTED | Owner signing was unavailable; commands were not started. |
| Supabase/backend integration tests | BLOCKED | No authorized staging project. |
| Android runtime / install journey | BLOCKED | No connected device or emulator. |
| Classifier mobile benchmark | NOT TESTED | No Android runtime available. |
| CatVTON actual inference | BLOCKED | Kaggle editor recovery blocker; no kernel, weights, images, or output. |

No tests were added or changed during this audit. No skipped-test count was
separately emitted by the Flutter runner; the runner concluded `All tests
passed!` at `+124`.

## Required user journey matrix

| Journey | Status | Evidence / next verification |
|---|---|---|
| First launch | NOT TESTED | Requires Android device/emulator. |
| Guest mode | PASS | Temporary guest DB is separate and persists after reopen. |
| Registration | BLOCKED | Staging auth and test inbox required. |
| Login | BLOCKED | Staging auth required. |
| Password reset | BLOCKED | Staging auth and test inbox required. |
| Wardrobe CRUD | PASS | SQLite/widget suite passed; current device flow not run. |
| Image handling | NOT TESTED | Historical API 35 evidence only; not repeated. |
| Classification | NOT TESTED | Model packaged; actual Android inference not captured. |
| Outfit recommendation | PASS | Recommendation tests passed; no production logic changed. |
| Outfit saving | PASS | Saved outfit CRUD widget test passed. |
| Wear tracking | PASS | Impression/feedback tests passed; device path not run. |
| Planner | NOT TESTED | No device journey. |
| Reminders | NOT TESTED | No notification delivery test. |
| Laundry | NOT TESTED | No device journey. |
| Favorites | NOT TESTED | No dedicated device scenario. |
| Statistics | NOT TESTED | No runtime scenario. |
| Offline usage | FAIL | No durable outbox/retry; authenticated reads call remote first. |
| Synchronization | BLOCKED | Requires staging and network-failure tests. |
| Account switching | BLOCKED | Local scope unit tests pass; live auth lifecycle not tested. |
| Account deletion | BLOCKED | Local/service tests pass; deployed function and public web resource missing/unverified. |
| Virtual Try-On | BLOCKED | CatVTON inference not executed; paid path disabled. |
| Arabic and English UI | NOT TESTED | Arabic widget test exists; full paired runtime language pass not done. |
| RTL | NOT TESTED | No visual device review. |
| Android install/update | BLOCKED | No device; release signing unavailable. |

## Regressions and modifications — 2026-11-14

No production source, recommendation algorithm, database, model, or
configuration was changed. The README documentation was updated to align with
the current zero-cost manual Try-On workflow and the direct TFLite evaluation.
The root is not a Git repository, so a source-wide before/after diff is
unavailable.

## CatVTON integration validation addendum — 2026-11-15

These are separate, later checks for the CatVTON integration and do not replace
the historical 2026-11-14 results above.

| Command/check | Status | Result |
|---|---|---|
| `flutter gen-l10n` | PASS | Completed using the checked-in `l10n.yaml`. |
| `dart format` on `profile_screen.dart`, `replicate_try_on_service.dart`, `main.dart`, and `app_providers.dart` | PASS | Four files checked; no formatting changes. |
| `flutter analyze --no-pub lib test` | PASS | No issues found. |
| `flutter test --no-pub --concurrency=1` | PASS | 129 passed; one existing test skipped; no failures. |
| `flutter build apk --debug --no-pub` | PASS | Debug APK built. Gradle 8.14.0, AGP 8.11.1, Kotlin 2.2.20 and SDK XML compatibility warnings were emitted; device runtime was not tested. |
| Python `compileall` for worker app/tests | PASS | No syntax errors. |
| Worker `python -m pytest -q` | PASS | 22 passed. |
| Worker `python -m unittest discover` | PASS | 22 passed. |
| English/Arabic ARB key comparison | PASS | 343 keys in each file; no missing keys. |
| Two-user try-on pgTAP suite | NOT RUN | Added at `supabase/tests/try_on_jobs_rls.test.sql`; `psql` and Supabase CLI are unavailable. |
| Delete-account Deno auth tests and Edge type-check | NOT RUN | Deno is unavailable. |
| Docker image build, database/RLS execution, live Storage grants, GPU/T4 inference, VAE comparison, and end-to-end remote flow | BLOCKED | Docker, PostgreSQL/Supabase tools, approved deployment credentials, and GPU host are unavailable. |

No Supabase deployment, paid infrastructure, or real user photos were used.
The remote CatVTON feature flag remains disabled by default; these results do
not establish production readiness.
