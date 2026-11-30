# Recommendation Evaluation

## Implemented methodology

The production recommender remains rule-based. Eligibility and context tests
are implemented locally.

## Current evidence

- Weather, laundry, occasion, location, environment, favorites, wear count,
  repeat avoidance, and feedback behavior have source-level tests.
- Full offline/curated recommendation metrics (Precision@3, Recall@3,
  NDCG@3, diversity, and coverage) were not computed.

## Required future dataset

Create a CSV with:

- occasion
- location
- environment
- weather
- candidate item IDs
- ground-truth relevant item IDs
- annotator confidence

Human relevance labels are required before ranking-quality claims.
