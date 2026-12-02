# Dolabi Classifier Error Analysis

## Status

**BLOCKED — the reported “trousers → dresses” result was not reproduced by the current production TFLite model on the supplied diagnostic photos.** The visual garment is trousers (Bottoms), but the model's highest output on the tested crops was Accessories, not Dresses. The app should not apply these low-confidence suggestions automatically.

The attached notebook screenshot shows the Kaggle notebook editor; it is not a classifier input or evidence of a CatVTON output.

## Production model facts

| Property | Observed value |
|---|---|
| Model | `application/dolabi_app/assets/models/dolabi_clothing_classifier.tflite` |
| SHA-256 | `9F7463FF991CC8FD88CF6B5583E06518BBFABC437C7241B0031E1B0B79C887B1` |
| Input tensor | `[1, 224, 224, 3]`, `float32` |
| Output tensor | `[1, 6]`, `float32` |
| Label order | tops, bottoms, dresses, outerwear, shoes, accessories |
| Production image conversion | RGB, resize to model dimensions, values passed as `0..255` floats |
| Automatic tag threshold | `0.65` |

The tensor length and `assets/models/labels.txt` both contain six entries in the order above. No evidence supports changing the class-index mapping. The source training/preprocessing pipeline and validation images are not present in the workspace, so the model's expected normalization and the provenance of the stored validation split could not be independently verified. The current input normalization was therefore not changed.

## User-provided diagnostic images

The photos were inspected locally and are not included in this report or Git. Stable local identifiers are `testing/classifier_attached/trousers_original.png` and `testing/classifier_attached/trousers_ui_snapshot.png`.

| Diagnostic | Visually expected category | Model output from the recorded production-model run | Argmax / confidence | Safe UI outcome |
|---|---|---|---|---|
| `trousers_original.png` | Bottoms (cargo trousers) | accessories `0.430294`; dresses `0.212259`; bottoms `0.191667`; tops `0.084630`; shoes `0.059441`; outerwear `0.021708` | accessories / `0.430294` | Below `0.65`; do not apply automatically. Choose Bottoms manually. |
| `trousers_ui_snapshot.png` | Bottoms (trousers visible in the app screenshot) | accessories `0.409727`; dresses `0.213608`; bottoms `0.200010` (other class probabilities were not retained) | accessories / `0.409727` | Below `0.65`; do not apply automatically. Choose Bottoms manually. |
| Kaggle notebook screenshot | Not a garment-classification sample | Not run through the classifier | N/A | Notebook-editor screenshot only. |

An additional aspect-ratio-preserving containment resize of the original photo produced accessories `0.407745`, dresses `0.212341`, bottoms `0.201022`, tops `0.093772`, shoes `0.061469`, and outerwear `0.023651`. This did not make Bottoms the top output. The experimental center-crop change was removed because it had no demonstrated benefit and its compatibility with training preprocessing could not be established.

### Before/after

- **Raw model, before the UI confidence gate:** Accessories is the top output for the supplied trousers crops; Dresses is not the top output.
- **Current UI acceptance behavior:** predictions below `0.65` do not overwrite the selected category. The user can set Bottoms in the category dropdown.
- **This change:** the Arabic and English abstention/low-confidence messages now explicitly ask the user to choose or review the category. A narrow postprocessor abstains when Bottoms and Dresses are the two closest outputs within a `0.12` probability margin. This margin is a conservative safety heuristic, not a calibrated model threshold.
- **Not claimed:** a model accuracy improvement, a new classification of the supplied photos as Bottoms, or a confirmed root cause for the screenshot showing Dresses. The screenshot's selected value could be a prior/manual value; no interaction trace establishes how it was selected.

## Existing validation report (not rerun)

`assets/models/validation-report.json` records a 341-image validation result: 289 correct, accuracy `84.75%`. Its per-class metrics and confusion matrix are reproduced below as historical report data only. The validation images are absent from this workspace; these are **not** newly reproduced metrics and no independent held-out test-set claim is made.

| Class | Images | Precision | Recall | F1 |
|---|---:|---:|---:|---:|
| Tops | 159 | 0.8554 | 0.8931 | 0.8738 |
| Bottoms | 86 | 0.9595 | 0.8256 | 0.8875 |
| Dresses | 32 | 0.6667 | 0.5625 | 0.6102 |
| Outerwear | 24 | 0.5833 | 0.8750 | 0.7000 |
| Shoes | 26 | 0.9615 | 0.9615 | 0.9615 |
| Accessories | 14 | 1.0000 | 0.8571 | 0.9231 |

Macro F1 calculated from the six stored class F1 values: `0.8260`.

Confusion matrix (rows = actual class, columns = predicted class; order as above):

```text
[[142, 0, 3, 14, 0, 0],
 [  8,71, 5,  1, 1, 0],
 [ 12, 2,18,  0, 0, 0],
 [  3, 0, 0, 21, 0, 0],
 [  0, 1, 0,  0,25, 0],
 [  1, 0, 1,  0, 0,12]]
```

Class-level error counts visible in this report include Dresses→Tops (12), Bottoms→Tops (8), Bottoms→Dresses (5), Tops→Outerwear (14), and Outerwear→Tops (3). Per-image filenames for these errors are unavailable.

| Metric split | Status |
|---|---|
| Training metrics | NOT AVAILABLE |
| Stored validation metrics | AVAILABLE in `assets/models/validation-report.json`; not independently reproduced |
| Held-out test metrics | NOT TESTED |
| User-supplied diagnostic photos | Evaluated separately; not part of the stored validation metrics |

## Changes and remaining work

- Added focused unit tests for close Bottoms/Dresses abstention, clear Dresses, unrelated classes, mismatched labels, and non-finite outputs.
- Full Flutter tests: 170 passed, 1 skipped. Flutter analysis: no issues found. (See the final QA report for the current APK build status.)
- No retraining was performed: the source training data/split and per-image validation records are not available. Do not tune a model against these user-supplied photos or report them as an unbiased test set.
- The user can select Bottoms manually; no forced label mapping or fabricated confidence was added.
