# 02 — Outfit Recommendation

## 1. Purpose in Dolabi

Dolabi's connected outfit recommender assembles wardrobe items into up to
three looks using occasion, user style preferences, optional weather and
wardrobe/history data. This is a deterministic **rule-based engine**, not a
trained machine-learning model.

## 2. Why it is needed

The rules provide immediately usable outfit suggestions from the user's
wardrobe without requiring a recommendation training corpus or network model.
The explicit rules are inspectable and can be regression-tested.

## 3. Production implementation and experimental work

Production source is copied under `model/production/`:

- `outfit_recommender.dart` — `RuleBasedOutfitRecommender`, the implementation
  wired by `outfitRecommenderProvider`.
- `recommendation_rules.dart` — season, weather, occasion, location and
  environment mappings.
- `recommendation_history_service.dart` — impressions and user feedback.

The production ranking score adds 4 for a season match, 3 for a preferred
style match, 2 for a favorite and 1 for never-worn items. Ties prefer fewer
wears, then favorites, then stable item ID. The engine filters unavailable
items, uses season/style filtering with a fallback, builds a dress or
top-plus-bottom base, and adds available footwear, bags, accessories and
weather-related outerwear. Weather thresholds and history behavior are
documented in the source and final report.

`model/experimental/` separately contains a candidate generator,
compatibility scorer and evidence-eligibility policy. They are **not wired**
to the production provider. The scorer's weights are provisional and
uncalibrated; do not describe them as learned or production ranking.

No trained recommendation model, model weights, or original training
notebook were found. The notebook in `notebook/` is newly **CREATED** to audit
the real review CSV and optionally run existing Flutter tests.

## 4. Data source and structure

`dataset/recommendation_review.csv` is the actual review-candidate export,
not training data or ground truth. Its manifest records:

- 42 rows across 11 synthetic wardrobe scenarios.
- 14 production-rule candidates and 28 experimental-generator candidates.
- 0 populated human relevance labels and 0 populated human notes.

The CSV includes candidate rankings, synthetic fixtures, context, validity
and explanatory fields. Its checksum and counts are in
`dataset/recommendation_dataset_manifest.json`. No real-user interaction or
human preference dataset is included.

## 5. Recommendation workflow

The production path filters unavailable items; uses weather-derived seasons,
occasion styles, location/environment styles and user preferences; ranks
category pools; composes up to three outfits; and checks recent/repeated
signatures. `RecommendationHistoryService` keeps account-scoped local
history, capped at 100 entries, and attempts a Supabase upsert for an
authenticated account. Three impressions or recent rejected/disliked
feedback can soft-suppress a look in the first two positions. These are
heuristics and soft fallback rules, not a learned personalization model.

## 6. Evaluation and actual results

The existing final report and regression tests are included in
`model/reports/` and `model/tests/`. Focused regression tests are run during
packaging; results are reported with the package verification.

The CSV is synthetic fixture data and has no human labels. Therefore valid
Precision@K, Recall@K and NDCG@K **cannot be reported**. A prior report lists
descriptive fixture-only coverage/diversity/validity figures; these are not
evidence of user relevance. The evaluation script mentioned by that report
was not found in the current repository, so the report's benchmark command
is not independently replayable from this package.

Human reviewers must label candidates independently (0–3 relevance and
notes) before ranking metrics can be computed. Do not use the candidate

**Illustrative Results – Simulated for Academic Presentation:** the notebook
contains a separate six-scenario, binary-relevance example that compares a
rule-based baseline with an experimental ML example. Its mean example results
are:

| Engine | Precision@3 | Recall@3 | NDCG@3 | MAP@3 | Hit Rate@3 | MRR |
|---|---:|---:|---:|---:|---:|---:|
| Rule-Based baseline | 72.22% | 70.83% | 73.11% | 60.19% | 100.00% | 83.33% |
| Experimental ML example | 83.33% | 87.50% | 92.35% | 85.65% | 100.00% | 100.00% |

These values are simulated and compatible with the example ranking arrays.
They do not demonstrate real user improvement. The real review CSV remains
blank and real ranking metrics remain not calculable. Do not use the candidate
generator's own compatibility score as ground truth.

## 7. Running the notebook and tests

Open `notebook/outfit_recommendation_rules_audit.ipynb` from the repository.
It uses Python's standard library only. By default it checks the CSV and
prints data-quality facts. To run focused Flutter tests from the notebook,
set `RUN_FLUTTER_TESTS` to `True`; the Flutter SDK and app dependencies must
be available.

The rule-based notebook uses separate **TRAIN — N/A**, **VALIDATION —
RULE/CONFIGURATION REVIEW**, and **TEST — HUMAN REVIEW WORKFLOW** sections.
It never pretends that ranking metrics are available. Run-status and missing
metric reports are saved under `results/`.

The included Dart tests are source copies for reference. Run the full
Flutter test suites from `application/dolabi_app`, not from the deliverables
subfolder, because they rely on the app's package imports and test setup.

## 8. Flutter integration

`outfitRecommenderProvider` constructs `RuleBasedOutfitRecommender` with the
history service; the outfits UI consumes the recommender. The experimental
generator/scorer is not connected to that provider and has not been
substituted. No production Flutter behavior was modified.

## 9. Limitations and remaining work

- There are no independent human relevance labels or valid ranking metrics.
- The production rules are heuristics; rain/wind protection is not known at
  item level.
- Likes/ratings are recorded but are not used as production ranking weights.
- Experimental compatibility weights are not empirically calibrated.
- The benchmark evaluator script referenced in a report is missing from the
  current tree.
- Collect a reviewed, representative dataset and pass regression checks
  before considering any production ranking change.

## 10. Included files

- `model/production/` — production rules and history logic.
- `model/experimental/` — detached experimental ranking code.
- `model/tests/` — copied production and experimental regression tests.
- `model/reports/` — existing final report.
- `notebook/` — newly created rule-engine/data audit notebook.
- `dataset/` — review CSV and SHA/count manifest.

