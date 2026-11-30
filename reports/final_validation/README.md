# Final Validation Evidence

Executed 2026-11-29.

## Commands

- `flutter analyze --no-pub`
  - Exit 0.
  - No issues.
- `flutter test --no-pub`
  - Exit 0.
  - 143 passed.
  - 1 skipped.
- `python -m pytest -q`
  - Run in `dolabi_app/backend/catvton_worker`.
  - Exit 0.
  - 27 passed.
- `flutter build apk --debug --no-pub`
  - Exit 0.
- `adb -s 4634bcbf install -r -d <apk>`
  - Success.
- `adb -s 4634bcbf shell monkey -p com.dolabi.app -c android.intent.category.LAUNCHER 1`
  - MainActivity became visible/resumed.

## APK

- Size: 575794075 bytes.
- SHA-256: `8f14471af297a2b74f0ff891911ab97e7e3ecb44401e7bff8b00d8fb45dd46f6`.
- Signature: Android Debug; APK v2 verification passed.

## Limitations

- Android UI journey, notification delivery, save/reopen, and persistence were
  not fully interacted with.
- Supabase live staging was not tested.
- Kaggle inference was not rerun.
