# Real-world outfit evaluation

## Dataset status and provenance

`build_compatibility_dataset.py` reads only the existing
`clothing-dataset-small` source documented in [`DATASET.md`](DATASET.md). That
source is published as CC0, but image attribution/provenance remains linked to
the upstream repository. The generated benchmark is local research data, not
production wardrobe data. Kaggle iMaterialist/Fashion Product Images are not
included because their permissions for this use have not been independently
verified.

The generated `benchmark-data/` files contain paths and hashes, not copied
images. Exact duplicate bytes are deduplicated before splitting. Split
assignment hashes image content with fixed seed `20261106`, so an image and
its duplicate cannot cross `train`, `validation`, and `test`. There are no user
records in this dataset; user-level separation is therefore not applicable.
Because near-duplicate detection is not implemented, visually near-identical
images may still leak across splits and must be checked before interpreting
results.

Generated pairs are **annotation candidates only**. The builder never labels
compatibility, color harmony, style consistency, occasion suitability, or
seasonal suitability. Empty fields are intentional. Candidate generation is
category-aware solely to construct top+bottom and shoes+outfit examples; it
does not use Dolabi's scoring/rules to create labels.

## Human review protocol

1. Two reviewers independently assess each pair, blinded to model scores and
   the production recommender's ranking.
2. Record compatible / incompatible, overall relevance (0–3), and separate
   color, style, occasion, and seasonal suitability ratings (1–5). Use the
   scenario context in the row; mark "cannot judge" in rationale rather than
   guessing.
3. An adjudicator resolves disagreement before test labels are frozen.
4. Do not tune thresholds or prompts on the test split. Compatibility
   thresholds are selected on validation labels only.
5. Keep all candidates involving an image in its single image-level split.
   Export no personal wardrobe images or identifiers.

`human-annotations.csv` includes independent reviewer and adjudication
columns. Do not publish a result until test annotations are complete and the
`review_status` is audited.

## Current recommender baseline

The Dart runtime harness `tool/benchmark_recommender.dart` invokes the exact
`RuleBasedOutfitRecommender` implementation used by the app across 32 fixed
occasion/weather contexts. It reports runtime measurements and generated
outfit IDs. The service currently includes a fixed 450 ms asynchronous delay;
the report explicitly includes it, so it is an end-to-end UI-path measure, not
pure CPU inference latency.

Recommendation quality metrics are **pending**: there are no independent
human relevance/compatibility annotations or user acceptance observations in
the repository. The baseline report must retain null metrics rather than
claiming zero or inventing labels. The deterministic fixture is not a user
wardrobe and cannot establish real-world acceptance, color harmony, or
occasion suitability.

## Evaluation metrics and input contract

`recommendation_evaluation.py` consumes the human annotation CSV plus a
model-output CSV with `candidate_id`, `score`, `compatibility_score`,
`latency_ms`, `repeated`, and optional `model`. Relevance is graded 0–3;
top-3 acceptance is the share rated at least 2. It reports Precision@3,
Recall@3, NDCG@3, Hit Rate@3, MRR, compatibility accuracy, occasion/weather
breakdowns, repetition rate, and latency. Empty/missing labels remain null.

Compatibility calibration is performed from validation rows only. A
test-only score file cannot set its own threshold.

## Commands

Build the candidate pool and annotation CSV:

```powershell
python build_compatibility_dataset.py `
  --dataset-root dataset `
  --output-dir benchmark-data `
  --seed 20261106
```

Measure the current production Dart engine (requires Flutter/Dart dependencies):

```powershell
dart run tool/benchmark_recommender.dart `
  ml/benchmark-data/reports/dolabi-baseline-runtime.json
```

Evaluate once independent annotations and a model score file are available:

```powershell
python recommendation_evaluation.py `
  --annotations benchmark-data/human-annotations.csv `
  --predictions benchmark-data/predictions/current_recommender.csv `
  --model-name current_recommender `
  --output benchmark-data/reports/current-recommender-test.json
```

Run metric tests:

```powershell
python -m unittest -v test_recommendation_evaluation.py test_fashionclip_benchmark.py
```

## FashionCLIP comparison decision

FashionCLIP must be evaluated on the same frozen image, query, and human-rated
pair splits. Image/text similarity is retrieval evidence only; compatibility
requires the independent human labels above. No valid FashionCLIP-vs-Dolabi
quality comparison can be claimed until those labels and compatible candidate
scores exist. No model is approved for production integration at this stage.
