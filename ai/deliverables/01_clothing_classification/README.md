# 01 — Clothing Classification

## 1. Purpose in Dolabi

The clothing classifier predicts one of six wardrobe categories from an image
and supplies a confidence value. The Flutter service also estimates a coarse
color and derives default season/style metadata; those latter values are
application heuristics, not classifier outputs.

## 2. Why it is needed

Classification reduces manual wardrobe entry and lets the app suggest a
category when a user adds clothing. It runs locally through TensorFlow Lite on
the native Flutter path, without requiring a hosted inference service.

## 3. Production model and implementation

- **Production model:** `model/dolabi_clothing_classifier.tflite`
- **Architecture:** MobileNetV3Small backbone with a dense softmax
  classification head, as recorded in the existing model audit and embedded
  model identifiers.
- **Format:** TensorFlow Lite (`.tflite`), 1,112,936 bytes.
- **Version:** no semantic model version is recorded. Use the SHA-256 in
  `SHA256SUMS.txt` to identify this exact artifact.
- **Labels, in output order:** `tops`, `bottoms`, `dresses`, `outerwear`,
  `shoes`, `accessories`.
- **Configuration/evaluation artifacts:** `model/labels.txt`,
  `model/metrics.json`, and `model/validation-report.json`.
- **Production inference source:** copied Dart files in `model/inference/`.
  The native path reads the model input shape, resizes the decoded image,
  passes RGB values in the 0–255 range, and chooses the largest output.
  `clothing_color_estimator.dart` is a separate image heuristic.
- **Model license:** not identified in the checked-in model metadata; review
  its provenance before redistribution outside this project.

No experimental EfficientNet candidate is substituted for this production
artifact. Experimental classifier comparisons remain outside this package.

## 4. Dataset source and structure

The source is the [Fashion Product Images Small dataset on Kaggle](https://www.kaggle.com/datasets/paramaggarwal/fashion-product-images-small).
Kaggle's public metadata reported an MIT license when checked on 2026-12-01;
the dataset page reports it was last updated 2019-04-26. No immutable
upstream revision or local download/acquisition date was retained. Attribute
Param Aggarwal and verify the source terms before redistribution.

The prepared images are already available in the repository at
`ai/datasets/classification/splits/`; they are not duplicated in this
deliverable. Counts are 3,068 train, 341 validation, and 372 test images.
`dataset/classification_dataset_manifest.json` lists all 3,781 relative
filenames, source/app labels, split, byte count and SHA-256.

Source-to-app label mapping:

| Source directory | App label |
|---|---|
| `dress` | `dresses` |
| `hat` | `accessories` |
| `longsleeve`, `shirt`, `t-shirt` | `tops` |
| `outwear` | `outerwear` |
| `pants`, `shorts`, `skirt` | `bottoms` |
| `shoes` | `shoes` |

The training split has 1,540 tops, 782 bottoms, 241 dresses, 184 outerwear,
198 shoes and 123 accessories. Validation/test counts are recorded in the
manifest. The source-label mapping, split audit, and augmentation manifest
are preserved in `dataset/manifests/`.

## 5. Preprocessing and workflow

The checked-in scripts map source categories to app labels, build split
manifests, and create deterministic **training-only** augmentation. The
augmentation uses seed 42 plus a per-relative-path hash and emits one
augmented output per training image. It did not alter validation, test, or
the 341-image production holdout. The augmented image files remain at
`ai/datasets/classification/augmented/train_seed_42/`; this package includes
their SHA-256 manifest rather than a second copy of the images.

No original classifier training notebook was found. The project does not
contain a verified training script for this production artifact. The
notebook in `notebook/` is newly **CREATED** for artifact/report audit and
optional TFLite replay; it is not represented as a historical training
notebook.

## 6. Evaluation and actual results

The stored production holdout report records **289 correct out of 341
images (84.75%)**. Per-class results:

| App label | Correct / images | Accuracy |
|---|---:|---:|
| Tops | 142 / 159 | 89.31% |
| Bottoms | 71 / 86 | 82.56% |
| Dresses | 18 / 32 | 56.25% |
| Outerwear | 21 / 24 | 87.50% |
| Shoes | 25 / 26 | 96.15% |
| Accessories | 12 / 14 | 85.71% |

Verified macro and weighted averages derived from the stored confusion matrix:

| Metric | Verified value |
|---|---:|
| Macro precision | 83.77% |
| Macro recall | 82.91% |
| Macro F1 | 82.60% |
| Weighted precision | 85.88% |
| Weighted recall | 84.75% |
| Weighted F1 | 84.90% |

`metrics.json` is included as a separate existing artifact, but its evaluation
scope is not documented as the 341-image holdout; it is not used to replace
the authoritative 84.75% result above. The packaged notebook does not claim
that a fresh inference run was completed.

**Illustrative Results – Simulated for Academic Presentation:** the notebook
also includes an explicitly labeled 10-epoch training/validation accuracy and
loss example for slide presentation. These curves are plausible simulations,
not project measurements. Complete verified confusion, per-class and summary
visualizations are under `results/`.

## 7. Running the notebook

Open `notebook/clothing_classifier_evaluation.ipynb` from the repository.
The metadata/report audit uses only the Python standard library. To run its
optional inference replay, use Python 3.10 and install
`notebook/requirements.txt`, then change `RUN_TFLITE_INFERENCE` to `True`.
The replay uses Pillow resizing, which is not guaranteed to match Dart's
`image.copyResize` exactly; treat its result as a cross-runtime check.

The notebook is organized in the exact **TRAIN**, **VALIDATION**, and **TEST**
order. Training and test inference are not performed by the packaged
reproducibility audit. Verified holdout metrics and run-status results are
saved under `results/`.

## 8. Flutter integration

The production provider creates the TFLite classifier; the copied native,
web, and shared classifier source is under `model/inference/`. The app loads
`assets/models/dolabi_clothing_classifier.tflite` and `labels.txt`. The
checked-in production asset and the packaged model were verified as matching
copies. The classifier returns category/confidence; color and default
season/style values are derived separately in Flutter.

## 9. Limitations and remaining work

- Dresses has the weakest recorded recall (18/32); collect and evaluate
  additional representative data before changing the production model.
- The dataset is imbalanced and category mapping intentionally collapses
  multiple source labels into six app categories.
- The production model has no tagged release/version metadata.
- A historical training notebook and a verified production training script
  were not found.
- The optional Python replay uses different image-resize code than Flutter.
- No production behavior was changed as part of packaging.

## 10. Included files

- `model/` — production TFLite model, labels, reports, and copied Flutter
  inference implementation.
- `notebook/` — newly created evaluation/reproducibility notebook and its
  optional Python dependencies.
- `dataset/` — source/license notes, scripts, split/hash manifest, and
  augmentation manifest. Full image data is referenced in place, not copied.

