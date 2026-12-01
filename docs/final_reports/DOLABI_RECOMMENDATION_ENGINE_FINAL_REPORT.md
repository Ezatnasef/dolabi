# Dolabi Recommendation Engine — Final Report

## Decision

Keep the current production engine. It remains `RuleBasedOutfitRecommender`
from [outfit_recommender.dart](./dolabi_app/lib/core/services/outfit_recommender.dart),
provided by `outfitRecommenderProvider` and consumed by the outfits UI. The
candidate generator/scorer/eligibility policy are not connected to this
provider. Their output is compared safely with production output by the
human-review exporter; no feature flag or user-facing switch was added.
There is no human relevance dataset yet, so adopting a new ranking would be
unjustified.

## Current production pipeline

```text
wardrobe items + occasion + style/context + optional weather
    -> available-item filter (items in laundry excluded)
    -> season/style filtering with fallback to wardrobe when filters empty
    -> rank category pools by season, style, favorite, least-worn, stable ID
    -> construct up to three deterministic dress or top+bottom looks
    -> add available optional footwear/bag/accessories and weather layers
    -> suppress recent/repeated signatures in the first two result positions
    -> record impressions/feedback in account-scoped history
```

Occasions implemented include casual, university, work, business, formal,
wedding, sport, party, date, travel, prayer, dinner, family gathering,
interview, and graduation. Rule mappings select style families; they are
heuristics, not learned compatibility.

### Weather findings

`RecommendationRules` currently uses feels-like thresholds: below 16 C for
warm layers, at least 27 C for hot weather, below 10 C for the cold-weather
style family, and wind at or above 25 km/h for strong wind. Rain is identified
from the condition text. The new regression fix includes outerwear for strong
non-hot wind; hot windy weather does not gain a heavy layer. The engine can
fall back to wardrobe items when weather is unavailable. The weather provider
turns a weather exception into a null context, so callers do not get a
user-visible distinction between every weather failure and no weather.

Rain and wind resistance are not item-level data. The system must not claim
that arbitrary outerwear is waterproof or windproof. Humidity and day/night
temperature variation are not represented in the current request context.

### Eligibility and structural validity

The active engine filters `!item.isAvailable` items, where availability maps
to the laundry state. The experimental generator additionally rejects invalid
IDs and ambiguous duplicate IDs, enforces a dress-or-top-plus-bottom base,
and exposes eligibility decisions before its final cap. The scorer validates
unique IDs and one item per category slot. The active recommender has no
explicit tombstone/deleted-item rule; whether deleted rows are absent depends
on the repository result, and a dedicated deleted-item recommendation test was
not demonstrated.

The active path has its own composition logic rather than routing through the
experimental eligibility policy. This is a material integration gap, but
there is no evidence that silently connecting the experimental policy would
preserve current fallback behavior. Do not merge the two paths until candidate
quality is reviewed and fallback rules are agreed.

### Personalization, repetition, and explanations

- Production ordering uses season/style matching, favorites, and lower wear
  counts, with stable item ID as a tie-breaker.
- Likes, dislikes, ratings, selected/worn feedback are recorded by
  `RecommendationHistoryService`; current production ranking does not use
  likes or ratings as a score.
- History is locally scoped by account/guest key and capped at 100 entries.
  Remote upserts are attempted only when the configured account matches the
  authenticated Supabase user. Remote behavior was not verified.
- A look with three or more impressions is marked avoidable. Rejected/disliked
  looks are avoided within the three-day window. The production loop skips
  avoided signatures in its first two positions but can use a third-position
  fallback; this is soft avoidance, not a strict exclusion.
- Current production reason values are coarse (`rain`, `warm`, `cool`, `mild`)
  and are not a complete explanation of every ranking factor. Do not show
  “favorite” or “rarely worn” as a reason unless the UI verifies it affected
  that choice.

## Experimental ranking path

The detached [candidate generator](./dolabi_app/lib/core/services/outfit_candidate_generator.dart)
is deterministic and bounded; it removes unavailable/invalid/duplicate-ID
items, generates valid structural bases, applies scoring and evidence
eligibility, supports prior-signature avoidance, and diversifies its returned
set. The [compatibility scorer](./dolabi_app/lib/core/services/outfit_compatibility_scorer.dart)
uses provisional, uncalibrated weights: color 22, style 20, occasion 14,
season/weather 16, pattern 8, personalization 10 (total semantic weight 90).
Unavailable evidence is excluded rather than treated as zero. Occasion and
pattern evidence are explicitly unavailable without item-level metadata;
season/weather evidence does not establish rain/wind protection. These are
transparent heuristics, not ML-trained or scientifically validated weights.

## Regression and scenario coverage

The focused command passed **70 tests** across recommender, weather service,
recommendation history, candidate generation, compatibility scoring,
eligibility policy, and export. Covered cases include hot/non-hot strong wind,
rain, cold and moderate weather, no-weather fallback, unavailable laundry
items, occasion/style changes, structural bases, insufficient evidence,
duplicate IDs, candidate limits, history exclusion, stable ordering, and
invalid weather responses.

The fixed CSV contains **42 rows** for both engines and 11 scenarios:
hot casual, cold business, moderate strong wind, rainy university, indoor
wedding, no weather, limited wardrobe, large wardrobe, laundry-heavy,
favorite-heavy, and repeated history. Candidate IDs, fixture contents,
ranking, explanation/evidence, and validity fields are exported. All
`human_relevance_0_3` and `human_notes` values are blank.

## Benchmark status

Run:

```powershell
cd F:\Projects\Dolabi\dolabi_app
python ml\evaluate_recommendation_review.py --input ..\DOLABI_RECOMMENDATION_HUMAN_REVIEW.csv
```

The evaluator returns `pending_human_labels`. Precision@3, Recall@3, and
NDCG@3 are **null** because no scenario-engine ranking is fully labeled. The
following are descriptive fixture-only diagnostics, not evidence of
recommendation quality:

| Engine | Coverage | Diversity | Validity | Repetition |
|---|---:|---:|---:|---:|
| Production rule-based | 0.80 | 0.90 | 1.00 | 0.00 |
| Experimental generator | 0.84 | 0.5525 | 1.00 | 0.00 |

Fixtures are synthetic wardrobe metadata and cannot establish external or
human relevance. For each candidate, reviewers should enter:

- `0` — irrelevant
- `1` — weak relevance
- `2` — relevant
- `3` — highly relevant

Use the CSV `human_notes` field for concise reasons. Do not label using model
scores as ground truth. After all candidates for a scenario and engine are
reviewed, rerun the evaluator; it computes P@3, R@3, NDCG@3, coverage,
diversity, validity, and repetition. No training/development split exists or
is claimed.

## Recommendation

**Do not replace the production recommender.** First collect independent
human reviews, confirm occasion/weather metadata policy, and define strict
versus fallback repetition behavior. Then compare both engines on the same
reviewed cases and preserve validity/availability gates. Keep the report's
synthetic fixture metrics separate from any future human benchmark.
