# Dataset Splits

The production holdout remains unchanged at 341 images.

The authoritative extracted source split has been copied into
`ai/datasets/classification/splits`:

| Split | Count |
|---|---:|
| train | 3068 |
| validation | 341 |
| test | 372 |

The mapping manifest is
`ai/datasets/manifests/official_app_label_mapping.json`.

The existing reproducible candidate split in
`dolabi_app/ml/experiments/classifier_candidates/dataset_split/split_summary.json`
uses seed 42 and is 70/15/15 at the prepared-set level:

| Split | Count |
|---|---:|
| Train | 2,454 |
| Validation | 614 |
| Test | 341 |

Any future split must:

1. Start only after filtering and splitting originals.
2. Preserve product/item groups.
3. Keep exact and perceptual duplicates in one split.
4. Never augment before splitting.
5. Augment train only.
6. Preserve the production 341-image holdout unchanged.
