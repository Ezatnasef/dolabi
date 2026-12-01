# Dolabi CatVTON worker

This is the isolated GPU inference service for Dolabi's remote virtual try-on flow. Flutter calls the authenticated `try-on-jobs` Supabase Edge Function; only that function and the worker communicate with the job queue. The worker does not expose a public inference endpoint and must never receive the Supabase service-role key.

## Status and verification

The worker scaffold, preprocessing, model adapter, storage client, and queue lifecycle are implemented. Local Python syntax compilation, pytest, and unittest checks pass (**22 tests**). The clean Docker image, complete dependency resolution, Supabase migration/function, actual GPU inference, and full end-to-end flow have **not** been verified. Deno, PostgreSQL, the Supabase CLI, and Docker are unavailable in this workspace; no approved GPU or Supabase deployment credentials are available. Do not treat this scaffold as production-ready.

`requirements.lock` records the direct package versions observed in the supplied Kaggle run plus isolated worker dependencies. It is not yet a complete transitive lock: a clean image must resolve/build it successfully and record the full package freeze and image digest before deployment. In particular, Python 3.13.16, PyTorch 2.11.0+cu130, Detectron2 0.6, and the CUDA 13 build have not been proven compatible in this Docker image. Do not alter CatVTON, model revisions, or inference settings to work around a build failure.

## Preserved experiment baseline

| Component | Pinned revision or value |
|---|---|
| CatVTON Space source | `24a6952918a8c6168b89ae32ad61e7e447e3987b` |
| CatVTON weights | `2969fcf85fe62f2036605716f0b56f0b81d01d79` |
| Stable Diffusion inpainting base | `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb` |
| VAE used by the successful 10/10 T4 run | `c01e0282cf0708e7fdecf07fb5f9089f5bc61c79` |
| Detectron2 source | `247691a1c292654867deb35cabb27f18d75a1363` |
| Inference | FP16, 50 steps, guidance 2.5, 768 x 1024, seed 2026 |

The checked-in notebook uses VAE `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44`; it remains unchanged. The worker patches only its private cached copy of the pinned CatVTON source to load the successful run's VAE revision. No controlled VAE comparison has been performed by this worker implementation.

The supplied Kaggle report records 10/10 successful outputs on a Tesla T4, mean 121.01 seconds (119.93–123.35 seconds). This is historical experiment evidence, not a worker/GPU verification or a service-level latency promise.

## Local checks

From `application/dolabi_app/`:

```powershell
$python = ".\.venv\Scripts\python.exe"
& $python -m pip install -r .\backend\catvton_worker\requirements-dev.txt
$env:PYTHONPATH = (Resolve-Path .\backend\catvton_worker).Path
& $python -m compileall -q .\backend\catvton_worker\app .\backend\catvton_worker\tests
& $python -m pytest -q .\backend\catvton_worker\tests
& $python -m unittest discover -s .\backend\catvton_worker\tests -v
```

Both local test runners report 22 passing tests and use generated images only. The runtime smoke test must be run separately on an approved T4-class GPU; readiness intentionally remains false until the pinned artifacts, mask components, CUDA device, and inference pipeline initialize.

## Configuration and deployment prerequisites

1. Apply `supabase/migrations/20261115120000_try_on_jobs.sql` to a test Supabase project and deploy `supabase/functions/try-on-jobs` with `verify_jwt = false`. The function performs user JWT validation itself; worker actions require the separate `X-Try-On-Worker` credential.
2. Set `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, and `TRY_ON_WORKER_SECRET` as Edge Function secrets. Generate a random worker secret of at least 32 characters. Rotate it by updating both the Edge secret and worker secret store. Never place the service-role key in the worker.
3. Configure the worker from `.env.example` using a secret manager. `SUPABASE_ANON_KEY` is the project publishable/anon key; `TRY_ON_WORKER_SECRET` is the dedicated internal worker credential. The model cache must be a private persistent volume mounted at `MODEL_CACHE_DIR`.
4. Build and run only after the clean dependency build is verified and GPU host access is explicitly approved. The current Dockerfile and `--gpus all` runtime have not been exercised. Keep concurrency at one inference per T4.
5. Set `TRY_ON_ABANDONED_RETENTION_HOURS` and `TRY_ON_RESULT_RETENTION_DAYS` as Edge Function secrets. Current defaults are 24 hours for abandoned/queued/cancelled/failed jobs and 30 days for unsaved completed output. Person inputs are deleted after successful completion; failed input deletion is retried by cleanup. A user-saved result is retained until explicit deletion or account deletion.
6. Configure a restart policy, persistent cache, health/readiness probes, log retention, GPU/resource limits, cost alerts, and a rollback to the existing manual Kaggle/import workflow before any pilot.
7. Schedule the `cleanup` worker action hourly through Supabase Cron or an equivalent scheduler, independently of GPU-worker availability. POST `{"action":"cleanup"}` to `${SUPABASE_URL}/functions/v1/try-on-jobs` with the project publishable/anon `apikey` and `X-Try-On-Worker` secret headers. The action returns HTTP 503 with a failure count if any cleanup step fails; alert on that response and retry on the next schedule. Retention must continue to run even when the CatVTON process cannot initialize.

Do not create a hosting account, deploy publicly, purchase compute, or upload real user photographs without explicit approval.

## Storage and privacy boundaries

- The `try-on-media` bucket is private. Person images use a server-generated per-job object name; generated results use a path unique to the current lease so an expired worker cannot occupy a newer worker's output path.
- The worker receives five-minute, per-job signed read URLs. It validates their origin and exact object path before use, does not follow redirects, and must not log URLs, tokens, image bytes, or raw provider errors.
- The result upload grant is requested only after inference, after a fresh lease/cancellation check, and is bound to the job's database-owned output path with upsert disabled. Supabase Storage's `createSignedUploadUrl` API does not expose a shorter expiry; the resulting token lasts two hours. This is a remaining bearer-credential exposure window and must not be described as a five-minute grant.
- The worker uses one job at a time, heartbeats the current lease, and may complete only with that lease token. Failed or stale results are removed by prefix-based retention cleanup.
- Flutter's remote feature flag defaults to off. Enable it for a test build with `--dart-define=DOLABI_REMOTE_TRY_ON_ENABLED=true`; do not enable a public pilot until the security, deletion, retention, and end-to-end gates pass.
- Consent must precede uploading the temporary per-job person image. This image is not the profile photo and must not be copied to `UserProfile.personPhotoPath`.

## Model files, licensing, and attribution

Model weights are downloaded at runtime to a private cache and are not committed, bundled in Flutter, or baked into the container. The current SHA-256 manifest detects changes after first download (trust-on-first-use); it is not an independent publisher checksum. Add independently verified expected hashes and keep the cache private before production use.

CatVTON is used for this academic, non-commercial project with attribution and the applicable CC BY-NC-SA 4.0 obligations, including ShareAlike obligations for adaptations where applicable. This is not a grant of commercial-use rights. Review the separate licenses and redistribution terms for Stable Diffusion Inpainting, the VAE, Detectron2, DensePose, SCHP, and every downloaded checkpoint/dependency. Do not redistribute model weights until those terms are verified.
