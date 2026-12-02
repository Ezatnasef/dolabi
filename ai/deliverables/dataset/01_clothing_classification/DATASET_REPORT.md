# Clothing Classification Dataset Report

## Purpose and evidence rule

This report distinguishes data that is locally available from data proven to
have been consumed by a particular model training run. Counts are based on
the repository files/manifests; model-use claims are limited to what the
evaluation and validation reports state.

## Dataset inventory

| Dataset | Category | Source / revision | Downloaded / path | Count and labels | License | Evidence and model relationship |
|---|---|---|---|---|---|---|
| Fashion Product Images Small (also called Clothing Dataset Small) | **USED IN TEST** for the reported 341-image evaluation cohort | [Kaggle source](https://www.kaggle.com/datasets/paramaggarwal/fashion-product-images-small); no immutable revision recorded; source metadata checked 2026-12-01 | Prepared files present at `ai/datasets/classification/splits/`; source acquisition date not recorded | 3,781 total: 3,068 train, 341 validation, 372 test. Ten source labels map to six app labels. | Kaggle public metadata reported MIT; credit Param Aggarwal; verify current terms before redistribution. | `classification_dataset_manifest.json`, `ai/datasets/manifests/official_app_label_mapping.json`, and `docs/final_reports/CLASSIFIER_FINAL_VALIDATION.md`. The latter states its 341-image candidate test files match `ml/dataset/validation`. It does not tie the original training run to a specific split. |
| Fashion Product Images Small training-only augmentation artifact | **NOT VERIFIED** as consumed by any named model | Derived from the prepared Fashion Product Images Small train split | 3,068 outputs present at `ai/datasets/classification/augmented/train_seed_42/` | One augmented output per original training image; same six app labels | Inherits source terms; do not redistribute beyond those terms | `ai/datasets/classification/augmented/train_seed_42/augmentation_manifest.json` records source/output paths, seeds, and hashes. Its existence does not establish that the production or EfficientNet model consumed it. |
| Fashion Product Images Dataset (Full) | **PROPOSED – NEVER USED** | [Kaggle source](https://www.kaggle.com/datasets/paramaggarwal/fashion-product-images-dataset); immutable version not recorded | No local data or download record found | Unknown | Not verified; repository says review terms before use | Candidate-only entry in `ai/datasets/DATASET_SOURCE_LINKS.md`; no local data, manifest, or experiment evidence. |
| DeepFashion | **PROPOSED – NEVER USED** | [Project page](http://mmlab.ie.cuhk.edu.hk/projects/DeepFashion.html); version not recorded | No local data or download record found | Unknown | Source terms not verified | No local data, manifest, preprocessing, or training/evaluation record found. |
| DeepFashion2 | **PROPOSED – NEVER USED** | [Project repository](https://github.com/switchablenorms/DeepFashion2); version not recorded | No local data or download record found | Unknown | Source-specific terms/restrictions require review | Candidate-only entry in `ai/datasets/DATASET_SOURCE_LINKS.md`; no local data or run record. |
| Fashion-MNIST | **PROPOSED – NEVER USED** | [Project repository](https://github.com/zalandoresearch/fashion-mnist); version not recorded | No local data or download record found | Unknown | Repository indicates MIT; no Dolabi use evidence | Candidate-only entry in `ai/datasets/DATASET_SOURCE_LINKS.md`; no local data or run record. |
| “Clothing Dataset Full” | **NOT VERIFIED** | Exact dataset identity/source URL not recorded; do not assume it is the Kaggle Full dataset above | No separately identifiable local data or download record found | Unknown | Unknown | Name occurs in the request but was not found as a distinct source or artifact in the repository. Kept separate rather than silently equated with another dataset. |
| Earlier candidate split manifest (2,383/508/518) | **NOT VERIFIED** for the 92.38% EfficientNet run | `ai/datasets/manifests/classification_split_seed42.json`; seed 42 | Manifest present; referenced legacy source path `dolabi_app/ml/dataset`; current split-to-run relation not established | 3,409 prepared items across six labels | Same source provenance as its referenced dataset; model association not established | Manifest contains per-class split counts and `accuracy`, `test_samples`, `correct`, model and dataset result fields are null. It is not evidence that these splits trained the 92.38% model. |
| Older candidate split described as 2,454/614/341 | **NOT VERIFIED** for the 92.38% EfficientNet run | Mentioned in `ai/datasets/DATASET_SPLITS.md` and quality report; no matching local split manifest found | No matching split files/manifest located | 3,409 reported; per-class counts unavailable | Same source provenance only if the underlying subset is indeed the same; not independently confirmed | Counts are documentation evidence only. Do not treat them as the EfficientNet run's train/validation split. |

No classification dataset was found with evidence sufficient to classify as
**TRIED BUT NOT USED** separately from the candidate-only sources above.

## Prepared source split counts

The actual source split files under `ai/datasets/classification/splits/`
contain 3,781 images. The per-app-label counts below are obtained by mapping
source labels using
`ai/datasets/manifests/official_app_label_mapping.json`.

| Split | Samples | Percentage | Purpose | tops | bottoms | dresses | outerwear | shoes | accessories |
|---|---:|---:|---|---:|---:|---:|---:|---:|---:|
| Train | 3,068 | 81.14% | Available source training partition; consumption by the reported model is not verified | 1,540 | 782 | 241 | 184 | 198 | 123 |
| Validation | 341 | 9.02% | Available source validation partition; same 341-image cohort is identified as candidate test by the final report | 159 | 86 | 32 | 24 | 26 | 14 |
| Test | 372 | 9.84% | Available source test partition; no evidence it produced the reported 92.38% | 150 | 84 | 15 | 38 | 73 | 12 |
| **Total** | **3,781** | **100.00%** |  | **1,849** | **952** | **288** | **246** | **297** | **149** |

Exact source-label-by-split counts are provided in
`manifests/split_counts.csv`. These proportions describe the source files,
not the candidate's training split.

## Preprocessing and quality evidence

- Source-to-app mapping: `dress`→`dresses`, `hat`→`accessories`,
  `longsleeve`/`shirt`/`t-shirt`→`tops`, `outwear`→`outerwear`,
  `pants`/`shorts`/`skirt`→`bottoms`, `shoes`→`shoes`.
- The existing quality report says the 3,781 files were valid/readable and
  found zero exact-duplicate groups in the prepared source split.
- A near-duplicate report contains candidate groups; the report says those
  have not all been manually reviewed, so identity/group-level leakage
  exclusion is not established by that check alone.
- The augmentation manifest covers training paths only: 3,068 generated
  outputs, with per-image seeds and source/output SHA-256 entries.
- Exact EfficientNet resizing/interpolation, normalization, optimizer, loss,
  batch size, epoch count, regularization, and checkpoint-selection details
  were not found for the 92.38% run.
- No confirmed split seed or stratification/grouping method is available for
  the 3,068/341/372 source split. A separate seed-42 manifest exists, but is
  not linked to the 92.38% model.

## Verified and source-reported model results

| Model/result | Status | Evidence |
|---|---|---|
| Production TFLite | **VERIFIED report artifact** | `model/validation-report.json` records 289/341 = 84.75% on `ml/dataset/validation`; exact packaged model SHA-256 is recorded in the existing deliverables inventory. |
| EfficientNet-B0 exported TFLite | **SOURCE-REPORTED; NOT independently rerun in this audit** | `docs/final_reports/CLASSIFIER_FINAL_VALIDATION.md` reports 315/341 = 92.38%, Dresses 18/32 = 56.25%, and candidate TFLite file size 4,553,856 bytes. The referenced candidate file and raw predictions are absent from the current tree. |
| EfficientNet-B0 Keras result | **SOURCE-REPORTED; distinct from TFLite result** | The same report distinguishes earlier Keras metrics 92.96% overall and 59.38% Dresses. Do not substitute these values for the 92.38% exported-TFLite result. |

## EfficientNet notebook status

No original training notebook was found in the repository notebook inventory
or searched Git history. The requested notebook filename is therefore a new
reproducibility notebook, not a recovered original. It records source-report
metrics separately from independently reproducible values and does not
claim that the reconstruction trained a model or achieved 92.38%.
