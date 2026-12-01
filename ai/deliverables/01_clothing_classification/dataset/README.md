# Classification dataset package

The original 3,781-image prepared subset is available at
`ai/datasets/classification/splits/` and is intentionally not duplicated in
this folder. The source and MIT license metadata are documented in
`DATASET_CATALOG.md` and `DATASET_SOURCE_LINKS.md`.

`classification_dataset_manifest.json` is the package manifest: it contains
all split-relative filenames, the source-to-app label mapping, split counts,
file sizes and SHA-256 values. The train/validation/test counts are
3,068/341/372. No files are synthesized by this manifest.

Preprocessing sources are under `scripts/`. The augmented training images are
not copied; `manifests/augmentation_manifest.json` records their original
paths and source/output checksums. Their repository location is
`ai/datasets/classification/augmented/train_seed_42/`.
