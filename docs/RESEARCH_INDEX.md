# Research and Experiment Index

This index preserves production versus research distinctions. It does not
imply that benchmark-only or historical experiments are deployed.

## Clothing classifier

- Production TFLite artifact:
  `dolabi_app/assets/models/dolabi_clothing_classifier.tflite`
- Labels: `dolabi_app/assets/models/labels.txt`
- Historical direct-export validation:
  `dolabi_app/assets/models/validation-report.json`
- Training/evaluation scripts: `dolabi_app/ml/`
- Classifier candidate experiments:
  `dolabi_app/ml/experiments/classifier_candidates/`
- Result: direct exported artifact report: 289/341, 84.75%.
- Separate EfficientNet-B0 direct TFLite experiment: 92.38% overall and
  56.25% for dresses, as requested to preserve as a separate experiment.

## FashionCLIP

- Benchmark code and environment:
  `dolabi_app/ml/experiments/fashionclip_benchmark/`
- Benchmark reports and JSON results: `.../reports/`,
  `.../results/`
- Requirements: `requirements.txt`,
  `requirements-visualization.txt`
- Status: benchmark-only; not proven integrated into production ranking.
- License and commercial-use status: UNKNOWN/NOT_FULLY_INSPECTED unless a
  repository license artifact explicitly provides otherwise.

## CatVTON

- Notebook:
  `dolabi_app/ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`
- Root execution reports:
  `FREE_KAGGLE_TRYON_GUIDE.md`,
  `DOLABI_CATVTON_E2E_EXECUTION_REPORT.md`
- Private QA package:
  `DOLABI_CATVTON_QA_20261129/`
- Release evidence: `DOLABI_RELEASE_EVIDENCE_2026/`
- Archived 2026-11-29 notebook/results:
  `research/catvton/2026-11-29-results/`
- Latest supplied evidence: T4, FP16, 768x1024, 50 steps, 115 seconds,
  4.89/5.84 GiB VRAM, input SHA-256
  `42cb854c1fa3c1063d5794eaec16d678f682eba4de87578c3356c2700ee82495`,
  output SHA-256
  `fefc40150c70c48722f569a8a83a2c6cf2883dd15360184ceb75a9606cdf87da`.
- Raw Kaggle PNG/log is not archived in the repository; this remains
  `USER_SUPPLIED_EXECUTION_EVIDENCE`.
- Historical successful and blocked reports are retained and not relabeled.

## Android QA evidence

- Historical screenshots, XML captures, databases, and Gradle diagnostics:
  `docs/evidence/android-qa/scr/`
- These artifacts are evidence/history only and do not validate the latest APK.

## Outfit recommender

- Production rule implementation:
  `dolabi_app/lib/core/services/outfit_recommender.dart`
- Recommendation rules:
  `dolabi_app/lib/features/outfits/domain/recommendation_rules.dart`
- Experimental ranking eligibility components remain under `lib/core/services/`.
- The current recommender is rule-based, not a trained model.

## Laundry lifecycle enhancement

- Lifecycle implementation:
  `dolabi_app/lib/core/services/laundry_lifecycle.dart`
- Notification service:
  `dolabi_app/lib/core/services/reminder_service.dart`
- SQLite and local repository updates:
  `dolabi_app/lib/features/closet/data/wardrobe_repository.dart`
- Supabase migration:
  `dolabi_app/supabase/migrations/20261129190000_laundry_lifecycle.sql`
- Regression tests:
  `dolabi_app/test/unit/laundry_lifecycle_test.dart`
