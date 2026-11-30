# Dolabi Setup and Testing Guide

This guide describes the existing Flutter app and the verified local checks. It does not claim that the latest APK has completed an Android runtime test or that CatVTON inference has succeeded.

## Local prerequisites

- Flutter SDK used by the workspace.
- Android SDK/platform tools for APK builds and device checks.
- Python environment for the CatVTON worker tests.
- No production Supabase credentials are needed for local Flutter tests.

## Flutter checks and builds

From `dolabi_app`:

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter build web
```

Latest verified results: analyzer clean; 133 Flutter tests passed and 1 was skipped; the debug APK and Web build completed with exit code 0. The Web build emits a Wasm dry-run warning because `tflite_flutter` depends on `dart:ffi`; the standard Web build still completes.

APK:

```text
build/app/outputs/flutter-apk/app-debug.apk
SHA-256: ABDE0BFE88202CEA0B7923A46F7FDAB9C77B5D40299E890A3166A42B89F4CBA5
```

## Python worker tests

Run the existing worker test command from the worker package directory using its configured Python environment:

```powershell
python -m unittest discover -s tests -v
```

Latest result: 22 passed.

## Android testing safety

- Use only the isolated `Dolabi_Clean_API35_E2E_20261122` AVD (`emulator-5556`) or another separately created test AVD.
- Never uninstall, clear data, or update the protected Pixel device (`emulator-5554`).
- For an update that preserves app data, use `adb -s <test-serial> install -r <path-to-apk>` only after `adb devices -l` shows the test AVD as `device`.
- Verify AVD identity before installation with `adb -s <test-serial> emu avd name`.
- Do not infer app success from install success alone. Launch the app, capture logcat and a screenshot, and verify screen navigation.
- Current blocker: the latest `adb install -r` hung on the isolated AVD. A cold restart was blocked by Windows `Permission denied` for the emulator's QEMU executable. Enable Computer Use with `/computer on` to start the AVD through Android Studio, or restore the QEMU executable launch capability before repeating this test.

## CatVTON workflow

Notebook: `ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`

Preserve these revisions and settings:

```text
CatVTON source: 24a6952918a8c6168b89ae32ad61e7e447e3987b
CatVTON weights: 2969fcf85fe62f2036605716f0b56f0b81d01d79
Weight subfolder: mix-48k-1024/attention
Inpainting base: 8a4288a76071f7280aedbdb3253bdb9e9d5d84bb
Approved VAE: 31f26fdeee1355a5c34592e401dd41e45d25a493
Settings: FP16, 50 steps, guidance 2.5, seed 2026, 768x1024, GPU 0
```

When Kaggle is available:

1. Resolve the attended Kaggle reCAPTCHA/network challenge and verify the notebook kernel is running.
2. Run fresh `nvidia-smi`, Python, NumPy, PyTorch, CUDA, and torchvision checks; do not rely on historical GPU readings.
3. Generate person, garment, and grayscale manual-mask inputs in `/kaggle/working/catvton_e2e/`. Confirm matching dimensions and inspect all three before inference. White is the clothing replacement region; black is preserved.
4. Preserve PyTorch, CUDA, torchvision, NumPy, and model revisions. Make a non-core dependency adjustment only after the actual incompatibility and compatibility range are confirmed.
5. Load the approved VAE and complete pipeline, run one genuine inference, validate and inspect the newly generated PNG, and record runtime, memory, configuration, and hashes.
6. Import only that verified output into Dolabi, save it, navigate away, and reopen it to verify persistence.

Current status: Kaggle reports “Session is starting...” / “Waiting for Jupyter” and a reCAPTCHA connectivity error; run controls are disabled. No new inputs were generated, no current GPU check ran, no fresh inference output exists, and no import/save/reopen test is claimed.

## Data and security

- Do not use personal photos or production user data for tests.
- Do not place Supabase service-role keys or signing credentials in Flutter source or chat.
- Do not change production Supabase settings or schema.
- The manual CatVTON path does not require AutoMasker/Detectron2; do not downgrade NumPy or replace the protected PyTorch/CUDA/torchvision environment to work around an unverified issue.
- Treat all historical screenshots, hashes, GPU readings, and inference reports as historical evidence only.
