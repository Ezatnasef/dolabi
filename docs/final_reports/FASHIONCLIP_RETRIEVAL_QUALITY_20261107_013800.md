# FashionCLIP retrieval quality improvement

## Summary

- Source benchmark run: `run_after_smoke_20261107_003813`; all prior reports and artifacts are preserved.
- Model revision: `44f4c655124ed71e90cbf528d82f508d69d8a81b`. Image embeddings reused from the isolated cache; image embeddings were not recalculated and no weights were downloaded.
- Dataset: 2408 deduplicated images; query image is excluded from image-to-image results.
- Exact duplicate files removed before split: 0; near-duplicate files removed: 24.
- Ranking methods compared: cosine baseline, duplicate-filtered cosine, and MMR diversity reranking (lambda=0.75).
- Text prompts: 7 detailed queries, with Top-10 rankings retained for each method.
- Human-reviewed relevance data: not collected. The CSV output is an unlabelled review template; no human labels or text-relevance ground truth were fabricated.
- No production Flutter code, shipped classifier, or recommendation logic was changed.

## Reports and artifacts

- Image-to-image: `FASHIONCLIP_RETRIEVAL_QUALITY_20261107_013800_IMAGE_TO_IMAGE.md`
- Text-to-image: `FASHIONCLIP_RETRIEVAL_QUALITY_20261107_013800_TEXT_TO_IMAGE.md`
- Machine-readable results and all method rankings: `retrieval-quality-20261107T013800Z/benchmark.json`
- Human-review template: `retrieval-quality-20261107T013800Z/human_review_template.csv`
- Visual review interface: `retrieval-quality-20261107T013800Z/human_review.html`
- Human-review instructions: `retrieval-quality-20261107T013800Z/human_review_guide.md`
- Review labels treat `Relevant`/`Highly relevant` as binary relevant for Precision@5/MRR; `Partially relevant` adds only graded gain to NDCG@5.

## Interpretation and limitations

Duplicate detection and filtering run before embedding generation in the source dataset audit. Therefore, exact/near duplicate removal during this run may have no effect on ranking order; compare measured Top-5 overlaps rather than assuming improvement. The baseline uses the same duplicate-audited gallery, and category metrics are only a broad label proxy. MMR's diversity is embedding-space dissimilarity, not style/occasion/outfit compatibility. No reranker is recommended as superior without completed human ratings.

The previous inspected 341-image classifier validation/test set was not used. Text-to-image Precision@5, NDCG@5, MRR and Recall@5 are unavailable until independent human review, and Recall@5 additionally requires a known total count of relevant gallery images per query.

## Human evaluation status

Status: `awaiting_human_judgments`. Fill the permitted judgment values in the CSV, then score a separate copy:

```powershell
python ml\experiments\fashionclip_benchmark\human_evaluation.py `
  --input <completed-review.csv> `
  --output <new-results-folder>\human_eval_metrics.json
```
