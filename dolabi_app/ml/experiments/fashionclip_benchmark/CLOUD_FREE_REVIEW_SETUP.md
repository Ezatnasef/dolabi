# Cloud free-tier FashionCLIP review setup

This is an isolated experiment. It does not modify the Flutter app, classifier,
recommendation logic, embeddings, or existing benchmark results. No model
weights are downloaded. The evaluator sends query/candidate images to the two
configured cloud APIs only when the explicit `--execute` flag is supplied.

## Current provider/model choices

| Reviewer | Provider | Default model | Free-use guard |
|---|---|---|---|
| 1 | Google Gemini API | `gemini-3.8-flash` | Only verified free-tier Gemini models are accepted; every run requires an explicit free-tier/no-billing confirmation. |
| 2 | OpenRouter | `nvidia/nemotron-3.5-super-vl:free` | The model ID must end in `:free`; provider fallback is disabled in every request. |

Model pricing and free-tier eligibility can change and may depend on the
account, region, or project. The evaluator accepts only `gemini-3.8-flash` and
`gemini-3.6-flash` for Gemini. It rejects other Gemini models and OpenRouter
model IDs without the `:free` suffix. Re-check the current
[Gemini pricing page](https://ai.google.dev/gemini-api/docs/pricing) and
[OpenRouter model catalog](https://openrouter.ai/models) before running.
Google's current [Gemini 3.8 Flash](https://ai.google.dev/gemini-api/docs/models/gemini-3.8-flash)
and [Gemini 3.6 Flash](https://ai.google.dev/gemini-api/docs/models/gemini-3.6-flash)
model docs list image input.
OpenRouter's `:free` variant was listed with image input and zero token prices
when this setup was prepared; availability and free-tier quotas are not
guaranteed.

The previously supported OpenAI and Anthropic adapters remain in the code,
but cannot be selected for this Gemini/OpenRouter pilot or its gated full run.

## Important image and data-use notice

The pilot uploads actual product images. Under Google's current
[Gemini API terms](https://ai.google.dev/gemini-api/terms), content submitted
through unpaid services may be used to improve Google's products and may be
reviewed by people. Do not send sensitive, confidential, or personal images.
OpenRouter forwards requests to the selected upstream model provider; review
[OpenRouter's privacy information](https://openrouter.ai/privacy) and the
upstream provider's terms before use. The script does not read or transmit
human reviewer judgments.

## 1. Obtain the keys

1. Create a Gemini API key in [Google AI Studio](https://aistudio.google.com/apikey).
   Use a project with no active Cloud Billing account for this free-tier pilot.
2. Create an OpenRouter key at [OpenRouter key settings](https://openrouter.ai/settings/keys).
   Do not add credits or enable paid model routing for this experiment.
3. Never paste either key into chat, source code, issue reports, or screenshots.

## 2. Configure Windows `.env`

From the benchmark directory, copy the ignored local template and edit it:

```powershell
$Package = "ml\experiments\fashionclip_benchmark"
Copy-Item "$Package\.env.example" "$Package\.env"
notepad "$Package\.env"
```

Put the actual values in that local `.env` file:

```dotenv
GEMINI_API_KEY=your_gemini_key
OPENROUTER_API_KEY=your_openrouter_key

GEMINI_MODEL=gemini-3.8-flash
OPENROUTER_MODEL=nvidia/nemotron-3.5-super-vl:free
GEMINI_FREE_TIER_CONFIRMATION=I_AM_USING_FREE_TIER_ONLY
```

`.env` is ignored by the benchmark's `.gitignore`; `.env.example` contains
placeholders only. The evaluator reads only these known setting names from the
benchmark-local `.env`, does not print or save API keys, and does not override
environment variables already set in the PowerShell process. Do not share or
commit the `.env` file.

The confirmation value is an explicit user attestation that the Gemini project
has no active billing. The evaluator requires it for both the pilot and a full
run, but cannot independently inspect account billing status. If the project
has billing enabled, do not proceed with this unpaid-tier setup.

## 3. Prepare the isolated evaluation

Run from the `dolabi_app` project root. This creates a new, timestamped output
directory and preserves every existing evaluation:

```powershell
$Package = "ml\experiments\fashionclip_benchmark"
$Python = "$Package\.venv\Scripts\python.exe"
$EvalDir = "$Package\results\ai-assisted-cloud-pilot-$(Get-Date -Format 'yyyyMMddTHHmmssZ')"

& $Python "$Package\ai_assisted_evaluation.py" prepare `
  --review-package-dir "$Package\results\human-evaluation-20261107T015125Z" `
  --output-dir $EvalDir
```

## 4. Run only the bounded pilot

Read the data-use notice above, then explicitly execute the pilot:

```powershell
& $Python "$Package\ai_assisted_evaluation.py" run `
  --evaluation-dir $EvalDir `
  --pilot `
  --execute
```

The fixed pilot selects three distinct text queries and three distinct image
queries. Each reviewer evaluates the same six query/result pairs independently,
for at most 12 provider requests total. Image-to-image calls send both the
original query image and candidate image; text-to-image calls send the exact
query text and candidate image. The run allows zero retries and requires at
least 15 seconds between calls per reviewer.

Quota, rate-limit, insufficient-credit, and access errors are recorded and
stop the run immediately. No failed judgment is replaced, and no paid model
fallback is attempted. Inspect `pilot_validation.json`, `ai_reviewer_1.csv`,
`ai_reviewer_2.csv`, and their corresponding `.jsonl` logs. A full run is
blocked unless the pilot validation status is `passed`.

## 5. Optional full evaluation

The full evaluation is **not automatic**. It requires a passing pilot and this
separate explicit command:

```powershell
& $Python "$Package\ai_assisted_evaluation.py" run `
  --evaluation-dir $EvalDir `
  --confirm-full `
  --execute
```

The input contains 6,073 pairs, so a complete run requires up to 12,146
judgments across both providers. A free-tier account may not have enough
quota; execution stops safely on provider limits, but the pilot passing does
not guarantee full-run availability. Resume using the same `.env` model
settings and evaluation directory. Failed requests remain failed; retries
require a separate explicit choice and can increase usage.

Only after a complete full run, calculate the experimental AI-only metrics:

```powershell
& $Python "$Package\ai_assisted_evaluation.py" score `
  --evaluation-dir $EvalDir
```

AI agreement and metrics are exploratory estimates, not human ground truth or
a production recommendation. Human verification remains necessary.
