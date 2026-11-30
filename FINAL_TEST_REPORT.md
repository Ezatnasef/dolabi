# Final Test Report

## Executed commands

| Command | Exit code | Result |
|---|---:|---|
| `flutter analyze --no-pub` | 0 | PASS, no issues |
| `flutter test --no-pub` | 0 | PASS, 143 passed, 1 skipped |
| `python -m pytest -q` in `dolabi_app/backend/catvton_worker` | 0 | PASS, 27 passed |
| `flutter build apk --debug --no-pub` | 0 | PASS |
| Physical Android launch via `adb` | 0 | PARTIAL PASS: process/MainActivity resumed on Android 13; UI journey not verified |

## Focused implementation tests

The laundry/recommender focused suite passed 19 tests.

## Not executed

- Android full UI journey.
- Android notification delivery.
- Android laundry persistence/restart.
- Supabase live staging.
- Kaggle inference rerun.

## APK verification

- V2 signature verified.
- Size: 575794075 bytes.
- SHA-256: `8f14471af297a2b74f0ff891911ab97e7e3ecb44401e7bff8b00d8fb45dd46f6`.
- Package: `com.dolabi.app`.
- Physical launch was observed on Android 13, model 2201117TG.
