# Dolabi AI Dataset Master Report

## Scope and evidence standard

This report inventories datasets and dataset-like artifacts found in the
repository on 2026-12-02. A source URL or upstream model reference is not proof
that a dataset was downloaded or used. The categories below distinguish
measured evidence from candidate sources:

1. **USED IN TRAINING**
2. **USED IN VALIDATION**
3. **USED IN TEST**
4. **TRIED BUT NOT USED**
5. **PROPOSED – NEVER USED**
6. **INFERENCE / BENCHMARK ONLY**
7. **NOT VERIFIED**

Large datasets are referenced in place rather than copied. Split counts are
only stated where files or a checked-in manifest support them. The 92.38%
EfficientNet-B0 value is reported in an existing validation report, but its
original training notebook, candidate weights, predictions, and run logs were
not found in the current repository or Git history searched for this audit.

## Dataset comparison

| AI Component | Dataset | Actual Status | Used For | Sample Count | Train | Validation | Test |
|---|---|---|---|---:|---:|---:|---:|
| Classification | Fashion Product Images Small / Clothing Dataset Small prepared subset | **USED IN TEST** for the reported fixed 341-image cohort; model-specific training use **NOT VERIFIED** | Production baseline and frozen candidate TFLite evaluation, per report | 3,781 available split images | 3,068 present; training use by a particular model not verified | 341 present; candidate report identifies this cohort as its test set | 372 present in the source split; candidate report separately evaluates 341 matching the source validation cohort |
| Classification | Fashion Product Images Small augmented training artifact | **NOT VERIFIED** | Training-only augmentation output exists; no model-consumption log found | 3,068 generated files | 3,068 files present | 0 | 0 |
| Classification | EfficientNet-B0 experiment's original training/validation data | **NOT VERIFIED** | The report evaluates a frozen TFLite artifact; original model-development split is not tied to that artifact | Unknown | Unknown | Unknown | 341 reported test images |
| Classification | Fashion Product Images Dataset (Full), DeepFashion, DeepFashion2, Fashion-MNIST, “Clothing Dataset Full” (name only) | **PROPOSED – NEVER USED** in this repository evidence | Future data candidates; no local dataset or usage artifact found | Not downloaded / unknown | — | — | — |
| Recommendation | Dolabi synthetic human-review candidate CSV | **TRIED BUT NOT USED** as labeled ML data | Rule-based and experimental candidate review fixture | 42 rows / 11 scenarios | N/A | N/A | N/A |
| Recommendation | Polyvore Outfits, Maryland Polyvore, FashionRec | **PROPOSED – NEVER USED** in this repository evidence | Candidate recommendation datasets only | Not downloaded / unknown | — | — | — |
| CatVTON | Dolabi local person/garment/manual-mask QA case | **INFERENCE / BENCHMARK ONLY** | Input-package and mask QA; fresh CatVTON inference is not verified | 1 person + 1 garment + 1 mask | N/A | N/A | 1 QA input case |
| CatVTON | Historical 10-case Kaggle output batch | **INFERENCE / BENCHMARK ONLY**; input provenance **NOT VERIFIED** | Existing output images and CSV report; not a training dataset | 10 reported cases; 10 output PNG files present | N/A | N/A | 10 reported inference cases |
| CatVTON | VITON-HD, DressCode | **PROPOSED – NEVER USED** by the Dolabi workflow based on local evidence | Upstream benchmark references; no local dataset or Dolabi training run found | Not downloaded / unknown | — | — | — |

“—” means no split is asserted. Recommendation and CatVTON do not have
project-owned Train/Validation/Test datasets; no artificial partitions have
been created.

## Classification dataset details

The prepared source dataset is Fashion Product Images Small, also referred to
in the repository as Clothing Dataset Small:

- Source: <https://www.kaggle.com/datasets/paramaggarwal/fashion-product-images-small>
- Source version: no immutable revision recorded; Kaggle metadata checked
  2026-12-01 and reported last update 2019-04-26.
- License: Kaggle metadata reported MIT at the same check date; retain
  attribution to Param Aggarwal and verify terms before redistribution.
- Downloaded locally: prepared image files are present. Original acquisition
  date and download record are missing.
- Local split path: `ai/datasets/classification/splits/`.
- Dataset manifest: `ai/datasets/manifests/official_app_label_mapping.json`
  and `ai/deliverables/01_clothing_classification/dataset/classification_dataset_manifest.json`.
- Source labels: `dress`, `hat`, `longsleeve`, `outwear`, `pants`, `shirt`,
  `shoes`, `shorts`, `skirt`, `t-shirt`.
- App mapping: dress→dresses, hat→accessories, longsleeve/shirt/t-shirt→tops,
  outwear→outerwear, pants/shorts/skirt→bottoms, shoes→shoes.
- The production result remains **289/341 = 84.75%**. The production report
  names its 341-image directory `ml/dataset/validation`; the later candidate
  evaluation calls the same-hash 341-image cohort its test set. Preserve this
  split-name discrepancy rather than silently relabeling it.

The current source split has 3,068 train, 341 validation, and 372 test images.
The exact counts by app label and source label are in
`01_clothing_classification/manifests/split_counts.csv`. Data preparation and
training-only augmentation are described in the existing dataset reports.
This proves that data and an augmentation artifact are present; it does not
prove which specific model training run consumed them. The split seed and
stratification/grouping method for the 3,068/341/372 source split are not
recorded in its manifest.

The EfficientNet-B0 report gives **315/341 = 92.38%** for its frozen TFLite
evaluation and **18/32 = 56.25%** on Dresses. It also says the 341 candidate
test images match the source `ml/dataset/validation` cohort. It does not
establish which training or validation split produced the frozen model.
Separate candidate split manifests in the repository use different counts
(2,454/614/341 in an older report and 2,383/508/518 in
`classification_split_seed42.json`); neither has evidence tying it to the
92.38% TFLite artifact. Do not treat either as the EfficientNet training
split.

## Recommendation datasets

The production recommender is a rule-based engine, not a trained ML model.
There is no real interaction, outfit, or human relevance-label dataset in the
repository. The 42-row CSV at
`ai/datasets/recommendation/evaluation/DOLABI_RECOMMENDATION_HUMAN_REVIEW.csv`
contains synthetic review candidates across 11 scenarios, including 14
production-rule and 28 experimental-generator rows. It contains zero human
relevance labels and zero human notes, so it is not ground truth and is not
used to claim ranking quality.

Polyvore Outfits, Maryland Polyvore, and FashionRec were not found as local
data, manifests, download logs, or evaluation artifacts. No source URL or
license record for these candidates is present in the repository; their
availability and redistribution terms remain unverified.

## CatVTON datasets and inference inputs

CatVTON is used as a pinned pretrained inference workflow; the Dolabi project
does not train CatVTON. The local QA input is
`ai/deliverables/03_virtual_try_on_catvton/dataset/qa_case/`:

- Person: 960×1242.
- Garment: 960×720.
- Manual mask: 960×1242, values restricted to 0 and 255; white means replace,
  black means preserve.
- The QA manifest says this is not the historical Kaggle input set and that
  fresh inference is not verified.

The historical output folder
`ai/catvton/outputs/2026-11-29-results/` contains ten PNG outputs and
`catvton_report.csv`, which reports ten successes. Those are present artifacts,
but their input dataset, original Kaggle run provenance, and association with
the current QA case are not independently established. The report therefore
records them as benchmark/inference artifacts, not as verified performance
of a reproducible current run.

VITON-HD and DressCode are referenced by the local CatVTON utility as
upstream-style dataset options, but no dataset files, download manifests, or
Dolabi training records were found. They are not represented as Dolabi
training data.

Pinned model references remain in
`ai/deliverables/03_virtual_try_on_catvton/model/catvton_model_references.md`:
CatVTON source `24a6952918a8c6168b89ae32ad61e7e447e3987b`, weights
`2969fcf85fe62f2036605716f0b56f0b81d01d79` under
`mix-48k-1024/attention`, SD inpainting base
`8a4288a76071f7280aedbdb3253bdb9e9d5d84bb`, and VAE
`31f26fdeee1355a5c34592e401dd41e45d25a493`.

## Evidence index

| Evidence | Path |
|---|---|
| Component-specific classification inventory and split table | `01_clothing_classification/DATASET_REPORT.md` |
| Classification machine-readable inventory | `01_clothing_classification/manifests/dataset_inventory.json` |
| Recommendation dataset inventory | `02_outfit_recommendation/DATASET_REPORT.md` |
| CatVTON dataset and inference sample inventory | `03_virtual_try_on_catvton/DATASET_REPORT.md` |
| Required audit with statuses and blockers | `DATASET_AUDIT_REPORT.md` |
| EfficientNet-B0 reconstruction notebook | `../01_clothing_classification/notebook/Dolabi_EfficientNetB0_92_38_Experiment.ipynb` |
