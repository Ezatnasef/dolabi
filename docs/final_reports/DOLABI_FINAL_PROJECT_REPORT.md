# Dolabi Final Project Report

- **Local graduation demo:** PASS
- **Public/live release readiness:** BLOCKED

## Project result

- The authoritative Flutter application is `application/dolabi_app/`.
- The shipped clothing classifier is
  `ai/models/production/dolabi_clothing_classifier.tflite`; its six app labels
  are tops, bottoms, dresses, outerwear, shoes, and accessories.
- The frozen production holdout remains 341 images, 289 correct (84.75%).
- Outfit recommendations are rule-based. The 42-row human-review candidate
  CSV has no relevance labels, so ranking metrics are not claimed.
- CatVTON is available as a manual Kaggle workflow; no verified free,
  authorized, programmatically accessible inference endpoint is integrated.

## Verification

- Flutter analyze: PASS; no issues reported.
- Flutter tests: PASS; 163 passed, 1 skipped.
- Final debug APK: PASS; 575,917,149 bytes.
- Final APK SHA-256:
  `2BC7C2BA0418B521808DC262A269471C82E1031809099BE3A4615E9475C5C12D`.
- Isolated API 37 emulator: PASS for installation, actual Flutter UI launch,
  local wardrobe CRUD, persistence after restart, and real TFLite classification.
- Classifier test image: `Dresses`; dark navy color estimated as
  `Blue · #292933`.
- Classification source split: PASS; 3,068 train / 341 validation / 372 test.
- Training augmentation: PASS; 3,068 app-labeled outputs, one per training
  source image. Image audit found 0 corrupt images, 0 unsupported color modes,
  and 0 exact-duplicate groups. Per-image source/output hashes are in the
  augmentation manifest.
- Dataset license provenance: PASS; Kaggle reports MIT for Fashion Product
  Images Small. The local acquisition date was not retained and is not
  represented as known.
- Root organization: PASS; no duplicate root-level Flutter project or
  obsolete evidence/report/research/automation directories remain.

## Remaining blockers

- Two-account registration, private storage, account switching, and live
  backend/offline synchronization: BLOCKED because staging credentials are
  unavailable. Production credentials/data were not used.
- Hosted Virtual Try-On image-to-result flow: BLOCKED because no qualifying
  free authorized endpoint is verified. The manual Kaggle notebook is the
  available demo path.
- Recommendation relevance evaluation: BLOCKED until the human-review
  candidate rows receive labels.
- Source near-duplicate candidates: BLOCKED pending manual review/quarantine.
- Emulator host stability: BLOCKED for final sign-off; the latest cold-boot
  process reached `Boot completed` but exited with code `-1073741819` after
  the app-level UI verification.

See `DOLABI_FINAL_QA_REPORT.md` for test evidence and the exact remaining
acceptance gaps.
