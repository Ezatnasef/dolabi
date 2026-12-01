# Dolabi Test Coverage Report

## Executed results

| Command/check | Result |
|---|---|
| `flutter analyze --no-pub lib test` | PASS, no issues. Full-root analyze is not claimed. |
| `flutter test --no-pub --concurrency=1` | PASS, **160 passed, 1 skipped**. |
| Focused recommendation/weather/history/export Flutter selection | PASS, **70 passed**. |
| `python -m pytest -q ml/test_recommendation_review_evaluation.py ml/test_recommendation_evaluation.py` | PASS, **10 passed**; pytest-asyncio emitted a configuration deprecation warning. |
| `python -m pytest -q tests` in `backend/catvton_worker` | PASS, **27 passed**. |
| `python -m unittest discover -s tests -q` in `backend/catvton_worker` | PASS, **22 tests**. |
| Shipped TFLite fixed validation set | PASS, **289/341 = 84.75%**. |
| Debug APK / release APK / release AAB | Build commands passed; debug is debug-signed, release outputs unsigned. No installs. |

The Flutter tree has 32 Dart test files: 21 in `test/unit`, 10 in
`test/widget`, and one at the `test` root. `integration_test/` exists but
contains no test files; it was preserved. No Android integration, Appium,
UiAutomator2, Maestro, or device test was run.

## Coverage reviewed

| Feature | Automated evidence | Not established by these tests |
|---|---|---|
| Authentication / local mode | Auth widgets/services and guest/account SQLite separation | Live Supabase auth, test email delivery, Android account switching |
| Wardrobe CRUD | Repository/SQLite and closet widgets | Full manual device CRUD, remote sync reliability |
| Search / filters / sort / favorites | Covered in feature/unit/widget tests to varying depth | Exhaustive end-to-end search matrix |
| Images / classifier | Local image and model service tests; fixed-set TFLite evaluation | Device camera/gallery permission and on-device latency/memory |
| Outfit Builder / saved outfits | Builder and repository tests | Physical-device gestures/accessibility |
| Recommendation engine | 70 focused tests for rules, history, scoring, eligibility, weather, export | Human relevance, live data quality, production path integration of experimental pipeline |
| Laundry / Planner / wear tracking | Lifecycle, planning, and impression/history unit/widget coverage | Android notification delivery, restart scheduling, physical calendar workflow |
| Profile / localization / themes | English LTR, Arabic RTL, phone-sized profile layout, light and dark profile widgets | Full-screen localization/overflow sweep and device visual review |
| Supabase / Storage / deletion | Static migration review and isolated local tests | Live RLS, Storage ownership, remote deletion, conflict/retry behavior |
| CatVTON | Worker pytest/unittest with generated fixtures; Flutter manual-result flow tests | Clean Docker build, GPU inference, external Kaggle/API E2E |

## UI and localization

The profile widget tests now assert English LTR and Arabic RTL directionality
on actual localized profile text, and render the profile under the app's light
and dark `AppTheme` at 360x800 logical pixels without layout exceptions. An
existing test checks Arabic labels. The ARB files previously passed a
343-key parity check. These tests are not a visual/device sweep of every
screen, do not prove all long translations fit, and do not test all loading,
empty, error, and success states across the application.

## Failures and skips

- The first audit run exposed a strong-wind recommendation test failure. The
  production layering condition was corrected narrowly, and the focused
  recommendation tests now pass.
- The final full Flutter run had one skipped test; the runner reported all
  tests passed. No claim is made that the skipped test exercised a live
  external service.
- One Python test invocation initially used a nonexistent filename and ran no
  tests; it was corrected to the actual test files, which then passed 10/10.
- `pytest-asyncio` reports that `asyncio_default_fixture_loop_scope` is unset;
  no unrelated configuration change was made.

## Reproduction

Run Flutter commands from `dolabi_app/`:

```powershell
flutter analyze --no-pub lib test
flutter test --no-pub --concurrency=1
flutter test --no-pub --concurrency=1 test\unit\recommender_test.dart test\unit\recommendation_history_test.dart test\unit\outfit_candidate_generator_test.dart test\unit\outfit_compatibility_scorer_test.dart test\unit\outfit_ranking_eligibility_policy_test.dart test\unit\weather_service_test.dart test\unit\recommendation_human_review_export_test.dart
```

For worker Python tests, follow the commands in
[worker README](./dolabi_app/backend/catvton_worker/README.md).
