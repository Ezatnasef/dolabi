# Clothes Classifier Improvement Report

## Scope and constraints

This phase was limited to classifier improvement only.

- The shipped production model was kept unchanged.
- Experimental models were trained in a separate directory under `ml/experiments/classifier_candidates`.
- All candidates used the same leakage-safe train/validation/test split.
- The test set was never used for training or hyperparameter tuning.
- The goal was to measure whether any experimental candidate is strong enough to justify replacement or augmentation of the current deployment baseline.

## Production baseline (deployment truth)

The current shipped TFLite model was evaluated directly on the fixed holdout set using the actual exported model behavior (`assets/models/dolabi_clothing_classifier.tflite`).

Source: `assets/models/validation-report.json`

- Total images: 341
- Correct predictions: 289
- Test accuracy: 84.75%
- Error rate: 15.25%

Per-class results:

| Class | Images | Correct | Accuracy | Precision | Recall | F1 |
|---|---:|---:|---:|---:|---:|---:|
| tops | 159 | 142 | 89.31% | 85.54% | 89.31% | 87.38% |
| bottoms | 86 | 71 | 82.56% | 95.95% | 82.56% | 88.75% |
| dresses | 32 | 18 | 56.25% | 66.67% | 56.25% | 61.02% |
| outerwear | 24 | 21 | 87.50% | 58.33% | 87.50% | 70.00% |
| shoes | 26 | 25 | 96.15% | 96.15% | 96.15% | 96.15% |
| accessories | 14 | 12 | 85.71% | 100.00% | 85.71% | 92.31% |

The critical weak point is the `dresses` class. It is the lowest-performing key class and is heavily confused with `tops`.

## Why Dresses is underperforming

The confusion matrix for the production model shows the pattern clearly:

- `dresses`: 12 misclassified as `tops`
- `dresses`: 2 misclassified as `bottoms`
- `dresses`: 0 misclassified as `outerwear`, `shoes`, or `accessories`

This suggests a systematic overlap between dresses and tops. In practice, the model is likely relying on strong silhouette cues and color/texture features, while images of dresses that have a top-like appearance or are partially occluded are being pushed toward the top class.

Further likely causes include:

1. Class imbalance and limited minority-class support.
2. Insufficient diversity of dress poses, silhouettes, and styling variations.
3. Visual overlap between dresses and tops.
4. Data quality issues such as inconsistent labeling, duplicates, and borderline examples.
5. The current architecture is smaller and less likely to capture fine-grained fashion distinctions than newer backbones.

## Experimental setup

The experimental benchmark was run using the same train/validation/test split for each model. The experimental split used a fixed random seed and no cross-leakage between folds.

Experimental candidates:

- MobileNetV3Small
- MobileNetV3Large
- EfficientNet-B0

All models were evaluated on the same test set of 341 images.

## Candidate comparison (same test set)

| Model | Test accuracy | Macro F1 | Dresses accuracy | Dresses F1 | TFLite size |
|---|---:|---:|---:|---:|---:|
| Production TFLite baseline | 84.75% | not reported in baseline summary | 56.25% | 61.02% | baseline shipped model (unchanged) |
| MobileNetV3Small (experimental) | 88.27% | 83.72% | 43.75% | 60.87% | 1.06 MB |
| MobileNetV3Large (experimental) | 92.08% | 90.23% | 62.50% | 72.73% | 3.13 MB |
| EfficientNet-B0 (experimental) | 92.96% | 91.73% | 59.38% | 73.08% | 4.34 MB |

### Important interpretation

- MobileNetV3Large improved total accuracy from 84.75% to 92.08% on the same test set.
- EfficientNet-B0 improved total accuracy to 92.96%.
- However, the dresses class remains the weak point:
  - MobileNetV3Large dresses accuracy: 62.50%
  - EfficientNet-B0 dresses accuracy: 59.38%
  - Production baseline dresses accuracy: 56.25%

Even the best experimental candidate still falls far short of the project target of 90%+ for the dresses class and overall model quality.

## Confusion pattern by candidate

### MobileNetV3Large

- Dresses correctly predicted: 20 / 32
- Dresses misclassified as tops: 10 / 32
- Dresses misclassified as bottoms: 2 / 32

This remains a systematic dress-vs-top confusion pattern.

### EfficientNet-B0

- Dresses correctly predicted: 19 / 32
- Dresses misclassified as tops: 12 / 32
- Dresses misclassified as bottoms: 1 / 32

This is slightly worse than MobileNetV3Large on the dresses class even though total accuracy is higher.

## Model size and deployment trade-offs

| Model | Relative size | Deployment impact |
|---|---|---|
| Production baseline | Smallest known shipped model | Safe and stable for app deployment |
| MobileNetV3Small | 1.06 MB | Lightweight, but dresses accuracy regressed in the experimental run |
| MobileNetV3Large | 3.13 MB | Better accuracy, but larger footprint and potentially more latency |
| EfficientNet-B0 | 4.34 MB | Highest accuracy overall, but also largest and not clearly justified by the dresses-class gap |

The higher-performing candidates are viable benchmarking improvements, but not yet strong enough to justify replacing the production classifier without a more targeted dress-focused intervention.

## Data quality and label audit findings

The current evidence suggests the project should inspect the following before any replacement decision:

1. Duplicate or near-duplicate images within dress samples.
2. Label inconsistencies between `dresses` and `tops`.
3. Borderline cases where a dress image visually resembles a shirt or blouse.
4. Class imbalance in the minority class.
5. Inconsistent crop framing or clothing-only view quality.
6. Overrepresentation of lower-variance dress styles in the training data.

These are the main reasons a generic backbone can still fail on dresses even when total accuracy improves.

## Decision

### Recommendation: augment, do not replace yet

The evidence supports the following conclusion:

- `MobileNetV3Large` and `EfficientNet-B0` are both stronger overall classifiers than the shipped model on the same test set.
- However, none of the candidates reaches the project’s target threshold for the critical `dresses` class.
- The dresses class remains the bottleneck and the best candidate still behaves like a top/dress confusion problem rather than a solved clothing classification task.

Therefore, the justified decision for this phase is:

- Do not replace the production TFLite model yet.
- Do augment the classifier effort with a targeted dress-focused improvement pipeline.
- Keep the production model untouched and run further experiments on a separate experimental path.

## Recommended next step

The next classifier improvement should focus on dress-specific recovery rather than a broad architecture swap alone.

Recommended plan:

1. Audit the dresses subset for duplicates, mislabeled examples, and ambiguous samples.
2. Increase diversity in dress imagery, especially by pose and silhouette variation.
3. Apply balanced sampling or class-weighted training to improve minority flows.
4. Evaluate a dress-specialized head or two-stage pipeline:
   - Stage 1: standard classifier
   - Stage 2: dedicated `dress-vs-top` refinement head or boundary classifier
5. Re-run all comparisons on the exact same leakage-safe split and report the final test metrics only.
6. Only consider replacing or augmenting the production model if the resulting candidate exceeds the target threshold on the same holdout set with acceptable latency and footprint.

## Conclusion

The evidence does not justify replacing the current TFLite classifier yet. The strongest experimental candidate is better overall, but the dresses class still remains below the required level. The most defensible next move is a targeted augmentation strategy, not a production swap.

This phase is complete and no production model files were modified.
