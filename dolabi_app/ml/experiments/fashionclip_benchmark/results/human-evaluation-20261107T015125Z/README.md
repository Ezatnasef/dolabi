# Independent FashionCLIP reviewer package

**Status: awaiting_human_judgments**

Benchmark: `retrieval-quality-20261107T013800Z`; model revision:
`44f4c655124ed71e90cbf528d82f508d69d8a81b`. This package contains 482
image queries and 7 text queries. Each
reviewer receives the same 6073 unique query/result pairs across all
three methods. Image Top-10 rankings were generated from the existing cached
image embeddings; no model weights were loaded and no embeddings were
regenerated.

## Independent sessions

- Reviewer 1: open `reviewer_1/review.html`, complete the judgments, then
  download and return `reviewer_1.csv` into `reviewer_1/`.
- Reviewer 2: open `reviewer_2/review.html`, complete the judgments, then
  download and return `reviewer_2.csv` into `reviewer_2/`.

The HTML pages contain no storage or retrieval of the other reviewer's labels.
Keep completed files separate and do not exchange them before both are
submitted. Each unique query/result is judged once, even when returned by
multiple methods; `ranking_positions` preserves each method's rank. The
image-to-image query image is displayed with its result list. Text queries
display their exact prompt. Result categories and cosine values are context
only; they are not relevance labels or probabilities.

Allowed labels are exactly: `Highly relevant`, `Relevant`, `Partially relevant`,
and `Not relevant`. Optional comments are allowed. Leave
`relevant_gallery_total` blank unless the reviewer knows the total number of
relevant items in the full gallery; the Top-10 result count is not a valid
denominator.

## Validation and final scoring

After both completed reviewer CSVs are in their respective folders, validate
and score with:

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe `
  ml\experiments\fashionclip_benchmark\score_independent_reviews.py `
  --evaluation-dir ml\experiments\fashionclip_benchmark\results\human-evaluation-20261107T015125Z
```

The scorer refuses to produce final metrics when either CSV is missing,
incomplete, duplicated, has an invalid label/reviewer ID, or changes query/
result associations. It writes completed reports to a new `scored_<UTC>`
subdirectory so the reviewer files and initial awaiting reports remain
preserved. A ranking alternative can only be recommended if, in both tasks,
the query-paired 95% confidence interval's lower bound for NDCG@10 exceeds
the predeclared +0.02 practical-effect threshold, the Precision@5 lower bound
is non-negative, and binary Cohen's Kappa is at least 0.60. No final
evaluation has been run.
