# Dolabi CatVTON End-to-End Execution Report

## 2026-11-29 fresh execution update

**Overall:** PARTIAL PASS. Genuine CatVTON inference passed on the active
Tesla T4 Kaggle kernel. Mobile import/save/reopen and latest-APK runtime remain
unverified because no Android device is connected.

| Requirement | Status | Evidence |
|---|---|---|
| Synthetic person/garment/mask QA | PASS | Synthetic adult person 768x1024; synthetic person SHA-256 `42cb854c1fa3c1063d5794eaec16d678f682eba4de87578c3356c2700ee82495`; visually reviewed binary mask, 31.77% white replacement area |
| CatVTON pipeline load | PASS | Pinned CatVTON pipeline loaded with FP16 on Tesla T4 GPU 0 |
| Genuine inference | PASS | 50/50 steps; 768x1024; 115.0 seconds; guidance 2.5; seed 2026 |
| Generated output | PASS | Kaggle validated `catvton_result.png`; SHA-256 `fefc40150c70c48722f569a8a83a2c6cf2883dd15360184ceb75a9606cdf87da`; allocated/reserved VRAM 4.89/5.84 GiB |
| Visual review | PASS | The result preview shows the synthetic person wearing the selected light garment while pose and background remain recognizable |
| Flutter analyze | PASS | exit 0; no issues |
| Flutter tests | PASS | exit 0; 136 passed, 1 skipped |
| Python worker tests | PASS | package-root pytest exit 0; 27 passed |
| Fresh APK | PASS | `app-debug.apk`, 575755239 bytes, SHA-256 `417e37bfa99e65059420ed8b3d7933cae13bd2a231c5bb9cde113298d966dddc`; v2 signature verified |
| Android runtime/import/save/reopen | BLOCKED | No ADB devices attached; `emulator-5554` was not touched |
| Local result persistence | BLOCKED | The browser bridge could not persist the Kaggle file to Windows; no fake or reconstructed PNG was substituted |

**Updated:** 2026-11-22  
**Overall:** PARTIAL — genuine inference and manual result persistence are evidenced, but latest-APK runtime, a repeat inference, and production-backed security checks remain unverified.  
**Release decision:** NO-GO for distribution. The artifact below is a debug-signed APK, not a production release.

## Verified execution

| Requirement | Status | Evidence |
|---|---|---|
| CatVTON model load and genuine inference | PASS (prior Kaggle run) | Tesla T4; FP16; 768×1024; 50 steps; guidance 2.5; seed 2026; inference completed in about 142.78 seconds with 6.49 GiB peak GPU memory. |
| Approved model revisions | PASS (prior Kaggle run) | Source `24a6952918a8c6168b89ae32ad61e7e447e3987b`; weights `2969fcf85fe62f2036605716f0b56f0b81d01d79` (`mix-48k-1024/attention`); base `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb`; VAE `31f26fdeee1355a5c34592e401dd41e45d25a493`. |
| Inference output integrity | PASS | [catvton_result.png](../../../DOLABI_RELEASE_EVIDENCE_2026/catvton_result.png): 709,134 bytes, PNG/RGB, 768×1024; SHA-256 `C3DFF110BE806C0A8F55487969348A412CB35A0350EEB4A96B3B957A1E80826A`. |
| Result import and explicit save in Dolabi | PASS (earlier installed debug build) | On isolated `emulator-5556`, selected the real inference PNG in the system file picker, confirmed import, and saved it in Try-On. See `dolabi-result-saved-emulator-5556.png`. |
| Saved result reopen/persistence | PASS (earlier installed debug build) | The Saved Looks UI showed and reopened the result. The app-private persisted PNG was exported after app restart; [dolabi-saved-result-from-emulator.png](../../../DOLABI_RELEASE_EVIDENCE_2026/dolabi-saved-result-from-emulator.png) is 709,134 bytes and has the same SHA-256 as the inference output. |
| Missing garment image guard | PASS | Try-On rejects selection of a wardrobe item without an image and shows a localized message. The widget regression test verifies the item remains unselected and the local prepare action is disabled; the remote action is gated by the same no-selection condition when remote Try-On is available. |
| Flutter analyze | PASS, exit 0 | `flutter analyze --no-pub`; no issues found. |
| Full Flutter tests | PASS, exit 0 | Latest `flutter test --no-pub`; 134 passed, 1 skipped; output ended `All tests passed!`. The focused Try-On widget test also passed after the final test changes. |
| Python CatVTON worker tests | PASS, exit 0 | `python -m pytest -q`; 22 passed. Pytest emitted a non-failing `pytest-asyncio` fixture-loop-scope deprecation warning. |
| Fresh APK build | PASS | `flutter build apk --debug --no-pub`; exit 0. APK: `dolabi_app/build/app/outputs/flutter-apk/app-debug.apk`, 575,753,485 bytes, SHA-256 `247DC67AC203B9C96D4E85E587F0A38770AA97B709DA4D936C566771B029B250`. |
| APK package/archive/signature | PASS | Package `com.dolabi.app`, version `1.0.0` (`versionCode 1`); ZIP CRC passed for all 687 entries; `apksigner` verified v2 signature. Debug certificate SHA-256 `af21c25a88e67d319abfaf28f222e6a302cb4a5f220a49cdc206467cc4e6d42f`. |
| Latest APK install and runtime | BLOCKED | Installation to `emulator-5556` did not return after 180 seconds; a subsequent device check showed no connected ADB devices. The latest build was not confirmed installed or launched. Earlier UI evidence is from the prior debug build. |

The first fresh APK packaging attempt had a native-library CRC/signature mismatch. That failed artifact was preserved as `DOLABI_RELEASE_EVIDENCE_2026/app-debug-failed-integrity-20261122.apk`; a subsequent build passed complete ZIP CRC and signature verification. The previous known-good APK is preserved as `app-debug-before-tryon-guard-20261122.apk`.

## Source changes

- `lib/features/try_on/presentation/try_on_screen.dart` — prevent selecting or preparing a try-on with a garment that has no image.
- `lib/l10n/app_en.arb` and `lib/l10n/app_ar.arb` — localized missing-garment-image message.
- `lib/core/l10n/generated/app_localizations.dart`, `app_localizations_en.dart`, `app_localizations_ar.dart` — generated localizations.
- `test/widget/try_on_screen_test.dart` — regression coverage for the missing-image selection.
- `test/unit/manual_try_on_workflow_test.dart` — save/reopen/image-byte round-trip coverage for locally persisted results.

## Current blockers and unverified items

1. **Kaggle repeat inference:** not run in this continuation. The integrated browser session is signed out; the VS Code embedded Kaggle notebook tab currently renders “We can’t find that page.” No kernel restart was attempted. The earlier real inference and its locally verified output remain valid evidence, but another validation-set inference is not claimed.
2. **Latest-build runtime:** the isolated emulator disappeared from ADB after the install command stalled. No device is currently available to install and launch the fresh APK. `emulator-5554` was not targeted.
3. **Remote integration/security:** Supabase RLS, ownership isolation against a staging backend, and remote persistence were not exercised in this continuation. No production Supabase records or policies were changed.
4. **Release signing:** only a debug-signed APK was built and verified. A production-signed release artifact has not been produced.
5. **Full acceptance:** authentication against staging, all feature journeys, and a complete latest-APK integration run are not claimed as passed.

No fake output was used. The result presented in the app was the validated CatVTON PNG identified above.
