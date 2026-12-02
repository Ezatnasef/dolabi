# Virtual Try-On (CatVTON) Dataset Report

## Model use

CatVTON is a pretrained model used for inference in this project. Dolabi does
not train CatVTON, and no Dolabi CatVTON training dataset or training run was
found. Do not create training splits for pretrained-model inference.

## Dataset and sample inventory

| Dataset / sample set | Category | Source/version | Downloaded / local path | Count, inputs and labels | License | Evidence and actual use |
|---|---|---|---|---|---|---|
| Dolabi synthetic/manual-mask QA case | **INFERENCE / BENCHMARK ONLY** | Project QA package dated 2026-11-29; not an upstream benchmark | Person, garment, mask and package at `ai/catvton/inputs/DOLABI_CATVTON_QA_20261129/`; copies referenced under `ai/deliverables/03_virtual_try_on_catvton/dataset/qa_case/` | One person image 960×1242; one garment 960×720; one mask 960×1242; mask values 0/255; white replaces clothing, black preserves | Person/garment provenance and reuse terms are not verified; do not redistribute beyond project use without consent/rights review | `ai/deliverables/03_virtual_try_on_catvton/dataset/qa_case/QA_CASE_MANIFEST.json` says local synthetic QA case, not historical Kaggle input, and fresh inference is not verified. |
| CatVTON historical 10-case Kaggle output batch | **INFERENCE / BENCHMARK ONLY**; input provenance **NOT VERIFIED** | Historical report at `ai/catvton/outputs/2026-11-29-results/catvton_report.csv`; immutable Kaggle run ID not recorded | Ten output PNGs, a CSV and contact sheet present at `ai/catvton/outputs/2026-11-29-results/`; output ZIP includes ten images and report | CSV reports 10/10 `SUCCESS`; reported average time is 121.01 seconds; peak allocated 4.14 GiB and reserved 5.64 GiB per case | Input and output content rights/provenance not verified | Output PNGs are present and file hashes can be recalculated. CSV and notebook output are historical evidence, but source inputs/run provenance are not independently established. Treat performance values as historical report values, not a current verified benchmark. |
| VITON-HD | **PROPOSED – NEVER USED** by Dolabi | [Upstream implementation](https://github.com/shadow2496/VITON-HD); source dataset revision not pinned | No local dataset or download record found | Unknown; no Dolabi split | Not verified from local records; review source/data terms | No dataset files, benchmark manifest or Dolabi training run found. |
| DressCode | **PROPOSED – NEVER USED** by Dolabi | [Upstream project](https://github.com/aimagelab/dress-code); source dataset revision not pinned; referenced by `ai/catvton/inputs/DOLABI_CATVTON_QA_20261129/catvton_utils.py` | No local dataset or download record found | Unknown; no Dolabi split | Not verified from local records; review source/data terms | The utility constructs a `DressCode-1024` path, but no dataset files or evaluation record were found. Code support is not evidence of download or use. |
| Any other CatVTON dataset | **NOT VERIFIED** | No additional local source was identified | No verified data | Unknown | Unknown | No other CatVTON training/benchmark dataset was evidenced. |

## Inference sample and QA integrity

The packaged QA case is an input/mask validation case, not evidence that
CatVTON inference completed. Its manifest records SHA-256 values for the
person, garment, and mask, plus dimensions and mask semantics. The deliverable
copy explicitly notes that its hashes do not match the historical report's
input fingerprints.

The ten historical outputs exist as files, and `catvton_report.csv` records
ten successful rows with outputs `tryon_01.png` through `tryon_10.png`. Their
file sizes and SHA-256 values were independently recalculated and match
`manifests/inference_samples.json`. The original corresponding person/garment
inputs and an immutable remote notebook/run identifier were not verified in
this audit. Therefore, the historical success and runtime numbers are report
evidence only; this package does not claim a fresh or independently
reproduced CatVTON run.

## Pinned model references

Model revision references are not dataset records and are not copied weights:

| Component | Pin |
|---|---|
| CatVTON source | `24a6952918a8c6168b89ae32ad61e7e447e3987b` |
| CatVTON weights | `2969fcf85fe62f2036605716f0b56f0b81d01d79`, subfolder `mix-48k-1024/attention` |
| SD inpainting base | `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb` |
| Approved VAE | `31f26fdeee1355a5c34592e401dd41e45d25a493` |

Full repository links and license notes are in
`ai/deliverables/03_virtual_try_on_catvton/model/catvton_model_references.md`.
No model weights are bundled. Ordinary inference uses the pinned pretrained
model and does not require training.

## Machine-readable manifests

- Dataset inventory: `manifests/dataset_inventory.json`.
- Inference cases and outputs: `manifests/inference_samples.json`.
- No train/validation/test split manifest is provided because this component
  performs inference and no Dolabi training dataset was found.
