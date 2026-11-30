# Classifier Final Validation

## Executive summary

This validation pass freezes all prior experiments and does not change production code or shipped model files. It re-evaluates the already-exported candidate TFLite files on the unchanged 341-image test set, calculates uncertainty, and separates host measurements from unavailable mobile-device measurements.

Key findings:

- The production model's macro precision, recall, and F1 are **83.77%**, **82.91%**, and **82.60%**.
- The frozen MobileNetV3Large TFLite candidate reaches **92.08%** accuracy and **62.50%** Dresses accuracy.
- The frozen EfficientNet-B0 TFLite candidate reaches **92.38%** accuracy and **56.25%** Dresses accuracy. Its previously reported **92.96% / 59.38%** were Keras-model results, not exported-TFLite results.
- EfficientNet-B0 converts and runs with TensorFlow Lite on the available Windows CPU host. No Android device or emulator was connected, so **actual on-device latency and memory could not be measured**.
- A dress-specific refinement head is worth testing as a new, isolated experiment, but it must use new training data and a new independent test set. Do not tune against the inspected 341-image test set.
- The production TFLite model remains unchanged; FashionCLIP is out of scope and not integrated.

## Evidence and frozen test protocol

The existing files inspected were:

- Production metrics: `assets/models/validation-report.json`
- Candidate experiment metrics and TFLite exports: `ml/experiments/classifier_candidates/models/`
- Existing fixed test set: `ml/experiments/classifier_candidates/dataset_split/test/`
- Exported-model evaluator: `ml/benchmark_classifier_candidates.py`

The fixed test set contains 341 images across the six labels. SHA-256 checks confirmed that each class's candidate-test files exactly match the images under `ml/dataset/validation/`, which is the production report's dataset. No candidate was retrained, retuned, or selected using new results in this pass.

For this report, both candidate `.tflite` files were loaded with TensorFlow Lite, allocated, and run directly against all 341 images. The interpreter reported float32 input `[1, 224, 224, 3]` and float32 output `[1, 6]` for both. This provides a direct exported-artifact result, distinct from the earlier saved Keras metrics.

## Production baseline macro metrics

Macro metrics are unweighted averages across the six classes, calculated from the production confusion matrix. They are not weighted by class frequency.

| Metric | Production TFLite baseline |
|---|---:|
| Macro precision | 83.77% |
| Macro recall | 82.91% |
| Macro F1 | 82.60% |
| Accuracy | 84.75% (289 / 341) |

## Test accuracy and confidence intervals

Intervals below are two-sided 95% Wilson score intervals. They describe uncertainty from the finite sample and do not account for dataset/source bias.

| Evaluated model | Overall correct | Accuracy (95% CI) | Dresses correct | Dresses accuracy (95% CI) |
|---|---:|---:|---:|---:|
| Production TFLite baseline | 289 / 341 | 84.75% (80.55–88.18%) | 18 / 32 | 56.25% (39.33–71.83%) |
| MobileNetV3Large TFLite | 314 / 341 | 92.08% (88.73–94.50%) | 20 / 32 | 62.50% (45.25–77.07%) |
| EfficientNet-B0 TFLite | 315 / 341 | 92.38% (89.06–94.74%) | 18 / 32 | 56.25% (39.33–71.83%) |

The Dresses row has a wide interval because it contains only 32 examples. The candidate point estimates are not precise enough to support a confident ranking on Dresses. Overlapping intervals are not themselves a formal paired significance test; the next evaluation should retain image-level paired predictions and use an appropriate paired comparison, such as McNemar's test.

## Practical significance of 32 Dresses examples

With 32 examples, one changed prediction moves class accuracy by **3.125 percentage points**:

- Production baseline: 18 correct; 56.25%.
- MobileNetV3Large: 20 correct; 62.50% — only **two additional** correct predictions versus baseline.
- EfficientNet-B0: 18 correct; 56.25% — no additional correct predictions versus baseline.

Thus, the apparent MobileNetV3Large gain is encouraging but fragile: two images determine the full 6.25-point difference, and the 95% intervals are broad. It is not evidence that the Dresses problem is solved or that the candidate will generalize to a wider variety of dress styles, people, lighting, and image sources.

## Per-class comparison: actual TFLite predictions

Precision, recall, and F1 are computed from each model's confusion matrix over the fixed test set. Per-class accuracy equals recall for this single-label classification task.

| Class | Production P / R / F1 | MobileNetV3Large P / R / F1 | EfficientNet-B0 P / R / F1 |
|---|---:|---:|---:|
| tops (n=159) | 85.54 / 89.31 / 87.38% | 91.57 / 95.60 / 93.54% | 90.06 / 96.86 / 93.33% |
| bottoms (n=86) | 95.95 / 82.56 / 88.75% | 93.18 / 95.35 / 94.25% | 94.38 / 97.67 / 96.00% |
| dresses (n=32) | 66.67 / 56.25 / 61.02% | 83.33 / 62.50 / 71.43% | 94.74 / 56.25 / 70.59% |
| outerwear (n=24) | 58.33 / 87.50 / 70.00% | 91.30 / 87.50 / 89.36% | 87.50 / 87.50 / 87.50% |
| shoes (n=26) | 96.15 / 96.15 / 96.15% | 100.00 / 96.15 / 98.04% | 100.00 / 96.15 / 98.04% |
| accessories (n=14) | 100.00 / 85.71 / 92.31% | 93.33 / 100.00 / 96.55% | 100.00 / 92.86 / 96.30% |
| Macro average | 83.77 / 82.91 / 82.60% | 92.12 / 89.52 / 90.53% | 94.45 / 87.88 / 90.29% |

### MobileNetV3Large vs EfficientNet-B0

- EfficientNet-B0 has one more correct prediction overall (315 vs 314; +0.29 percentage points).
- EfficientNet-B0 is higher on tops and bottoms recall, ties on outerwear and shoes recall, and is lower on Dresses and accessories recall.
- MobileNetV3Large gets two more Dresses examples correct (20 vs 18). EfficientNet-B0 has higher Dresses precision because it predicts fewer examples as Dresses, but its recall is the same as the production model.
- MobileNetV3Large has slightly higher macro F1 (90.53% vs 90.29%) and macro recall (89.52% vs 87.88%); EfficientNet-B0 has higher macro precision (94.45% vs 92.12%).
- The overall difference of one image is too small to establish that EfficientNet-B0 is better. A paired comparison on a new test set is required.

## EfficientNet-B0 TFLite conversion and runtime verification

### Conversion/runtime checks

The frozen `model.tflite` file:

- Is **4,553,856 bytes** (4.34 MiB).
- Loads in `tf.lite.Interpreter`, allocates tensors, and completes inference on all 341 test images.
- Exposes float32 input `[1, 224, 224, 3]` and float32 output `[1, 6]`.
- Runs through the TensorFlow Lite CPU/XNNPACK runtime available in this environment.
- Achieves **315 / 341 (92.38%)** on the test set when evaluated from the exported TFLite artifact.

This confirms conversion and execution on the available TensorFlow Lite CPU runtime. It does not prove compatibility or performance in Dolabi's Android/iOS Flutter runtime, and is not an on-device validation.

### Host performance and memory (not mobile-device results)

Measurements were taken on the available Windows 10 x64 host using TensorFlow 2.20, TensorFlow Lite CPU/XNNPACK, one interpreter thread, a warm-up, and 60 invocations. Timed latency covers `interpreter.invoke()` only; image decoding and resize are excluded.

| Candidate | TFLite file size | Host CPU mean | Host CPU median | Host CPU p95 | Process RSS increase after allocate* |
|---|---:|---:|---:|---:|---:|
| MobileNetV3Large | 3.13 MiB | 72.62 ms | 69.99 ms | 89.61 ms | about 16.0 MiB |
| EfficientNet-B0 | 4.34 MiB | 142.78 ms | 140.17 ms | 163.50 ms | about 17.8 MiB |

\* RSS increase is the difference between the Python process after TensorFlow import and after interpreter allocation. It includes runtime/interpreter/delegate and tensor allocations, so it is only a host-process estimate—not a model-only memory measurement. After warm-up, process RSS increased by about 28.1 MiB for MobileNetV3Large and 36.5 MiB for EfficientNet-B0 relative to the post-import process baseline.

`adb devices -l` reported no connected Android device, and `flutter devices` reported only Windows desktop and web targets. Therefore, actual Android/iOS latency, peak memory, and Flutter plugin/operator compatibility are **not measured**. The requested on-device values cannot be honestly reported from this environment. A device benchmark remains a gate before any deployment decision.

## Larger independent Dresses evaluation set

The existing 32-image Dresses test subset has already been inspected and must remain frozen. Do not use it to tune thresholds, train a refinement head, or select a candidate. Create a new, separately sourced confirmatory dataset:

1. **Minimum independent test cohort:** 500 Dresses images and 500 hard-negative tops images. At an observed accuracy near 60%, 500 Dresses examples give a Wilson 95% interval of roughly 55.7–64.2% (about ±4.3 points), rather than the current ±16-point interval. This is a practical precision target, not a guarantee of statistical power for every paired model difference.
2. **Source independence:** Prefer a licensed source not used in the existing training, validation, or test data. Record source URL, license/version, download date, image/product/person IDs where permitted, and preprocessing provenance. Verify exact and perceptual duplicates against every existing split before admitting an image.
3. **Sampling coverage:** Stratify across dress silhouettes and lengths, sleeves, patterned/plain garments, image crops, backgrounds, poses, skin tones, lighting, and source channels. For hard negatives, deliberately include tops, long tops/tunics, and layered looks likely to resemble dresses. Preserve naturally occurring prevalence separately from the balanced diagnostic cohort.
4. **Human labels:** Have two independent annotators label garment category and ambiguity/visibility; adjudicate disagreements. Exclude only by a prewritten quality rule, retain exclusion counts, and report inter-annotator agreement. Do not derive ground truth from the recommender or current model.
5. **Leakage-safe partitions:** Group by product/listing, original image, and person/model identity before splitting. A new development pool may be split into train/validation by group; the 500 Dresses + 500 hard-negative test cohort must be identity- and source-disjoint from training and validation and sealed until model and threshold selection are complete.
6. **Reporting:** Report per-class counts, accuracy/recall, precision, F1, Wilson intervals, confusion matrices, and paired item-level predictions. Separately report results for the diagnostic balanced cohort and any prevalence-weighted cohort.

## Dress-specific refinement head: recommendation

**Worth testing, but only as an isolated experiment on new data.** The current errors are consistently concentrated in dress-vs-top confusion: the frozen MobileNetV3Large export misclassifies 10 of 32 dresses as tops, and the EfficientNet-B0 export misclassifies 12 of 32 as tops. A targeted refinement head or second-stage `dress-vs-top` classifier may address this boundary more directly than another broad backbone swap.

Recommended non-leaking experiment:

- Freeze the current candidate weights and preserve the old test outputs as historical evidence only.
- Gather a new licensed development set with expert-checked dresses and hard-negative tops. Train and tune the refinement head only on its training and validation groups.
- Compare, on the new sealed test cohort, (a) each frozen base candidate, (b) each base plus a refinement head, and (c) a single multiclass model retrained only on development data.
- Measure class-wise recall and precision, false-positive rate on tops, end-to-end latency/memory in the Flutter target runtime, and any confidence calibration change.
- Require the head to improve Dresses recall with a prespecified acceptable bound on tops precision/recall and no unacceptable latency or memory cost. Report paired confidence intervals/tests and do not reuse the old 341-image test set for model selection.

The available 32 Dresses cases support testing this hypothesis; they do not justify claiming that a refinement head will work.

## Decision and gates

1. **Do not replace or augment the production model now.** The production model and shipped files remain untouched.
2. **Continue with MobileNetV3Large and EfficientNet-B0 as frozen research candidates.** Their overall results are promising, while Dresses performance remains uncertain and EfficientNet's exported-TFLite score is lower than its Keras score.
3. **Proceed with a dress-specific refinement experiment only after assembling the new, licensed, human-reviewed data described above.**
4. **Do not make a mobile deployment choice from Windows CPU timing.** Validate conversion and end-to-end behavior on supported Android and iOS targets, measuring warm/cold latency and peak memory in the actual Flutter app.
5. **Keep the old test set frozen.** Future candidate selection must use development validation data and a new independent test cohort.

No production code, shipped model, or existing candidate artifact was modified in this validation pass.
