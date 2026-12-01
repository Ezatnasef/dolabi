# Dataset Quality Report

## Classification

| Metric | Result |
|---|---:|
| Prepared training/validation images | 3,409 |
| Train | 3,068 |
| Validation/production holdout | 341 |
| Source archive extracted images | 3,781 |
| Source test images | 372 |
| App labels | 6 |
| Existing seed-42 candidate split train/val/test | 2,454 / 614 / 341 |
| Newly generated manifest seed-42 from `dolabi_app/ml/dataset` train/val/test | 2,383 / 508 / 518 |

## Per-app label balance

| Label | Train | Holdout |
|---|---:|---:|
| accessories | 123 | 14 |
| bottoms | 782 | 86 |
| dresses | 241 | 32 |
| outerwear | 184 | 24 |
| shoes | 198 | 26 |
| tops | 1,540 | 159 |

The holdout is a fixed frozen baseline and must not be regenerated.

The actual SHA-256 audit of `dolabi_app/ml/dataset` found 3,409 valid images,
0 corrupt images, 0 unsupported modes, and 0 exact duplicate groups.
The official source split audit found 3,781 valid images, 0 corrupt images,
0 unsupported modes, and 0 exact duplicate groups across train, validation,
and test. A perceptual average-hash check reported 3,268 groups at Hamming
threshold 3; these are candidates for manual/quarantine review, not silently
deleted files.

The seed-42 script generated a new manifest from 3,409 inputs:
2,383 training, 508 validation, and 518 test. It is a manifest for development
experimentation and is separate from the frozen production 341-image holdout
and the repository's existing 2,454/614/341 candidate split.

## Quality checks

Automated duplicate, near-duplicate, corrupted-image, split-leakage, and
mask-dimension checks require the dataset scripts in `ai/datasets/scripts`.
The repository currently has no trustworthy labeled recommendation dataset and
no broad paired virtual-try-on person/garment/mask dataset.
