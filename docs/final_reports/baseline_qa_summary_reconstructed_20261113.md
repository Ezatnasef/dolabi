# Original API 35 QA Baseline Summary

Generated 2026-11-13 from preserved evidence. No standalone original QA report was present in the prior API 35 evidence directory; this is a summary reconstructed from the preserved logs, screenshots, and emulator configuration, not an original report.

## Environment

- AVD: `Dolabi_API35_SwiftShader_QA_20261112`
- Android 15 / API 35, Google APIs x86_64, SwiftShader
- Two CPU cores and 2048 MB RAM

## Prior Verified Results

- Emulator booted and remained stable during the recorded five-minute observation.
- PNG and JPEG Photo Picker -> UCrop -> crop confirmation -> preview -> save flows completed.
- Saved PNG/JPEG items remained after app restart and local guest resume.
- Image replacement was completed and displayed after save, but the prior QA explicitly had not restarted the app after replacement.
- 100 Flutter tests passed, Flutter analysis was clean, and APK build succeeded.
- The classifier output mismatch was reproduced: model output tensor shape `[1, 6]` versus the prior flat output shape. The fix preserved tensor dimensions during inference and flattened afterward.

## Known Scope Limits

- Prior QA did not verify Supabase authentication, remote sync, or real Virtual Try-On inference.
- Prior QA did not verify replacement-image persistence after a full app restart; that gap was closed by the current Release-candidate test documented in `08_FINAL_REPORTS\ANDROID_RUNTIME_REGRESSION_QA.md`.
- The prior environment recorded some Android/Google service ANRs and intermittent ADB offline events; these were not evidence of repeated Launcher/System UI failure. Current app checks found no Dolabi crash/ANR.

Supporting originals are in [api35_original](./api35_original/), including test/analyze/build logs, emulator configuration, screenshots, and logcat captures.

