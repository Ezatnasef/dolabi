# Dataset Quality Report

## Classification source splits

The locally prepared Fashion Product Images Small subset contains 3,781
verified images. Its original train/validation/test assignment is preserved.

| Split | Images | Integrity |
|---|---:|---|
| Train | 3,068 | Valid; source labels mapped to six app labels |
| Validation | 341 | Valid; unchanged |
| Test | 372 | Valid; unchanged |
| **Total** | **3,781** | **0 corrupt; 0 unsupported modes; 0 exact-duplicate groups** |

### Training class distribution

| App label | Original train | Augmented train |
|---|---:|---:|
| accessories | 123 | 123 |
| bottoms | 782 | 782 |
| dresses | 241 | 241 |
| outerwear | 184 | 184 |
| shoes | 198 | 198 |
| tops | 1,540 | 1,540 |
| **Total** | **3,068** | **3,068** |

The augmentation output is one generated image per original training image;
counts are listed separately and do not replace the originals. Source labels
are mapped through `ai/datasets/manifests/official_app_label_mapping.json`.

## Training-only augmentation

Output: `ai/datasets/classification/augmented/train_seed_42/`.

| Check | Result |
|---|---|
| Generated images | 3,068 |
| Valid/readable images | 3,068 |
| Corrupt images | 0 |
| Unsupported color modes | 0; all outputs RGB |
| Exact duplicate groups | 0 |
| Label mapping errors | 0 |
| Output dimensions | Match each corresponding source image |
| Source images modified | No |
| Validation/test/production holdout augmented | No |
| Manifest rows with source and output SHA-256 | 3,068 |
| Same-seed reproducibility smoke test | PASS; 34-image fixture, including seeded noise |

The production holdout remains unchanged at 341 images (289 correct, 84.75%).
The augmentation command, pinned dependencies, exact transforms, and seed
method are documented in `AUGMENTATION_CONFIG.md`; the generated
`augmentation_manifest.json` records per-image hashes and class counts.

## Existing prepared classifier subset and baseline

| Metric | Recorded result |
|---|---:|
| App-label prepared subset | 3,409 images |
| Train | 3,068 |
| Validation/production holdout | 341 |
| App labels | 6 |
| Production holdout accuracy | 289/341 (84.75%) |

An earlier candidate split manifest uses 2,454/614/341 images. A separate
seed-42 experiment manifest records 2,383/508/518. Neither replaces the
official 3,068/341/372 split or the frozen production baseline.

## Near duplicates and unresolved review

The source perceptual-hash report recorded 3,268 candidate groups at Hamming
threshold 3. These are review candidates, not confirmed duplicates; they have
not been manually quarantined. No originals were silently removed. The new
augmentation outputs were checked for exact duplicates, but a full human
near-duplicate review across original and augmented images remains **BLOCKED**
pending manual review.

## Provenance and license

Kaggle's public metadata currently identifies Fashion Product Images Small as
MIT-licensed and lists 44,000 products. The local prepared subset contains
3,781 images. The local acquisition date was not retained. The source page,
metadata check date, attribution, and this limitation are recorded in
`DATASET_SOURCE_LINKS.md` and
`ai/datasets/external_sources/licenses/fashion_product_images_small.md`.

## Recommendation and Virtual Try-On

- Recommendation review CSV: 42 candidate rows across 11 scenarios; 0 human
  relevance labels are populated. It is not ground truth and no ranking
  metric is claimed.
- Virtual Try-On: no broad, labeled, paired person/garment/mask dataset is
  present. The CatVTON/IDM-VTON notebooks are research workflows, not an
  automatically integrated dataset or hosted inference endpoint.
