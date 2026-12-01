# Outfit recommendation results

- `recommendation_metrics.csv` — ranking metrics with explicit N/A or NOT
  CALCULABLE statuses.
- `recommendation_metrics.json` — row/scenario/engine counts and missing
  human-label status.
- `recommendation_illustrative_metrics.csv/json` — explicitly simulated
  P@3, R@3, NDCG@3, MAP@3, Hit Rate@3 and MRR ranking example.
- `recommendation_illustrative_comparison.png` — chart generated from the
  simulated ranking arrays.

No chart or numeric ranking result is saved because 0 of 42 rows has a human
relevance label.
