# Augmentation Config

Training images only:

| Transformation | Initial setting |
|---|---|
| Horizontal flip | 0.50 |
| Rotation | +/-10 degrees |
| Translation | up to 5% |
| Brightness | +/-15% |
| Contrast | +/-15% |
| Saturation | +/-10% |
| Mild noise | small controlled probability |
| Mild blur | small controlled probability |
| Random resized crop | preserve main garment |

The production holdout and validation data must not be augmented.
The initial seed is 42 and must be saved in the generated manifest.
