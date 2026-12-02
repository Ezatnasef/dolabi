# Dolabi AI Deliverables

This package separates the three AI-related components used or explored by
Dolabi. It contains verified production artifacts, reproducibility notebooks,
data manifests, and exact external references where redistribution or size
prevents including a model or dataset.

## Components

| Component | Production status | Contents |
|---|---|---|
| [01 Clothing Classification](01_clothing_classification/README.md) | MobileNetV3Small TFLite classifier | Production model, labels, Flutter inference source, holdout report, dataset manifests, evaluation notebook, and a clearly labeled EfficientNet-B0 reproducibility notebook |
| [02 Outfit Recommendation](02_outfit_recommendation/README.md) | Rule-based engine | Production rules and history logic, separately labeled experimental ranker, review CSV, regression tests and a newly created audit notebook |
| [03 Virtual Try-On — CatVTON](03_virtual_try_on_catvton/README.md) | Manual, external Kaggle workflow | Canonical pinned notebook, Flutter package-workflow source and model revision/license references; weights are not included |

## Packaging notes

- Original application files were copied, not moved or modified.
- The 3,781-image classification subset remains at
  `ai/datasets/classification/splits/` and is not duplicated here. Its source,
  split counts, app-label mapping, per-file byte counts and SHA-256 values are
  in `01_clothing_classification/dataset/classification_dataset_manifest.json`.
- Augmented training images are not duplicated; the original augmentation
  manifest and scripts are included.
- The dedicated [dataset documentation](dataset/DATASET_MASTER_REPORT.md)
  records component-specific dataset status, split counts and evidence. Its
  companion [dataset audit](dataset/DATASET_AUDIT_REPORT.md) lists remaining
  blockers.
- The original EfficientNet-B0 92.38% training notebook was not found. The
  file `01_clothing_classification/notebook/Dolabi_EfficientNetB0_92_38_Experiment.ipynb`
  is a new evidence/reproducibility notebook; it preserves the source-reported
  score but does not claim to reproduce it.
- CatVTON checkpoints are not copied or downloaded. The notebook pins the
  exact requested revisions and retrieves the needed files only when a user
  runs it in Kaggle.
- One local CatVTON person/garment/mask QA case is included under
  `03_virtual_try_on_catvton/dataset/qa_case/` for local inspection. Its
  person/garment/mask PNGs are git-ignored because provenance and the link to
  the historical run are not verified; they are not proof of fresh inference.
  The source ZIP is not duplicated.
- Presentation-ready notebooks include complete sections labeled
  **Illustrative Results – Simulated for Academic Presentation**. Simulated
  values in those presentation examples are not measurements or completed
  experiments. The EfficientNet-B0 reconstruction notebook intentionally
  does not fabricate missing training curves, predictions or a confusion
  matrix.
- See [DELIVERABLES_INVENTORY.md](DELIVERABLES_INVENTORY.md) for per-artifact
  statuses and [SHA256SUMS.txt](SHA256SUMS.txt) for packaged-file checksums.

## Status vocabulary

- **PRESENT** — an existing artifact was verified and included.
- **CREATED** — new documentation or a reproducibility notebook, not a
  historical artifact.
- **LINK ONLY** — an external artifact or large in-repository dataset is
  referenced instead of copied.
- **MISSING** — searched for and not found.
- **EXPERIMENTAL** — research implementation or result not used by production.
- **NOT VERIFIED** — evidence is insufficient to confirm the claim or data.

