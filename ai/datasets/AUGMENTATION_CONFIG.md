# Augmentation Config

Augmentation runs only on the original training split, after train/validation/test
separation. Validation, test, and the frozen production holdout are not modified.

The reproducible command from the repository root is:

```powershell
python ai\datasets\scripts\augment_training.py ai\datasets\classification\splits\train `
  --output ai\datasets\classification\augmented\train_seed_42 --seed 42
```

Install the pinned script dependencies with:

```powershell
python -m pip install -r ai\datasets\requirements.txt
```

Implemented transformations:

| Transformation | Initial setting |
|---|---|
| Horizontal flip | 0.50 |
| Rotation | +/-10 degrees |
| Translation | up to 5% in each axis |
| Brightness | +/-15% |
| Contrast | +/-15% |
| Saturation | +/-10% |
| Gaussian noise | probability 0.15; standard deviation 8; blended at 4% |
| Gaussian blur | probability 0.15; radius 0.1-0.8 |
| Random resized crop | disabled; no verified garment masks are available to
  guarantee that a crop preserves the complete garment |

Each image receives a stable seed derived from seed 42 and its relative path.
The output contains one augmented image per original image and an
`augmentation_manifest.json` with per-class counts, source/output SHA-256
hashes, per-image seeds, configuration, and library versions. Re-running into a
non-empty output directory is rejected to avoid mixing runs.
