# Dolabi FashionCLIP benchmark

This is a research-only pipeline. It does not import into Flutter, modify the
production recommender, predict outfit compatibility, or replace the shipped
TFLite classifier. All scripts, dependencies, Hugging Face model cache,
generated embeddings, visualizations, and reports are confined to this folder.

## Verified inputs and limitations

- The pinned model is `Marqo/marqo-fashionCLIP` at revision
  `44f4c655124ed71e90cbf528d82f508d69d8a81b`. The Hugging Face model card
  describes a ViT-B/16 fashion image/text encoder and lists Apache-2.0.
- The pinned revision exposes custom `AutoModel`/`AutoProcessor` code backed
  by OpenCLIP. The implementation uses `trust_remote_code=True` as required by
  that API. The benchmark pins the revision and the upstream source was
  reviewed. Do not remove the revision pin.
- The checked-in source license is CC0 1.0 and `ml/DATASET.md` documents the
  upstream dataset and commercial-use declaration.
- The benchmark reads only
  `ml/experiments/classifier_candidates/dataset_split/train`. It does not use
  the inspected 341-image validation/test set. Exact SHA-256 and 64-bit
  difference-hash deduplication are run before a deterministic query/gallery
  split; duplicate groups cannot cross the split.
- The repository has no ground-truth text-to-image annotations, fine-grained
  style/color/occasion labels, or human visual-similarity relevance judgments.
  Existing category labels support only broad category-retrieval proxy
  metrics. Similarity is never reported as outfit compatibility.
- Product/listing/person identity metadata is absent. Perceptual deduplication
  does not guarantee identity-level independence.

## Environment setup (CPU)

From the repository root in PowerShell:

```powershell
py -3.13 -m venv ml\experiments\fashionclip_benchmark\.venv
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe -m pip install --upgrade pip
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe -m pip install -r ml\experiments\fashionclip_benchmark\requirements.txt
```

The default PyTorch wheels are CPU-only. GPU inference is supported when a
compatible CUDA-enabled PyTorch environment is installed separately. Model
weights are cached under this benchmark directory, never in Flutter assets.
The first model run downloads model files from Hugging Face; network access is
required, and download/load time is reported separately from embedding time.

Optional t-SNE visualization:

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe -m pip install -r ml\experiments\fashionclip_benchmark\requirements-visualization.txt
```

## Run

Always run the local smoke test before a full embedding benchmark. It checks
the pinned snapshot, loads the checkpoint with network access disabled, and
verifies one image embedding, one text embedding, and their cosine similarity.

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe ml\experiments\fashionclip_benchmark\smoke_test.py `
  --device cpu
```

The smoke test writes separate timestamped JSON and Markdown reports under
`reports/`. It does not duplicate or modify `model.safetensors`.

Run the pinned model benchmark with defaults:

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe ml\experiments\fashionclip_benchmark\benchmark.py
```

The default report path is write-once. For repeat runs, choose a new output
directory and a new report filename so previous outputs stay preserved:

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe ml\experiments\fashionclip_benchmark\benchmark.py `
  --output-dir ml\experiments\fashionclip_benchmark\results\run-unique-name `
  --report ml\experiments\fashionclip_benchmark\reports\FASHIONCLIP_BENCHMARK_REPORT-unique-name.md
```

Useful options:

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe ml\experiments\fashionclip_benchmark\benchmark.py `
  --dataset-root ml\experiments\classifier_candidates\dataset_split\train `
  --batch-size 16 `
  --device cpu `
  --seed 42 `
  --query-fraction 0.2
```

The benchmark refuses to overwrite a run directory, cache, or report. Use a
new `--output-dir` and `--report` path for subsequent runs; both must remain
inside this directory. `--audit-only` performs data/license/split checks and
writes an explicit no-model-measurements report without downloading weights.
Corrupted images are excluded with recorded paths/reasons. Model load failures
are surfaced in the JSON/Markdown report with no fabricated metrics, and the
CLI exits after saving that blocked-run evidence.

## Outputs and metrics

- `results/run-<UTC timestamp>/benchmark.json`: model revision, data audit,
  runtime, retrieval metrics, confusion counts, text results and capability
  limits.
- `results/run-<UTC timestamp>/dataset_audit.json`: class counts, invalid
  files, exact/perceptual duplicates and duplicate-safe partitions.
- `results/run-<UTC timestamp>/class_metrics.csv` and
  `text_retrieval.csv`: machine-readable result tables.
- `results/run-<UTC timestamp>/image_retrieval_examples.png` and
  `text_query_top5.png`: query plus ranked image contact sheets.
- `results/run-<UTC timestamp>/class_retrieval.svg`: category retrieval
  chart. Optional t-SNE is exploratory only.
- `results/cache/`: write-once normalized embeddings keyed by model revision
  and audited dataset fingerprint.
- `reports/FASHIONCLIP_BENCHMARK_REPORT.md`: generated report; never
  overwritten.

Category retrieval reports Precision@1/3/5, Recall@1/3/5, MRR, and mAP. A
retrieved image is relevant only when it has the same existing category label;
this is not a human visual-similarity label. Text queries return Top-5 ranked
images and cosine scores, but text Precision/Recall/MRR/mAP remain unavailable
without query relevance labels. Relevant/irrelevant cosine averages are
category-label pair averages.

## Retrieval quality comparison and human review

The follow-up ranking comparison reuses the successful run's cached image
embeddings. It evaluates:

1. `cosine`: original cosine order, with the query image ID excluded.
2. `deduplicated_cosine`: cosine order after excluding query-identical hashes,
   known duplicate groups, and repeated hashes/groups in the result list.
3. `diversity_mmr`: duplicate-filtered maximum marginal relevance reranking.
   The diversity weight is configurable; cosine remains the displayed raw
   similarity, not a probability.

Run the comparison using the existing local snapshot and cached embeddings:

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe `
  ml\experiments\fashionclip_benchmark\retrieval_quality.py `
  --device cpu `
  --source-run ml\experiments\fashionclip_benchmark\results\run_after_smoke_20261107_003813 `
  --output-dir ml\experiments\fashionclip_benchmark\results\retrieval-quality-unique-name `
  --report-stem FASHIONCLIP_RETRIEVAL_QUALITY_unique-name
```

The text query set contains seven detailed prompts. All three ranking methods
save Top-10 text results; contact sheets show Top-5. Image-to-image contact
sheets are high-resolution samples, while the JSON and review CSV cover all
queries. Reports are split into main, image-to-image, and text-to-image files.

The run creates a blank `human_review_template.csv` with one row per unique
query/result pair. Complete the `judgment` column using `human_review_guide.md`.
Or open `human_review.html` for a visual workflow that displays query/result
images and lets reviewers select the same labels before downloading a CSV.
The scorer intentionally accepts and writes files only inside this isolated
benchmark directory; move the downloaded CSV there before scoring it.
Judgments are shared across methods when the same result appears for the same
query. NDCG@5 and MRR are pool-based (judged union of each method's Top-5);
Recall@5 is only calculated when a reviewer supplies an independently known
`relevant_total`. Evaluate a completed copy without overwriting existing
outputs:

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe `
  ml\experiments\fashionclip_benchmark\human_evaluation.py `
  --input <completed-review.csv> `
  --output ml\experiments\fashionclip_benchmark\results\<new-run>\human_eval_metrics.json `
  --html-output ml\experiments\fashionclip_benchmark\results\<new-run>\human_review.html
```

The source dataset audit already removes exact and near-duplicate clusters
before embeddings are computed. Thus duplicate filtering may produce identical
rankings on this corpus; the report records overlap and duplicate rates rather
than assuming a benefit. Category mismatch is a proxy only, and MMR diversity
does not imply outfit compatibility.

Latency covers image preprocessing plus model inference in batches and reports
per-item batch-average mean/median/p95 and throughput. Loading time includes
download/cache effects. Peak RSS includes Python and ML runtime allocations;
it is not model-only memory. GPU peak allocation is reported if CUDA is used.

## Tests

The unit suite mocks the model and does not download weights:

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe -m unittest discover `
  -s ml\experiments\fashionclip_benchmark\tests -v
```

For CPU-only focused tests before installing the model dependencies, the
repository's `ml\.venv` can be used if NumPy and Pillow are already installed.

## Two-reviewer human evaluation

The human evaluation uses a separate, timestamped package. It references the
previous retrieval-quality JSON and dataset audit, and reuses the existing
image embedding cache. It does not load model weights or regenerate embeddings.
For image queries it re-ranks the cached query/gallery vectors to Top-10 for
all methods; text rankings reuse the recorded Top-10 results. Only the six-way
category is visible as metadata; it is not used as human relevance.

Prepare the two isolated sessions (choose a new output directory for each
preparation):

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe `
  ml\experiments\fashionclip_benchmark\independent_review.py `
  --benchmark-dir ml\experiments\fashionclip_benchmark\results\retrieval-quality-20261107T013800Z `
  --output-dir ml\experiments\fashionclip_benchmark\results\human-evaluation-unique-name
```

Give `reviewer_1/review.html` only to reviewer 1 and
`reviewer_2/review.html` only to reviewer 2. Each page contains only that
reviewer's blank session and exports that reviewer's CSV. Do not share CSVs or
judgments until both reviewers finish. The files list a unique query/result
once, with a JSON `ranking_positions` map preserving each method's rank; both
reviewers label the same result pool. The exact accepted labels are
`Highly relevant`, `Relevant`, `Partially relevant`, and `Not relevant`.
Optional comments are supported. An optional full-gallery relevant count is
accepted only when both reviewers supply the same positive value for every
query; a Top-10 count is never used as Recall@5's denominator.

After both downloads replace the matching CSV files in their reviewer
folders, score with:

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe `
  ml\experiments\fashionclip_benchmark\score_independent_reviews.py `
  --evaluation-dir ml\experiments\fashionclip_benchmark\results\human-evaluation-unique-name
```

The scorer checks completeness, exact result/query associations, duplicate
rows, allowed labels, and reviewer IDs before computing anything. If either
review is incomplete or invalid, it exits without producing final metrics.
On success, it writes a new `scored_<UTC>` directory with the JSON/Markdown
reports, disagreements CSV, 95% query-bootstrap confidence intervals, and
paired method comparisons (seed 42, 2,000 replicates by default). Image and
text tasks are reported separately. NDCG ideal rankings use the human-judged
union pool of each method's Top-10; MRR is MRR@10. Cohen's Kappa is reported
for binary relevance and quadratic-weighted four-level judgments. Disagreements
are never silently resolved. Text has seven queries and is explicitly
exploratory; adoption requires the same alternative to have a 95% paired CI
lower bound above +0.02 NDCG@10, no negative Precision@5 effect, and binary
Kappa at least 0.60 for both tasks.

## Offline stratified image-retrieval review

For a balanced local review using the already-recorded retrieval rankings, run:

```powershell
ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe `
  ml\experiments\fashionclip_benchmark\prepare_stratified_human_evaluation.py
```

This creates a new timestamped package with 10 image queries from each of the
six categories (seed 42), and the existing Top-5 results from cosine,
deduplicated cosine, and MMR. It reads the saved retrieval JSON and dataset
audit only; it does not load the model, access the embedding cache, regenerate
embeddings, or make external requests. Reviewer-specific HTML/CSV packages
appear under `reviewer_1/` and `reviewer_2/`. Provide each reviewer only their
own folder. The output README gives the submission steps and the exact scorer
command; scoring fails closed until both complete CSVs validate. Recall@5 is
unavailable because the sampled judgments do not cover the full gallery.
Category-proxy metrics are written separately from human results.

## AI-assisted relevance experiment

This isolated experimental pipeline supports two independent cloud vision reviewers: Google Gemini and OpenRouter. It is not part of the current offline human-review workflow. The default models and verified-free allowlist are documented in [CLOUD_FREE_REVIEW_SETUP.md](./CLOUD_FREE_REVIEW_SETUP.md). OpenRouter models without the `:free` suffix are rejected, and provider fallback is disabled.

The existing OpenAI and Anthropic adapters remain intact, but the free pilot requires Gemini for Reviewer 1 and OpenRouter for Reviewer 2; only that exact successful pilot can unlock a full run.

The evaluator reuses the benchmark manifest, request prompts, validation, caching, resumability, and AI-only scoring. It sends query and candidate image bytes to the selected external providers only with the explicit `--execute` flag. It never sends human judgments, prints or saves API keys, downloads model weights, modifies production code, or fabricates a result. Quota, rate-limit, credit, and access errors stop execution without retry or paid-model fallback.

The fixed pilot tests three distinct queries for each task per reviewer (12 requests maximum), uses no retries, and enforces a 15-second minimum interval. Full evaluation requires a passing pilot and a separate `--confirm-full --execute` invocation; it is never started automatically. Free-tier quotas may not cover the full pool.

Copy the ignored `.env.example` to benchmark-local `.env` and follow [CLOUD_FREE_REVIEW_SETUP.md](./CLOUD_FREE_REVIEW_SETUP.md) for keys, data-use terms, pilot commands, and full-run gates. Unpaid Gemini usage may be used for Google's product improvement and may be human-reviewed. OpenRouter sends inputs to an upstream provider; check its current data policies before uploading images. AI results are experimental estimates, not human ground truth or a production recommendation.