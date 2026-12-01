# Dolabi Final Project Report

**Status:** Graduation project functional locally; NO-GO for public distribution.

## Result

- Flutter application source is organized under `application/dolabi_app`.
- Production TFLite model: `ai/models/production/dolabi_clothing_classifier.tflite`.
- Labels: `tops`, `bottoms`, `dresses`, `outerwear`, `shoes`, `accessories`.
- Holdout evidence: 289/341 correct, 84.75%.
- Active outfit recommender remains rule-based.
- Local SQLite storage and account-scoped native sync outbox are implemented.
- CatVTON remains manual Kaggle fallback; no verified always-on free API.

## Verification

- Reorganized Flutter pub get: PASS.
- Reorganized Flutter analyze: PASS.
- Reorganized Flutter suite: 160 passed, 1 skipped.
- Reorganized app Debug APK size: 530356945 bytes.
- Reorganized app Debug APK SHA-256:
  `dce65dd3a78c0b2ca292c6b0e35edff2833dd447dbc27e89aac4b77162af20e5`.
- APK archive and v2 debug signature verify; no device install was performed.
- CatVTON worker pytest: 27 passed.
- CatVTON worker unittest: 22 passed.
- Supabase staging/live integration: BLOCKED by unavailable credentials/tools.
- Android clean emulator installation/launch: NOT TESTED in this pass.
