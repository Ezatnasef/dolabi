# Stratified FashionCLIP human evaluation

**Status: awaiting_human_judgments**

- Benchmark: `retrieval-quality-20261107T013800Z`
- Model revision: `44f4c655124ed71e90cbf528d82f508d69d8a81b`
- Fixed random seed: `42`
- Queries: 60 (10 per category)
- Methods: cosine, deduplicated cosine, diversity MMR (lambda 0.75)
- Retrieved depth: Top-5 per method
- Unique query/result judgments: 368 per reviewer (736 total
  across both reviewers)
- Labels: Highly relevant, Relevant, Partially relevant, Not relevant
- Existing embeddings reused; no embeddings regenerated and no weights downloaded.
- No external requests made.

## Reviewer handoff

Provide only `reviewer_1/` to Reviewer 1 and only `reviewer_2/` to Reviewer 2.
Each folder contains the same query/result images, ranking positions, scores,
and blank independent review CSV. Each page exports only its own reviewer's
CSV. Reviewers should not exchange results before submission.

The HTML references original local dataset images by path; keep the source
dataset available on this computer. If reviewers share a Windows login or can
read the parent directory, filesystem permissions do not provide isolation:
use separate OS accounts/devices or hand each reviewer only their folder.

Each unique query/result pair appearing in one or more method Top-5 lists is
judged once; its label is applied at all listed positions. The CSV preserves
original IDs, categories, hashes, duplicate groups, cosine scores, MMR scores,
and complete source ranking metadata. Category proxies are reported separately
in `category_proxy_metrics.json`; they are not human relevance labels.

Leave `relevant_gallery_total` blank. Since this evaluation judges only the
union of three Top-5 lists, not the complete gallery, Recall@5 will be reported
as unavailable.

## Complete the review

1. Open that reviewer's `review.html` locally.
2. Select one permitted label for every result and optionally add comments.
3. Click **Download completed CSV**. Blank judgments trigger a confirmation.
4. Return the downloaded CSV to that reviewer's folder, replacing the blank
   template only after the reviewer has saved a separate copy.
5. Once both reviewers submit, validate and calculate metrics:

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe `
  ml\experiments\fashionclip_benchmark\score_stratified_human_evaluation.py `
  --evaluation-dir ml\experiments\fashionclip_benchmark\results\human-evaluation-stratified-20261108T173756Z
```

The scorer refuses to emit metrics unless both submissions have every expected
judgment and pass ID, association, reviewer, label, and duplicate-row checks.
It reports P@5, graded NDCG@5, binary MRR@5, inter-reviewer agreement, and
stratified query-level bootstrap confidence intervals separately from category
proxies. No scoring has been run.
