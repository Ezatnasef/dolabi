# AI-assisted FashionCLIP evaluation: zero-cost feasibility

Assessment date: 2026-11-07

## Result

**Recommended: a small, local-only Ollama pilot using two different vision-model
families.** The evaluator now supports Ollama as an optional provider. It will
send requests only to `localhost`/loopback, checks that both models already
exist locally, and never downloads model weights. Existing OpenAI and Anthropic
support is preserved.

No Ollama installation, model download, inference, AI judgment, or metric
calculation was performed. The benchmark remains at its existing state until a
local service and models are deliberately installed and the pilot is invoked.

## What exists in the project

- The evaluator previously had only OpenAI and Anthropic HTTP adapters and
  required their respective API keys. Both are absent from this environment.
- The benchmark virtual environment includes Python, Transformers, PyTorch
  `2.7.1+cpu`, TorchVision, OpenCLIP, and Pillow. It has no VLM inference
  package and PyTorch reports CUDA unavailable.
- The FashionCLIP checkpoint is already cached, approximately 0.56 GiB. It is
  a contrastive image/text retrieval encoder, not an instruction-following
  vision-language judge. Asking it to judge the same retrieval space would be
  circular, and it cannot provide independent natural-language explanations.
- No Ollama executable, running service, or local VLM weights were found.

## Resource check

Observed on this Windows host:

| Resource | Observed | Feasibility implication |
|---|---:|---|
| System RAM | 15.6 GiB total; about 2.6 GiB available at inspection | Close memory-heavy apps before testing; low free RAM can force slow CPU offload or cause memory pressure. |
| GPU | NVIDIA Quadro M1200, 4 GiB VRAM | Ollama's current GPU list includes the M1200 generation (compute capability 5.0). Both suggested models are close to the entire VRAM budget before runtime/context overhead. |
| NVIDIA driver | 582.53 | Above Ollama's documented 570+ requirement for 5.0-6.2 compute-capability GPUs. |
| Free storage | 169 GiB on `F:`; 1.37 GiB on `C:` | The two quantized models need about 6.6 GiB combined. Put the model store on `F:`; the low `C:` headroom may constrain installation. |
| Local VLM runtime | Not installed | Ollama must be installed separately. |

These are disk sizes from the model registry, **not** runtime memory guarantees.
The host can likely attempt a one-model-at-a-time pilot, but a full 12,146-call
run would be very slow on this older laptop and may be limited by RAM/VRAM.
No full run is recommended on these resources.

## Option comparison

| Option | Image understanding | Direct inference cost | Hardware / limits | Independent reviewers | Assessment |
|---|---|---:|---|---|---|
| Local Ollama: Qwen2.5-VL 3B Q4 + Gemma 3 4B Q4 | Both accept images and text; Qwen supports structured output. Distinct model families. | No per-token or per-request fee; local electricity and storage still apply. | About 3.2 GiB + 3.4 GiB stored. One model at a time; current 4 GiB VRAM and low free RAM make this pilot-only until memory is freed. | Yes, distinct local model IDs/families; shared runtime, prompt, and machine still correlate their errors. | **Best zero-inference-bill and privacy-preserving option; pilot only.** |
| Google Gemini API free tier, e.g. Gemini 3.5 Flash-Lite | Vision-capable text/image input; strong general-purpose hosted VLM. | Official pricing currently lists free input/output for this model on the free tier. | Account/model-specific RPM/TPM/RPD; active limits are shown in AI Studio and are not guaranteed. Requires a Google AI Studio API key. | Two models under the same provider are possible in principle, but would still share vendor/training characteristics; no adapter added. | Technically viable if image disclosure is acceptable, but not recommended for this dataset. |
| Hugging Face Inference Providers | Many hosted image models; exact support depends on routed provider/model. | **Not free for free accounts:** current pricing says no monthly credits; credits must be purchased or a paid plan used. | Provider-specific. | Multiple providers may be selectable, subject to billing. | Excluded from zero-cost options. |
| Ollama Cloud models | Hosted inference without local model download. | Requires usage credits or a paid plan; not a zero-cost assumption. | Provider-controlled. | Could use different models, but still hosted. | Not selected. |
| Existing FashionCLIP model | Image/text embedding and retrieval similarity, not generative comparison/explanation. | Already downloaded. | Existing CPU-only PyTorch environment. | No: it is the retrieval model itself. | Not a suitable independent relevance reviewer. |

The local candidate models' names and approximate sizes are current Ollama
catalog tags:

- `qwen2.5vl:3b-q4_K_M` — approximately 3.2 GiB.
- `gemma3:4b-it-q4_K_M` — approximately 3.4 GiB.

The Qwen model card documents vision-language recognition. Its license is the
Qwen Research License, which grants royalty-free use for non-commercial
research/evaluation; commercial use requires a separate license. Gemma 3
accepts text and images, but is governed by Google's Gemma terms rather than
Apache-2.0. Review both terms before use. Quantized model quality may be
materially below larger hosted models, and neither local model has been tested
on this FashionCLIP review set.

## Hosted free tier privacy caveat

Google's current pricing page marks Gemini 3.5 Flash-Lite free-tier input and
output as free and says free-tier content may be used to improve Google's
products. Its API terms say unpaid-service prompts, uploaded content, and
responses can be used to improve products and may be reviewed by people. The
terms specify different data treatment for users in the EEA, Switzerland, and
UK. Free-tier request limits are account/model-specific and can change. This
means the option is not a private local evaluation and is not recommended here
without explicitly accepting the applicable terms for the image data.

Hugging Face's current inference-provider billing page says free users receive
no monthly inference credits. Open model weights on their own do not make a
hosted inference endpoint free.

## Implementation and guardrails

- Added the `ollama` provider to `ai_assisted_evaluation.py`; no new Python
  package or production dependency is required.
- Local requests use Ollama's `/api/chat` endpoint with ordered image inputs,
  JSON output mode, a 4K context limit, temperature 0, and a fixed seed.
- The evaluator rejects non-loopback hosts, requires explicit `--execute`,
  performs a local `/api/tags` preflight, and fails if a model needs pulling.
- The two Ollama reviewer configs must use distinct model IDs. Existing
  OpenAI/Anthropic provider paths and credential requirements remain intact.
- Existing human-review CSVs, embeddings, benchmark runs, model weights, and
  Flutter production files were not edited. No provider request was made.

## Setup and text-to-image pilot

1. Install [Ollama for Windows](https://ollama.com/download/windows).
2. Set its weight directory to the roomier `F:` drive before starting or
   restarting the Ollama tray app:

   ```powershell
   [Environment]::SetEnvironmentVariable("OLLAMA_MODELS", "F:\ollama-models", "User")
   ```

3. Pull the two model variants explicitly; the evaluator will not do this:

   ```powershell
   ollama pull qwen2.5vl:3b-q4_K_M
   ollama pull gemma3:4b-it-q4_K_M
   ollama list
   ```

4. Prepare a new timestamped evaluation package (do not reuse an evaluation
   directory with different model configurations):

   ```powershell
   ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe `
     ml\experiments\fashionclip_benchmark\ai_assisted_evaluation.py prepare `
     --review-package-dir ml\experiments\fashionclip_benchmark\results\human-evaluation-20261107T015125Z `
     --output-dir ml\experiments\fashionclip_benchmark\results\ai-assisted-local-pilot-unique-name
   ```

5. Run three text-to-image candidates per reviewer:

   ```powershell
   ml\experiments\fashionclip_benchmark\.venv\Scripts\python.exe `
     ml\experiments\fashionclip_benchmark\ai_assisted_evaluation.py run `
     --evaluation-dir ml\experiments\fashionclip_benchmark\results\ai-assisted-local-pilot-unique-name `
     --reviewer-1-provider ollama --reviewer-1-model qwen2.5vl:3b-q4_K_M `
     --reviewer-2-provider ollama --reviewer-2-model gemma3:4b-it-q4_K_M `
     --task text_to_image --limit 3 --timeout 600 --rate-limit-seconds 0 --execute
   ```

6. To cover three image-to-image candidates as well, run the same command with
   `--task image_to_image`. The pilot is partial by design; do not score it as a
   full evaluation or use its results as human ground truth.

If Ollama does not fit in the available memory, stop the pilot rather than
pulling larger models or adding a hosted endpoint. Free more RAM and retry, or
use human review. Keep Ollama's endpoint at the default
`http://127.0.0.1:11434`; custom `OLLAMA_BASE_URL` values must remain loopback.

## References (official)

- [Ollama Windows installation](https://ollama.com/download/windows)
- [Ollama chat API, including image inputs](https://docs.ollama.com/api/chat)
- [Ollama model-list API](https://docs.ollama.com/api/tags)
- [Ollama GPU compatibility](https://docs.ollama.com/gpu)
- [Qwen2.5-VL-3B model card](https://huggingface.co/Qwen/Qwen2.5-VL-3B-Instruct)
- [Qwen Research License](https://huggingface.co/Qwen/Qwen2.5-VL-3B-Instruct/blob/main/LICENSE)
- [Gemma 3 4B model card](https://huggingface.co/google/gemma-3-4b-it)
- [Gemma terms](https://ai.google.dev/gemma/terms)
- [Gemini API pricing](https://ai.google.dev/gemini-api/docs/pricing)
- [Gemini API terms and unpaid-service data use](https://ai.google.dev/gemini-api/terms)
- [Gemini API rate limits](https://ai.google.dev/gemini-api/docs/rate-limits)
- [Hugging Face Inference Providers billing](https://huggingface.co/docs/inference-providers/pricing)
