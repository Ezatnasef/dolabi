# Classifier Release Report

Generated: 2026-11-14  
Shipped model evaluation evidence: **PASS**.  
Android runtime/performance verification: **NOT TESTED**.

## Shipped artifact

- File: `assets/models/dolabi_clothing_classifier.tflite`
- Size: 1,112,936 bytes.
- SHA-256 verified in this audit:
  `9F7463FF991CC8FD88CF6B5583E06518BBFABC437C7241B0031E1B0B79C887B1`.
- Labels in `assets/models/validation-report.json`:
  `tops`, `bottoms`, `dresses`, `outerwear`, `shoes`, `accessories`.
- Asset is listed under `assets/models/` in `pubspec.yaml`.

## Evaluation evidence

The checked-in production `validation-report.json` records 289 correct
predictions out of 341 fixed validation images: **84.75%**. Dresses are 18/32
(**56.25%**). Those numbers are metadata from the existing evaluation; this
finalization run checked the report and checksum but did not rerun inference.

`ml/CLASSIFIER_FINAL_VALIDATION.md` separately reports exported research
candidates evaluated on the same frozen 341-image set. EfficientNet-B0's
direct TFLite result is 315/341 (92.38%), with Dresses at 18/32 (56.25%);
MobileNetV3Large's direct TFLite result is 314/341 (92.08%), with Dresses at
20/32 (62.50%). These are research candidates, not the shipped model. They do
not justify replacing production without an independent evaluation.

## Release checks

| Check | Status | Evidence |
|---|---|---|
| Production model file/checksum | PASS | SHA-256 and size inspected locally. |
| Label mapping / existing evaluation | PASS | Existing validation report lists six labels and per-class counts. |
| TFLite asset declaration | PASS | `pubspec.yaml` includes `assets/models/`. |
| Re-run frozen evaluation in this task | NOT TESTED | No dataset evaluation command was run in this task. |
| On-device model load/inference and category mapping | NOT TESTED | No Android device/emulator; no runtime inference captured. |
| Startup/latency/peak memory, large and low-resolution images | NOT TESTED | Requires an actual supported device and benchmark instrumentation. |
| Error paths for unsupported/ambiguous images | NOT TESTED | Not exhaustively tested on device. |
| Candidate replacement | NOT APPLICABLE | No model or recommendation/classifier behavior was changed. |

No model assets, evaluation splits, or classifier code were modified.
