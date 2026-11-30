# CatVTON Deployment Options and Cost Comparison

**Price check date:** 2026-11-15  
Prices below are published list prices captured from provider pages on that date. GPU types differ, regions/availability can change, and this is not a quote.

## Cost basis and limitations

The supplied Kaggle CSV reports a 121.01-second mean for ten T4 inferences. The calculations below multiply each provider's published GPU rate by that measured duration. They are **GPU-only arithmetic scenarios, not provider benchmarks**: the Runpod L4 and Hugging Face A10G are different GPUs, and even a T4 on a different host may have different latency. They exclude startup/model download, CPU and RAM, persistent storage, queue/network, egress, taxes, and failed/retried work.

| Option | Example and published price | Always-on monthly compute | Illustrative GPU component per 121.01-second request | Main trade-offs |
|---|---|---:|---:|---|
| **A. Dedicated GPU instance** | Runpod Pod L4, 24 GB VRAM, listed at **$0.69/hour**. | `$0.69 x 730 = $503.70` for a 730-hour month, plus storage. | `$0.69 x 121.01 / 3600 = $0.02319`, assuming the T4 measured runtime on an L4. | Model can stay loaded and latency is predictable while the instance is healthy; pay for idle time; deploy/patch/monitor the worker and queue; scale-out is operational work; regional GPU capacity varies. |
| **B. Managed inference endpoint** | Hugging Face Inference Endpoint, A10G small, 24 GB VRAM, **$1/hour; $720 per provider's 720-hour month**. | `$730` for a 730-hour month at the hourly rate (the published monthly figure uses 720 hours). | `$1 x 121.01 / 3600 = $0.03361`, assuming the T4 measured runtime on an A10G. | Managed deployment/autoscaling and a warm dedicated endpoint; provider advertises no cold starts for dedicated endpoints; highest always-on cost here; model packaging, endpoint authorization, and data-processing terms still require review. |
| **C. Serverless GPU worker** | Modal GPU Tasks, Nvidia T4, **$0.000164/second**. | No fixed always-on GPU charge is advertised; at measured active time, 100 requests would be about **$1.98 GPU time**. Volumes, CPU/RAM, egress, and plan usage are separate. | `$0.000164 x 121.01 = $0.01985` GPU component, using the T4 measurement as an estimate. | Best fit for low or irregular request volume and asynchronous jobs; scale-to-zero/per-use pricing reduces idle GPU spend; cold starts and weight caching add latency and must be measured; the published price is not the full bill. |

### Other listed GPU options

- Hugging Face also lists a T4 endpoint at $0.50/hour and $360 per 720-hour month. Its table lists 14 GB VRAM, while the tested Kaggle T4 reported 14.56 GiB total and required at least 12 GiB free before loading. Treat the endpoint's actual available VRAM as a compatibility check; the 24 GB A10G is the safer managed-endpoint candidate until measured.
- Runpod's Serverless page lists a 24 GB L4/A5000/3090 tier at $0.75/hour and a 16 GB tier at $0.58/hour, with a built-in queue-based mode. Its marketing page claims sub-200 ms FlashBoot startup, but this is not the CatVTON container/model cold-start time. An always-on worker setting avoids scale-up starts but incurs idle cost.
- Runpod lists L4 Pods at $0.69/hour, but this does not establish that a T4 Pod is available in the user's desired region at that rate.

## Practical comparison

### A. Dedicated GPU VM / Pod

**When it fits:** traffic is steady enough to justify an always-running GPU, or operational control and a resident pipeline matter more than idle cost. A persistent local model cache avoids downloading weights per job. The team owns deployment hardening, secrets, OS/CUDA patching, health checks, queue recovery, and alerting. Confirm whether the selected instance is isolated, its region, attached-disk pricing, and uptime/support terms before sending images.

### B. Managed inference endpoint

**When it fits:** the team wants a provider-managed model endpoint and expects enough continuous use to justify the monthly minimum. A warm endpoint avoids GPU allocation cold starts, but does not establish the model's first-load time after deploy/restart. Confirm private endpoint access, data location, logging/retention, subprocessors, and contractual deletion guarantees. The current Replicate adapter in Dolabi is disabled; it is not a functioning CatVTON endpoint.

### C. Serverless GPU endpoint/worker

**When it fits:** early-stage, bursty volume and asynchronous UX. The Python worker can expose a private endpoint and load the pinned pipeline once per live process; a Supabase-controlled job queue handles status and retries. Scale-to-zero introduces cold-start work, especially for dependency setup and model weights. Cache the exact pinned artifacts on provider-supported persistent storage, never download them on each request, and benchmark both cold and warm paths.

## Recommendation

For a **technical pilot after legal and privacy approval**, start with a serverless T4 worker and an asynchronous Supabase job flow. It aligns with the measured T4, avoids a large always-on GPU bill at low volume, and keeps the Flutter contract independent of the host. Benchmark cold start, warm latency, VRAM, and actual billed time before accepting the estimate. Move to a warm managed endpoint or dedicated instance only if measured latency/traffic justifies the idle cost.

This is not approval to process commercial requests: CatVTON is documented as CC BY-NC-SA 4.0, so commercial use remains blocked absent separate written rights. Also, every managed/serverless option sends user images to a third-party GPU provider. If the requirement is that private images never leave hardware controlled by Dolabi, use local or self-hosted GPU hardware; no owned GPU was evidenced in this repository audit. A reliable free hosted GPU option was not evidenced; Kaggle remains an experiment environment, not a production host.

## Sources

- [Runpod GPU pricing](https://www.runpod.io/pricing), updated November 12, 2026; Pods, Serverless, and storage rates.
- [Runpod Serverless overview](https://www.runpod.io/product/serverless), vendor claims about scale-to-zero and FlashBoot.
- [Runpod endpoint configuration](https://docs.runpod.io/serverless/endpoints/endpoint-configurations), queue, timeout, worker scaling, and GPU configuration.
- [Hugging Face pricing](https://huggingface.co/pricing#inference-endpoints), dedicated Inference Endpoint GPU rates and monthly pricing.
- [Modal pricing](https://modal.com/pricing), GPU, CPU, memory, volumes, and egress rates.
- Local measurement: `F:\Projects\Dolabi\New folder\catvton_report.csv` (10 rows; 121.01-second mean).

