# FashionCLIP human-review guide

Open `human_review_template.csv` in a spreadsheet application. Each row is a
unique query/result pair; `ranking_positions` records that result's rank in
each method, so the same result is judged only once when methods overlap.
Alternatively, open `human_review.html` in a browser to view each query and
retrieved image and select labels in a visual review form.

For image queries, use `query_image_path` to view the query. For text queries,
read `query_prompt`. Open `result_image_path` and select exactly one value in
`judgment`:

- `Highly relevant`
- `Relevant`
- `Partially relevant`
- `Irrelevant`

Do not infer outfit compatibility from similarity. Relevance means how well
the result satisfies the image/text retrieval query. Keep `relevant_total`
blank unless the reviewer has independently established the total number of
relevant gallery images for that query; Recall@5 is withheld otherwise.
NDCG@5 and MRR use the judged pool (the union of the compared methods' Top-5
results), not unshown images in the full gallery.

When all desired judgments are collected, score a copy of the CSV without
overwriting existing outputs. Keep the completed CSV and output path inside
this benchmark directory:

```powershell
python ml\experiments\fashionclip_benchmark\human_evaluation.py `
  --input <completed-review.csv> `
  --output <new-results-folder>\human_eval_metrics.json `
  --html-output <new-results-folder>\human_review.html
```
