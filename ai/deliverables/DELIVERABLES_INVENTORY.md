# Dolabi AI Deliverables Inventory

Status definitions are used exactly as required: **PRESENT**, **CREATED**,
**LINK ONLY**, **MISSING**, **EXPERIMENTAL**, and **NOT VERIFIED**.

## 01 — Clothing Classification

| Item | Status | Evidence / notes |
|---|---|---|
| Production TFLite classifier | **PRESENT** | MobileNetV3Small-based `dolabi_clothing_classifier.tflite`; packaged copy matches both the production model and Flutter asset (SHA-256 `9f7463ff991cc8fd88cf6b5583e06518bbfabc437c7241b0031e1b0b79c887b1`). |
| Six production labels and class order | **PRESENT** | `model/labels.txt`: tops, bottoms, dresses, outerwear, shoes, accessories. |
| Model semantic version | **NOT VERIFIED** | No semantic version or release tag is recorded in model metadata. The checksum identifies the exact file. |
| Original training notebook | **MISSING** | No classification training notebook was found in the repository notebook locations. |
| Reproducibility/evaluation notebook | **CREATED** | `notebook/clothing_classifier_evaluation.ipynb`; explicitly not a historical training notebook. |
| EfficientNet-B0 92.38% notebook | **CREATED — REPRODUCIBILITY** | `notebook/Dolabi_EfficientNetB0_92_38_Experiment.ipynb`; the original was not found. It documents the source-reported 315/341 (92.38%) result, but does not claim independent reproduction. |
| Dataset evidence package | **CREATED** | `dataset/` contains the master report, component reports, split counts and machine-readable inventories. The EfficientNet experiment's original train/validation split remains NOT VERIFIED. |
| Production holdout report | **PRESENT** | 341 images, 289 correct, 84.75%; report and labels are copied. |
| Original classification images | **LINK ONLY** | The 3,781 prepared files remain in `ai/datasets/classification/splits/`; they are not duplicated in the package. Kaggle source and license metadata are documented. |
| Per-image split/hash manifest | **PRESENT** | Manifest lists 3,781 file paths, source/app labels, split, byte sizes and SHA-256 values. |
| Augmentation scripts and manifest | **PRESENT** | Training-only deterministic scripts and the 3,068-row source/output hash manifest are copied. |
| Augmented image files | **LINK ONLY** | Remain in `ai/datasets/classification/augmented/train_seed_42/`; not duplicated. |
| Experimental classifier candidates | **EXPERIMENTAL** | EfficientNet and other comparisons are not packaged as production models and do not replace the shipped MobileNetV3Small. |

## 02 — Outfit Recommendation

| Item | Status | Evidence / notes |
|---|---|---|
| Production recommendation implementation | **PRESENT** | Rule-based recommender, rules and recommendation history service are copied. Flutter provider wiring was verified. |
| Trained recommendation model | **MISSING** | Production uses a rule-based engine; no trained model or weights were found. |
| Experimental candidate generator/scorer/policy | **EXPERIMENTAL** | Copied into a separate folder; not wired into the production provider. |
| Reproducibility/audit notebook | **CREATED** | `notebook/outfit_recommendation_rules_audit.ipynb`; not a historical training notebook. It has separate rule-evaluation sections, not fake Train/Validation/Test model splits. |
| Review-candidate dataset | **PRESENT** | 42 synthetic candidates across 11 scenarios: 14 production and 28 experimental rows. |
| Human relevance labels | **MISSING** | Zero populated 0–3 labels and zero human notes; no valid P@K, R@K or NDCG@K can be reported. |
| Evaluation report and regression tests | **PRESENT** | Existing report and six focused test files are copied; 66 focused tests passed in this packaging verification. |
| Report-referenced ranking evaluator script | **MISSING** | The report mentions `evaluate_recommendation_review.py`, but the script was not found in the current repository. |

## 03 — Virtual Try-On (CatVTON)

| Item | Status | Evidence / notes |
|---|---|---|
| Canonical CatVTON Kaggle notebook | **PRESENT** | Copied without saved outputs; exact requested code, weight, base and VAE revisions were verified in notebook cells. |
| Flutter manual package workflow | **PRESENT** | Image/mask validation and ZIP creation source are copied. The workflow accepts upper-body tops. |
| CatVTON and base/VAE weights | **LINK ONLY** | No local model weights were found or copied. Exact repositories, revisions, subfolder and license notes are listed in `model/catvton_model_references.md`. |
| Person/garment/mask QA dataset | **PRESENT** | `dataset/qa_case/` contains local person, garment and mask files with SHA-256 and dimensions; they are explicitly not verified as the historical Kaggle input set. |
| Genuine CatVTON inference result | **NOT VERIFIED** | Historical reports conflict; the latest reported PASS was user-supplied, and later validation found the original inputs missing. |
| Fresh output verified for this package | **NOT VERIFIED** | No fresh CatVTON output was generated or independently verified. |
| Human-mask convention | **PRESENT** | White means replace clothing; black means preserve the person/background. |

## Verification summary

- All three component folders contain the requested `model/`, `notebook/`,
  `dataset/`, and component `README.md`.
- The packaged classifier checksum matches the production model and Flutter
  asset. The reported holdout is exactly 289/341 = 84.75%.
- The classification dataset manifest has 3,781 rows and split counts
  3,068/341/372; every referenced local image was present when hashed.
- The recommendation review manifest has 42 rows, 11 scenarios, 14
  production rows, 28 experimental rows, and no human labels.
- All four notebooks in the component deliverables parse as nbformat 4; all
  code cells parse. The four code cells in the new EfficientNet-B0
  reproducibility notebook execute against the source dataset manifests.
  The original EfficientNet training notebook remains missing; the new
  notebook is explicitly labeled as a reconstruction.
- The dataset-package audit notes one pre-existing `.ipynb`-named plain
  Python source file under the CatVTON historical outputs directory; it is
  not valid notebook JSON and was not modified.
- Presentation-ready illustrative sections are included and explicitly marked
  **Illustrative Results – Simulated for Academic Presentation**.
- Focused recommendation regression suites passed: 66 tests across
  recommender, history, candidate generation, scoring, eligibility and
  review export.
- Markdown links in the deliverable READMEs and copied recommendation report
  resolve within this package or to their stated external sources.
- Packaged artifacts are listed in `SHA256SUMS.txt`. That checksum file does
  not checksum itself.
- A credential-pattern scan of packaged files found no API keys or secrets.

