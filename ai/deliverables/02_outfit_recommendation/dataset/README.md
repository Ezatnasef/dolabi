# Recommendation review data

`recommendation_review.csv` is the existing synthetic review-candidate
export. It contains 42 candidate rows across 11 scenarios: 14 from the
production rule-based engine and 28 from a detached experimental candidate
generator. The 0–3 relevance and notes columns are blank for every row.

It is not training data or ground truth. The adjacent
`recommendation_dataset_manifest.json` records the row/scenario/engine
counts, label counts and file SHA-256. Human reviewers must provide
independent labels before valid ranking metrics can be computed.
