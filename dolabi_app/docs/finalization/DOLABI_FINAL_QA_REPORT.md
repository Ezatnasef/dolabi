# Dolabi Final QA Report

**Generated:** 2026-11-22  
**Overall verdict:** BLOCKED — local automated checks pass, but the latest APK runtime, genuine CatVTON inference, and end-to-end import/persistence remain unverified.

## Results

| Area | Status | Evidence |
|---|---|---|
| Clothing-classifier color regression | PASS | RGB-to-opaque-ARGB conversion added to Android and Web classifier paths, with focused regression tests. |
| Flutter analysis | PASS | `flutter analyze`: no issues. |
| Flutter tests | PASS | 133 passed, 1 skipped; exit code 0. |
| Python worker tests | PASS | 22 passed; exit code 0. |
| Android debug build | PASS | 575,752,853-byte APK; SHA-256 `ABDE0BFE88202CEA0B7923A46F7FDAB9C77B5D40299E890A3166A42B89F4CBA5`. |
| Web build | PASS WITH WARNINGS | `flutter build web` exit code 0, 964.7 seconds. Wasm dry-run reports unsupported `dart:ffi` usage in `tflite_flutter`; normal Web output was built. |
| Latest APK install/update | BLOCKED | `adb install -r` did not complete after more than five minutes. The test emulator's Android package/runtime services were unresponsive. |
| Latest APK startup and UI | NOT TESTED | No verified launch of the latest APK and no fresh screenshot. Earlier screenshots are from prior builds. |
| Pixel installation/data | PASS — PRESERVED | No commands modified or uninstalled `emulator-5554`; it remained connected. |
| Clean AVD availability | BLOCKED | The API 35 test AVD was shut down without wiping data. Its cold restart failed because Windows denied execution of `F:\Android\Sdk\emulator\qemu\windows-x86_64\qemu-system-x86_64.exe`. |
| Arabic/English and core screen interactions | PARTIAL, PRIOR BUILD | Prior API 35 screenshots exist for both auth languages, guest home, closet, and Try-On. They do not verify the latest APK. |
| Fresh Kaggle GPU verification | NOT TESTED | Notebook kernel remains unavailable. |
| CatVTON VAE | PASS, PRIOR CHECK | Approved VAE revision `31f26fdeee1355a5c34592e401dd41e45d25a493` was previously downloaded/integrity-checked and loaded as `AutoencoderKL`; not rechecked in the current inaccessible session. |
| CatVTON full pipeline and inference | BLOCKED | Earlier pipeline load failed in the safety checker with the `smart_apply(..., is_custom_code)` TypeError. No new inference ran. |
| Output visual validation and hash | NOT TESTED | No fresh CatVTON PNG was generated. |
| Dolabi import/save/reopen | BLOCKED | No real inference output was available. |
| Production Supabase/data safety | PASS | No production Supabase settings, schema, credentials, or user data were changed. |

## Build artifact

- Debug APK: [app-debug.apk](../../build/app/outputs/flutter-apk/app-debug.apk)
- Size: 575,752,853 bytes
- SHA-256: `ABDE0BFE88202CEA0B7923A46F7FDAB9C77B5D40299E890A3166A42B89F4CBA5`
- Release signing was not attempted; no signing credentials were changed.

## Evidence

- Current CatVTON execution status and revisions: [DOLABI_CATVTON_E2E_EXECUTION_REPORT.md](./DOLABI_CATVTON_E2E_EXECUTION_REPORT.md)
- Earlier emulator screenshots and logs: `evidence/`
- Previous color-picker ANR records: `evidence/dolabi-clean-avd-color-picker-anr-2026-11-22-logcat.txt` and `evidence/dolabi-clean-avd-color-picker-anr-2026-11-22-dropbox.txt`

## Acceptance verdict

**Not complete.** Automated local checks and build artifacts are verified. The latest APK could not be installed/launched on the isolated emulator; the Kaggle session is blocked by reCAPTCHA/Jupyter startup; real inference and the output import/save/reopen path therefore remain unverified. Do not advertise the complete app or CatVTON workflow as PASS.
