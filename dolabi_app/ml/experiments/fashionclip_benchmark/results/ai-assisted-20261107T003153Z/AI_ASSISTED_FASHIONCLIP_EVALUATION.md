# AI-Assisted FashionCLIP Evaluation

**Status: awaiting_provider_configuration**

## Scope and source

- Evaluation directory: `ai-assisted-20261107T003153Z`
- Source human-review package: `human-evaluation-20261107T015125Z`
- Retrieval-quality benchmark: `retrieval-quality-20261107T013800Z`
- Source benchmark run: `run_after_smoke_20261107_003813`
- Benchmark/model revision: `44f4c655124ed71e90cbf528d82f508d69d8a81b`
- Candidate pairs: 6073
- Planned provider requests (before retries): 12146
- Cost estimate: Unavailable; provider models and pricing are not configured.
- Source human reviewer files are schema-checked only; their judgments are never sent to or used by AI reviewers.
- Existing embeddings, production code, shipped classifier, recommendation behavior, and benchmark outputs are not modified.
- Label compatibility note: The older benchmark human_review_guide.md says 'Irrelevant'; this pipeline follows the current independent-review schema's exact label 'Not relevant'.

## Models and prompts

- Prompt version: `fashionclip-relevance-v1.0`
- Prompt SHA-256: `ee33984c99f597d66bad34de2b880e8a8d6d8e21d1c3404201468c5bbec11db8`
- Full prompt: [prompt.md](./prompt.md)
- AI providers and model names are not configured.

The run requires reviewers configured to use distinct providers. Once configured, each receives the exact query intent, query image when applicable, candidate image, and candidate category as context. They do not receive each other's outputs or the retrieval cosine score. Relevance is based on visible garment identity/type, color, fit, pattern, material, and style as applicable; category equality alone is insufficient. Neither reviewer evaluates outfit compatibility.

## Execution coverage and results

No AI requests have been sent. Provider credentials are read only from process environment variables; a network run requires the explicit `--execute` option. No outputs or scores are fabricated.

| Task | Queries | Pairs per reviewer | Method | P@1 | P@3 | P@5 | MRR@10 | NDCG@5 | NDCG@10 | Recall@5 |
|---|---:|---:|---|---:|---:|---:|---:|---:|---:|---|
| image_to_image | 482 | 5966 | cosine | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Unavailable |
| image_to_image | 482 | 5966 | deduplicated_cosine | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Unavailable |
| image_to_image | 482 | 5966 | diversity_mmr | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Unavailable |
| text_to_image | 7 | 107 | cosine | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Unavailable |
| text_to_image | 7 | 107 | deduplicated_cosine | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Unavailable |
| text_to_image | 7 | 107 | diversity_mmr | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Unavailable |

Provider credentials present at package creation: `OPENAI_API_KEY`: no, `ANTHROPIC_API_KEY`: no.

## Agreement and review artifacts

- Agreement outputs and CSV schemas are prepared but contain no judgments yet.
- After scoring, `disagreements.csv` will list differing labels; `low_confidence.csv` will include uncertain or confidence < 0.60 judgments.
- After both reviewers complete, `human_verification_sample.csv` will contain a deterministic, task-stratified random sample (seed 42) with blank human judgment fields.
- AI judgments and AI-only ranking metrics are kept separate from human-reviewed metrics.

## Limitations and bias risks

- AI reviewers can share training-data, vision, and language biases; agreement is not independent proof of correctness.
- Confidence is self-reported certainty, not calibrated probability.
- Text evaluation contains only seven prompts and is exploratory.
- A full run requires one request per query/result pair per reviewer (12,146 requests for this package before retries); duration and cost depend on model, image billing, rate limits, and provider pricing.
- Result categories and images may contain noisy or incomplete visual cues; reviewers cannot verify hidden product attributes.
- Full-gallery relevance labels are unavailable, so Recall@5 is not reported.
- NDCG uses the judged Top-10 union pool, not all gallery candidates.
- Model versions, prompt versions, request timestamps, confidence, explanations, uncertainty, and failures are logged per judgment.

## Human verification and recommendation

AI estimates must not replace the two independent human reviewers. Review all disagreements and low-confidence cases, plus the supplied random sample. Do not make production or model-selection decisions from AI-derived metrics alone. The appropriate next experiment is human verification followed by the separate human scorer.

## Run commands

```powershell
python ml\experiments\fashionclip_benchmark\ai_assisted_evaluation.py prepare `
  --review-package-dir ml\experiments\fashionclip_benchmark\results\human-evaluation-20261107T015125Z
python ml\experiments\fashionclip_benchmark\ai_assisted_evaluation.py run `
  --evaluation-dir ml\experiments\fashionclip_benchmark\results\ai-assisted-20261107T003153Z `
  --reviewer-1-provider openai --reviewer-1-model <vision-model> `
  --reviewer-2-provider anthropic --reviewer-2-model <vision-model> --execute
python ml\experiments\fashionclip_benchmark\ai_assisted_evaluation.py score `
  --evaluation-dir ml\experiments\fashionclip_benchmark\results\ai-assisted-20261107T003153Z
```

Set `OPENAI_API_KEY` and `ANTHROPIC_API_KEY` in the process environment before the explicit network run. Check provider terms, privacy, and billing first. `--limit N` supports a small pilot; resume with the same provider/model settings. Failed items are preserved and retried only with `--retry-failed`.
