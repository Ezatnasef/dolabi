# AI-Assisted FashionCLIP Evaluation

**Status: pilot_failed_validation**

## Scope and source

- Evaluation directory: `ai-assisted-20261108T170152Z`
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
- Provider setup and data-use terms: [CLOUD_FREE_REVIEW_SETUP.md](../../CLOUD_FREE_REVIEW_SETUP.md)
- ai_reviewer_1: `gemini` / `gemini-3.8-flash` (one valid pilot response; five failed requests)
- ai_reviewer_2: `openrouter` / `nvidia/nemotron-3.5-super-vl:free` (six attempted requests; no valid judgments)

Each reviewer receives the exact query intent, query image when applicable, candidate image, and candidate category as context. They do not receive each other's outputs or the retrieval cosine score. Relevance is based on visible garment identity/type, color, fit, pattern, material, and style as applicable; category equality alone is insufficient. Neither reviewer evaluates outfit compatibility. Gemini and OpenRouter receive image bytes externally. Google's unpaid-service data-use terms allow submitted content to be used to improve services and may allow human review; OpenRouter routes requests to the selected model provider, whose data handling varies. Review both policies and remove sensitive images before running.

## Execution coverage and results

The bounded pilot attempted six pairs per reviewer (three text-to-image and three image-to-image), for 12 requests total. The evaluator included actual candidate image bytes in every request and the original query image in image-to-image requests. This confirms image payloads were sent; provider-side visual processing cannot be confirmed for failed responses.

| Reviewer | Provider result | Valid judgments | Failed requests |
|---|---|---:|---|
| ai_reviewer_1 | Gemini returned one valid judgment: image-to-image, `Partially relevant`. | 1 | 3 HTTP 503 responses; 2 timeouts |
| ai_reviewer_2 | OpenRouter returned no valid judgments. | 0 | 1 invalid JSON response; 5 empty responses |

No quota, rate-limit, authentication, or access-denial errors were recorded. No retry or model fallback occurred. All 12 request slots were used. Pilot validation is `failed_validation`, and `full_run_allowed` is `false`. See reviewer-specific CSV/JSONL files and `pilot_validation.json` for the recorded results. Failed requests were not replaced with judgments. No complete evaluation or ranking metrics were produced.

| Task | Queries | Pairs per reviewer | Method | P@1 | P@3 | P@5 | MRR@10 | NDCG@5 | NDCG@10 | Recall@5 |
|---|---:|---:|---|---:|---:|---:|---:|---:|---:|---|
| image_to_image | 482 | 5966 | cosine | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Unavailable |
| image_to_image | 482 | 5966 | deduplicated_cosine | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Unavailable |
| image_to_image | 482 | 5966 | diversity_mmr | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Unavailable |
| text_to_image | 7 | 107 | cosine | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Unavailable |
| text_to_image | 7 | 107 | deduplicated_cosine | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Unavailable |
| text_to_image | 7 | 107 | diversity_mmr | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Not calculated | Unavailable |

Provider credentials present at package creation: `OPENAI_API_KEY`: no, `ANTHROPIC_API_KEY`: no, `GEMINI_API_KEY`: no, `OPENROUTER_API_KEY`: no.

## Agreement and review artifacts

- The reviewer CSVs contain the six pilot attempts each, but only one valid judgment exists across both reviewers. Agreement, disagreement, and low-confidence analysis are not calculable from this incomplete pilot.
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
  --evaluation-dir ml\experiments\fashionclip_benchmark\results\ai-assisted-20261108T170152Z `
  --pilot --execute
# Optional: only after pilot_validation.json has status `passed`
python ml\experiments\fashionclip_benchmark\ai_assisted_evaluation.py run `
  --evaluation-dir ml\experiments\fashionclip_benchmark\results\ai-assisted-20261108T170152Z `
  --confirm-full --execute
python ml\experiments\fashionclip_benchmark\ai_assisted_evaluation.py score `
  --evaluation-dir ml\experiments\fashionclip_benchmark\results\ai-assisted-20261108T170152Z
```

The pilot is a fixed six query/result pair sample per reviewer (three per retrieval task), with a hard cap of twelve requests, at least 15 seconds between requests per reviewer, and zero retries. Full evaluation requires a passing pilot and an explicit `--confirm-full` command. Quota, rate-limit, and access errors stop immediately. No paid model fallback is configured.
