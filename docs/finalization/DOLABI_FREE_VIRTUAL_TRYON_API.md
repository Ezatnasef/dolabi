# Dolabi Free Virtual Try-On API Feasibility

## Decision

**BLOCKED — no verified zero-cost, private, always-available CatVTON API is integrated.** Dolabi currently offers a user-initiated Kaggle notebook handoff and a feature-flagged Supabase job flow. The Supabase worker is not a standalone API and has no verified end-to-end inference deployment.

The app must not describe either the Kaggle notebook or a remote API as offline inference. Saved results can be reopened locally; CatVTON inference itself requires a GPU execution environment.

## Free hosted options examined

### Kaggle Notebook

- The project notebook is a manual workflow: prepare a private input package, run it in Kaggle, then import the output into Dolabi.
- A notebook editor or an available GPU session does not prove a successful inference. This execution has no newly generated image, fresh result hash, or verified app save/reopen from inference.
- This is not a stable HTTP API that Dolabi can call, and no Kaggle public endpoint or credential has been configured.
- The user authorized investigating a local Kaggle API bridge, but this Windows environment currently has neither the Kaggle CLI nor `%USERPROFILE%\.kaggle\kaggle.json`; no account request or image upload was made.
- The Kaggle documentation page describes notebooks as a hosted computational environment; the precise quota/idle policy was not confirmed from the accessible official page in this review. Do not promise availability or a request limit.

### Hugging Face ZeroGPU Spaces

Official documentation reviewed: [Spaces ZeroGPU](https://huggingface.co/docs/hub/spaces-zerogpu) and [Spaces GPU hardware](https://huggingface.co/docs/hub/spaces-gpus).

- Free personal accounts can host up to two ZeroGPU Spaces only when in good standing (verified email and account older than 30 days).
- Free accounts receive five minutes of ZeroGPU execution quota per day; quota resets 24 hours after first use.
- ZeroGPU is currently Gradio-only. Its current GPU is an NVIDIA RTX PRO 6000 Blackwell; the Dolabi worker's `CatVtonRuntime` explicitly requires compute capability `(7, 5)` (Tesla T4).
- That hardware/runtime incompatibility and the required CatVTON dependency/model compatibility have not been tested or resolved. A public Gradio Space is also not a private, authenticated Dolabi backend for sensitive person photos.
- Therefore this is **not** considered a verified suitable endpoint and no Space was deployed.

ZeroGPU's advertised free tier is real, but its limited daily quota, public service surface, model compatibility, and privacy constraints mean it is not an approved production integration on current evidence.

## Existing backend and local hardware

- `backend/python_workers/catvton_worker/app/main.py` exposes only `/health/live` and `/health/ready`; inference is consumed from a Supabase job queue.
- The worker requires Supabase configuration and a private worker secret, then checks for a Tesla T4-class GPU before model initialization. It is not a local-user REST inference API.
- This machine reports an NVIDIA Quadro M1200 with compute capability `5.0` and 4 GiB VRAM. It does **not** satisfy the current T4 requirement (`7.5`) and cannot be treated as a verified host for this worker.
- The Flutter remote path is feature-flagged and depends on authenticated Supabase jobs and private storage. No staging project, live worker, result image, or end-to-end server run was available here.

## Current supported workflow

Use the existing free manual Kaggle flow in the Try-On screen:

1. Select the person photo and one supported upper-body garment.
2. Review and create the local mask/package; the app does not upload automatically.
3. If you choose, upload the package to a **private** Kaggle dataset and run the pinned CatVTON notebook on a compatible free GPU session.
4. Download the actual `catvton_result.png`, import it into Dolabi, inspect it, and explicitly save or discard it.
5. Saved results are local to the device/account and can be reopened offline.

The exact pinned revisions and worker setup are documented in the CatVTON worker README and notebook. CatVTON input photos leave the device only when the user chooses the external workflow. Kaggle/GPU availability and first-time artifact downloads require internet. This workflow is manual, not a free API.

## Offline boundary

| Capability | Offline? |
|---|---|
| Wardrobe and local app data | Intended to work locally; backend synchronization requires connectivity |
| Existing saved try-on result | Yes, if it remains stored on this device |
| New CatVTON inference on this phone | No |
| New inference through Kaggle | No; requires Kaggle access and a compatible GPU session |
| New inference through the current local PC | Not supported; its GPU fails the worker's T4 requirement |

## Security, licensing, and proof status

- No paid API, paid GPU, credit-card trial, API token, service-role key, public storage bucket, or new public deployment was used.
- Do not embed a service or worker secret in Flutter or Git. Do not upload personal photos without explicit consent.
- The CatVTON academic/non-commercial license and all dependent model/weight licenses must be reviewed before any public service or redistribution.
- Fresh inference image/hash: **NOT TESTED**.
- API upload/retry/timeout/sleeping/result-download integration tests: **NOT TESTED**.
- Save/reopen proof from a newly generated CatVTON image: **NOT TESTED**.
- Local FastAPI fallback: **NOT IMPLEMENTED**. The verified local GPU does not satisfy the existing T4 runtime requirement; adding an untested endpoint would not make inference usable on this machine.

## Next technical gate

A safe API implementation requires an explicitly approved compatible GPU host (or a verified free host compatible with the pinned CatVTON stack), an authenticated private endpoint, a device-side secret setup that does not compile secrets into Flutter, and a fresh generated result followed by app save/reopen tests. Until those gates pass, retain the manual Kaggle workflow and describe it accurately.
