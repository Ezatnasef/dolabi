# Dolabi CatVTON Virtual Try-On Integration Plan

**Date:** 2026-11-15  
**Status:** Implementation in progress; not production-ready. Local Flutter and Python checks pass, and a two-user pgTAP suite plus Deno auth tests are prepared, but database/Edge tests, Docker, live storage, and GPU inference remain unverified.

## 1. Summary

Integrate the already-selected masked CatVTON implementation into Dolabi's existing Virtual Try-On screen. Keep Flutter and Supabase as the authenticated control plane, add persistent Postgres jobs and private job media, and run inference in a separate Python GPU worker that polls and claims leased jobs. Preserve the existing manual Kaggle/import-and-save workflow until the integrated path passes end-to-end tests.

The supplied Kaggle run establishes a **10/10 experimental batch** on a Tesla T4, at a mean 121.01 seconds per garment and 768 x 1024 PNG output. It does not establish a production service, clean-container reproducibility, or quality on user images. The worker's first locked baseline must match that successful run, including VAE `c01e0282cf0708e7fdecf07fb5f9089f5bc61c79`; do not edit the existing embedded notebook's VAE silently.

## Implementation progress

Status definitions: **PASS** means acceptance criteria were executed and verified; **PARTIAL** means code or tests exist but verification is incomplete; **BLOCKED** means external tooling, credentials, hardware, or authorization is required; **NOT IMPLEMENTED** means the required work is absent. No task is complete until its acceptance criteria are verified.

| Task | Status | Evidence / remaining gate |
|---|---|---|
| T001 | PARTIAL | Worker scaffold, pinned revisions, Dockerfile, environment template, and license/setup README exist. The dependency list is not a full resolved lock; clean container build and expected artifact hashes remain unverified. |
| T002 | PARTIAL | Signature/MIME/size/pixel validation, EXIF orientation, and pinned CatVTON crop/padding algorithms are implemented. Synthetic tests cover corrupt/truncated images, EXIF orientation, exact preprocessing, masks, and PNG output; broader adversarial fixtures remain. |
| T003 | PARTIAL | Runtime uses the pinned CatVTON AutoMasker/DensePose/SCHP path and validates masks. GPU/model initialization and mask quality are unverified. |
| T004 | PARTIAL | One-time CatVTON loader/inference uses experiment parameters and validates PNG output. No compatible GPU has been available to run it. |
| T005 | BLOCKED | Controlled VAE comparison requires the approved T4 environment; the notebook and historical reports remain unchanged. |
| T006 | PARTIAL | Migration defines owner-scoped jobs, protected client columns, private Storage policies, and unique per-lease result paths. A two-user pgTAP RLS/ownership suite is present at `supabase/tests/try_on_jobs_rls.test.sql`; it has not been run against PostgreSQL. |
| T007 | PARTIAL | Authenticated Edge Function supports user and worker actions, including a lease-checked result-upload grant created immediately before upload. Deno type-check, function tests, and deployment are unavailable. |
| T008 | PARTIAL | Atomic claim, heartbeat, idempotent completion, failure transitions, lease recovery, and lease-unique result object names are implemented. Worker tests cover cancellation and output-grant binding; database concurrency and stale-worker behavior are not tested. |
| T009 | PARTIAL | Account deletion removes both media buckets before deleting Auth; the protected cleanup action retries input deletion and expires abandoned/unsaved media with explicit failure counts. Storage failure and retention tests are not run; an hourly scheduler must be configured independently of the GPU worker. |
| T010 | PARTIAL | Two-user pgTAP ownership/RLS tests and Deno account-deletion authentication tests exist. Neither suite could be run because PostgreSQL/Supabase CLI and Deno are unavailable; live Storage RLS remains unverified. |
| T011 | PARTIAL | Worker liveness/readiness, polling, lease heartbeat, retries, cancellation checks, and shutdown are implemented. Worker lifecycle tests and runtime readiness probes remain. |
| T012 | PARTIAL | Worker validates five-minute signed read URLs and exact paths, and requests an output grant after inference. Supabase `createSignedUploadUrl` has a fixed two-hour validity; the grant is one-object/upsert-disabled, but live semantics and upload behavior remain unverified. |
| T013 | PARTIAL | Safe error codes and timing/GPU metrics are present. Fault-injection, metrics validation, and operational dashboards remain. |
| T014 | PARTIAL | Python `compileall`, `pytest` (22 passed), and `unittest` (22 passed) pass locally. Clean image, live storage, and GPU smoke tests remain. |
| T015 | PARTIAL | Public account-checked local-ID-to-remote-UUID resolver is implemented. Dedicated resolver/account-switch tests remain. |
| T016 | PARTIAL | Separate remote job model/repository, upload/status/delete operations, idempotency, and Riverpod providers exist. Broader typed-failure and account-isolation coverage remains. |
| T017 | PARTIAL | Existing screen now has temporary-photo selection, explicit consent, remote submission/status/result actions, and the manual fallback. Widget/resume/privacy UX tests remain. |
| T018 | PARTIAL | Arabic and English ARB messages and generated localization are present. RTL/LTR, accessibility, theme, and small-screen UI validation remains. |
| T019 | PARTIAL | Full Flutter suite: 129 passed, one existing test skipped. `flutter analyze --no-pub lib test` reports no issues; required live upload/polling/account-switch and external integration cases remain unverified. |
| T020 | PARTIAL | Docker/environment templates and deployment instructions exist. Clean build, GPU runtime configuration, and host comparison remain. |
| T021 | BLOCKED | Full synthetic end-to-end and the 100-input acceptance run require deployed Supabase and an approved GPU host. |
| T022 | BLOCKED | Reversible flag is implemented and defaults off. Pilot activation, production readiness, and external verification are intentionally not done. |

### Implementation deviations

- User-facing job operations use a new `try-on-jobs` Edge Function; the pre-existing `virtual-try-on` 410 endpoint remains untouched until replacement validation. The feature flag defaults to off.
- The worker uses a small standard-library health server instead of introducing a web framework dependency.
- Each worker lease receives a unique result object path to prevent an expired worker from occupying the active attempt's destination. Retention cleanup removes all objects under the job prefix.
- Output upload grants are requested only after inference and a fresh lease/cancellation check. Supabase Storage's signed-upload API currently fixes their expiry at two hours; they are scoped to one database-owned path with upsert disabled.
- Preprocessing mirrors the pinned CatVTON `resize_and_crop` and `resize_and_padding` functions; EXIF normalization and explicit size/signature checks are added at the input boundary.
- The workspace and `dolabi_app/` contain no Git metadata, so branch and pre-existing worktree state cannot be confirmed.

### Validation record

- **Passed:** `flutter gen-l10n`; `dart format` on the four recovery-candidate Dart files (no changes); `flutter analyze --no-pub lib test` (no issues); `flutter test --no-pub --concurrency=1` (129 passed, one existing test skipped).
- **Passed:** `flutter build apk --debug --no-pub` built the debug APK. Gradle/AGP/Kotlin and Android SDK XML compatibility warnings remain; this is not device runtime verification.
- **Passed:** `python -m compileall`, `python -m pytest -q` (22 passed), and `python -m unittest discover` (22 passed), including bounded downloads, exact signed-object binding, cancellation before inference/upload, and upload-grant path matching.
- **Prepared, not run:** `supabase/tests/try_on_jobs_rls.test.sql` exercises two-user job visibility, owner/garment constraints, client mutation denial, worker RPC privileges, and Storage-policy helper decisions. Run with `supabase test db` against local Supabase when available. It does not substitute for a live Storage integration test.
- **Prepared, not run:** delete-account auth freshness Deno tests. Deno type-check/function tests, PostgreSQL migration tests, RLS execution, and signed-URL behavior are unavailable; `deno`, `psql`, Supabase CLI, and Docker are not installed.
- **Blocked:** container/dependency resolution, real CUDA/T4 inference, controlled VAE comparison, deployment, and end-to-end latency/cost measurement.
- **Not performed:** paid hosting, production changes, public deployment, or use of real user photos.

### Save-conflict recovery

The workspace has no Git metadata, and the reported stale-save notifications did not include file contents or full paths. A timestamped external backup was created for the current on-disk recovery candidates and hash-verified. Searches found no current patch or editor recovery file containing the missing proposed changes. Therefore, the latest saved files were preserved and re-read, but the missing unsaved edits cannot be reconstructed or claimed as recovered. The original notifications' basename-only `README.md` and `build.gradle.kts` entries also do not identify a unique path.

Dolabi is an academic, non-commercial project. Technical implementation can proceed under the documented non-commercial license, with attribution, applicable ShareAlike obligations, and separate review of every model/checkpoint license. Do not claim commercial rights or put model weights in the repository or container image.

## 2. Baseline architecture observed before implementation

### Application and backend

- Flutter initializes Supabase with the publishable key in [`lib/main.dart`](../../lib/main.dart#L25), tracks auth changes, and scopes repositories to the active account. [`lib/core/services/auth_service.dart`](../../lib/core/services/auth_service.dart) wraps Supabase Auth.
- State management is Riverpod; routing uses GoRouter. Supabase handles Auth, Postgres/PostgREST, private Storage, and Deno Edge Functions. At the time of this baseline inspection, no active Python inference API or job processor existed; the new worker is still undeployed.
- [`supabase/functions/virtual-try-on/index.ts`](../../supabase/functions/virtual-try-on/index.ts) returns HTTP 410 (except OPTIONS); it is not an API implementation. [`supabase/functions/delete-account/index.ts`](../../supabase/functions/delete-account/index.ts#L4) deletes the authenticated user's objects from `wardrobe-media` before deleting the Auth account.
- [`supabase/migrations/20261105173000_wardrobe_sync.sql`](../../supabase/migrations/20261105173000_wardrobe_sync.sql) creates user-scoped `profiles`, `clothing_items`, outfits, and planner tables, owner-based RLS, and a private `wardrobe-media` bucket. [`supabase/migrations/20261106210000_recommendation_history.sql`](../../supabase/migrations/20261106210000_recommendation_history.sql) adds recommendation history. There is no `try_on_jobs` table or try-on-specific Storage policy in the migrations inspected.
- [`lib/features/closet/data/supabase_wardrobe_repository.dart`](../../lib/features/closet/data/supabase_wardrobe_repository.dart#L532) maps local integer `ClothingItem.id` values to remote Supabase UUIDs in account-scoped preferences. Its current mapping helpers are private. The server must receive and validate the **remote UUID**; local-only/offline garments must be synchronized before submission.
- The repository creates signed `wardrobe-media` URLs with a 3,600-second expiry. A signed URL is a temporary bearer credential, not an ownership proof and must never be persisted as job metadata.
- [`ml/requirements.txt`](../../ml/requirements.txt) is for existing ML work and pins NumPy 2.2.6. The CatVTON automatic-mask notebook explicitly rejects NumPy 2 or later. Do not reuse this shared ML environment for the worker; give the worker an isolated, pinned Python environment/container.

### Existing Try-On flow and reusable behavior

- [`lib/features/try_on/presentation/try_on_screen.dart`](../../lib/features/try_on/presentation/try_on_screen.dart#L175) selects a person image and supported upper-body garment, validates local image bytes, asks consent, and creates a transient job. It packages images plus the Kaggle notebook for manual sharing, opens Kaggle, imports an image, previews, and lets the user save or discard.
- The current person image is `UserProfile.personPhotoPath`. Choosing a temporary job image must not save over or delete that profile image.
- [`lib/core/services/manual_try_on_workflow.dart`](../../lib/core/services/manual_try_on_workflow.dart#L45) defines a local-only `TryOnJob`; its timestamp ID and status transitions are not a server queue. `TryOnImageValidator` accepts PNG/JPEG/WebP, rejects empty/over-20-MiB input and rejects images above 40 million pixels.
- [`LocalTryOnResultStore`](../../lib/core/services/manual_try_on_workflow.dart#L294) persists imported results on the device/browser, scoped by account. Its save, reopen, delete, and account-isolation behavior should remain available during migration.
- [`lib/providers/app_providers.dart`](../../lib/providers/app_providers.dart#L100) registers `ReplicateTryOnService`; [`lib/core/services/replicate_try_on_service.dart`](../../lib/core/services/replicate_try_on_service.dart) is disabled and throws. The screen follows the manual workflow and has no active Replicate call.
- Focused existing tests: [`test/unit/manual_try_on_workflow_test.dart`](../../test/unit/manual_try_on_workflow_test.dart) and [`test/web_try_on_image_store_test.dart`](../../test/web_try_on_image_store_test.dart). These cover local workflow/storage, not a remote job or GPU inference.

### Evidence conflict to resolve in implementation documentation

The 2026-11-14 [`ml/virtual_try_on/catvton/CATVTON_T4_FEASIBILITY.md`](../../ml/virtual_try_on/catvton/CATVTON_T4_FEASIBILITY.md) and [`docs/finalization/CATVTON_VERIFICATION_REPORT.md`](../finalization/CATVTON_VERIFICATION_REPORT.md) say real inference was blocked/not tested at that time. The separately supplied `F:\Projects\Dolabi\New folder\catvton-kaggle.ipynb` and `catvton_report.csv` contain later saved execution evidence: ten successful outputs and the timings stated above. Treat the latter as evidence for that particular experiment, not evidence that the checked-in notebook or worker is now reproducible. Reconcile report dates and provenance when the worker baseline is documented; do not overwrite historical reports to imply they were true at the earlier date.

## 3. Existing files to reuse, modify, and add

### Reuse without replacing

| Existing file | Reuse |
|---|---|
| `lib/features/try_on/presentation/try_on_screen.dart` | Extend the existing screen and user consent; retain preview/save/delete and manual import fallback. |
| `lib/core/services/manual_try_on_workflow.dart` | Reuse local image validation and existing local result store. Keep local `TryOnJob` semantics separate from the new persisted remote job model. |
| `lib/features/closet/data/supabase_wardrobe_repository.dart` | Add a public, account-checked resolver for a local garment ID to its remote UUID; return an explicit unavailable/not-synced outcome rather than guessing. |
| `lib/features/closet/data/wardrobe_repository.dart` | Extend only if remote-ID resolution belongs in the repository contract; preserve non-Supabase/demo repository behavior. |
| `lib/providers/app_providers.dart` | Register the Supabase try-on repository/service and account-scoped providers using existing Riverpod patterns. |
| `test/unit/manual_try_on_workflow_test.dart`, `test/web_try_on_image_store_test.dart` | Keep as regression tests; add focused remote-job and UI tests in the existing test organization. |
| `ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb` | Keep as manual/reproducibility reference. Do not change its VAE or inference settings as part of worker setup. |

### Existing files extended or selected for extension

- `lib/features/try_on/presentation/try_on_screen.dart`
- `lib/core/services/manual_try_on_workflow.dart` only if a narrow shared validation extraction is justified; avoid merging local and remote job state into one model.
- `lib/features/closet/data/wardrobe_repository.dart`
- `lib/features/closet/data/supabase_wardrobe_repository.dart`
- `lib/providers/app_providers.dart`
- Existing localization source files (inspect `lib/core/l10n/` and generation convention first) for remote-job statuses, errors, privacy/third-party processing consent, and retry actions.
- `supabase/functions/virtual-try-on/index.ts` or, preferably, a small set of clearly named authenticated job Edge Functions replacing the 410 stub.
- `supabase/functions/delete-account/index.ts` to clean up try-on media as well as `wardrobe-media`.
- A new Supabase migration following the timestamp naming convention in `supabase/migrations/`.
- `pubspec.yaml` only if a narrowly needed Flutter dependency is identified; do not add one by default.

### New files proposed

```text
backend/catvton_worker/
  Dockerfile
  requirements.lock
  .env.example
  README.md
  app/
    main.py                 # health/readiness and internal worker endpoints
    settings.py             # typed config, no secret defaults
    worker.py               # queue poll, lease, heartbeat, shutdown
    inference/
      artifacts.py          # pinned source/checkpoint validation and cache
      preprocessing.py      # decode, orientation, resize/crop, upper mask
      catvton_runtime.py    # process-wide, one-time model load and inference
      output.py             # PNG/dimensions/safety output validation
    services/
      supabase_storage.py   # short-lived object URLs only
      job_api.py            # internal claim/heartbeat/complete calls
    models/
      errors.py             # structured internal error codes
  tests/
    test_image_validation.py
    test_preprocessing.py
    test_output_validation.py
    test_job_lifecycle.py
    test_inference_smoke.py # GPU-gated, approved test images only
```

Flutter and Supabase file names are provisional; match established naming/localization conventions when implementation starts. Do not create these files during this planning task.

## 4. CatVTON runtime and reproducible configuration

### Baseline from the successful supplied run

| Setting | Successful experiment evidence |
|---|---|
| Source implementation | `zhengchong/CatVTON` author Space revision `24a6952918a8c6168b89ae32ad61e7e447e3987b`; the checked-in notebook uses the same source revision. |
| CatVTON checkpoint | `zhengchong/CatVTON`, revision `2969fcf85fe62f2036605716f0b56f0b81d01d79`, `mix-48k-1024/attention`. |
| Inpainting base | `stable-diffusion-v1-5/stable-diffusion-inpainting`, revision `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb`. |
| VAE for 10/10 run | `stabilityai/sd-vae-ft-mse`, revision `c01e0282cf0708e7fdecf07fb5f9089f5bc61c79`. |
| Auto-mask code/checkpoints | Detectron2 revision `247691a1c292654867deb35cabb27f18d75a1363`; DensePose and SCHP checkpoints downloaded from the pinned CatVTON model repository. |
| Runtime recorded in saved notebook | Python 3.13.16; PyTorch 2.11.0+cu130 (CUDA build 13.0); Diffusers 0.35.2; Transformers 4.57.1; Detectron2 0.6; torchvision 0.26.0+cu130; Tesla T4, compute capability 7.5. |
| Other explicit package pins in the notebook | Accelerate 1.10.1; Hugging Face Hub 0.36.0; Safetensors 0.6.2; OpenCV headless 4.11.0.86; fvcore 0.1.5.post20221221; OmegaConf 2.3.0; pycocotools 2.0.10; iopath 0.1.10; yacs 0.1.8; termcolor 2.5.0; tabulate 0.9.0; cloudpickle 3.1.1. |
| Input handling | PNG/JPEG/WebP image decode; max file 20 MiB and max 40 million pixels in the notebook workflow; person image resized/cropped and garment resized/padded to 768 x 1024. Validate the exact notebook source and EXIF/orientation behavior while extracting the worker preprocessing. |
| Mask | Automatic DensePose/SCHP upper-body mask, created before diffusion model load and released to reduce peak VRAM; mask dimensions must equal person dimensions and be non-uniform. |
| Inference | One `cuda:0` Tesla T4; FP16, 50 steps, guidance scale 2.5, width 768, height 1024; no BF16, TF32, xFormers, or pooled multi-GPU memory. Output saved and validated as PNG, 768 x 1024. |
| Measured results | CSV: 10/10 success; 119.93-123.35 seconds, 121.01-second mean; per-row 4.14 GiB peak allocated and 5.64 GiB reserved. Separate demo output reports a 7.63 GiB reserved peak; do not generalize the batch number to every job. |

The run reports a 1.89-second pipeline load after model downloads/cache are present and 9.77-second example auto-mask. These are isolated saved samples, not cold-container start or production SLOs. The 10-garment test uses a public demo person and test garment dataset, not Dolabi account images.

### Dependency/environment decisions

- Build a dedicated worker image and lock the complete successful-run dependency set. Do not install CatVTON into `ml/requirements.txt`, the app's Python tooling, or the pre-existing workspace `.venv`.
- `ml/requirements.txt` pins NumPy 2.2.6 while the auto-mask notebook rejects NumPy 2+. The worker must isolate NumPy and its Detectron2/OpenCV dependencies. Capture `pip freeze`, CUDA wheel/index details, and image digest from the clean worker smoke test; the saved notebook does not report every transitive package version.
- Use the recorded Python/PyTorch/CUDA combination as the reproduction target, but verify the chosen CUDA container/base image and Detectron2 build compatibility before locking it. The upstream README's Python 3.9.0 install example differs from the observed Python 3.13.16 experiment; do not infer general compatibility from a single Kaggle runtime.
- Download only allow-listed, pinned model files into a persistent worker cache once per deployment/worker lifecycle. Never download weights per job, check weights into Git, or bake them into a redistributable container image. Validate revision, expected files, and hashes before readiness.
- If the clean worker cannot reproduce the configuration, stop at the isolated runtime gate and report the exact incompatibility; do not upgrade/retrain/replace CatVTON or adjust inference parameters to mask a failure.

### Controlled VAE discrepancy test

The successful `New folder` notebook and 10-job CSV use VAE revision `c01e0282cf0708e7fdecf07fb5f9089f5bc61c79`. The checked-in `ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb` and November 14 feasibility note use `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44`. The worker baseline starts with `c01e...` because that is the 10/10 evidence. A separate controlled comparison may compare the two revisions using identical pinned source/base/checkpoint, same person/garment/mask, seed, T4, preprocessing, and inference parameters. Record image metrics, visual review, inference time, and VRAM. Change the embedded notebook or worker baseline only if the experiment provides evidence and the project owner approves; otherwise retain `c01e...` for the worker and keep the notebook untouched.

## 5. Python worker and API architecture

### Runtime responsibilities

- FastAPI (or a minimal Python HTTP app) exposes only liveness/readiness and authenticated internal operations; the long-running worker loop claims jobs independently. The public user API remains Supabase Edge Functions; Flutter never calls the GPU worker directly.
- Load CatVTON and mask dependencies once after configuration, pinned artifacts, CUDA, and GPU checks succeed. Readiness is false until the full model is ready. Health output contains only safe booleans/version identifiers and no filesystem paths, tokens, signed URLs, or user data.
- Process one job per T4 initially. Use `torch.inference_mode()`, FP16, deterministic handling of the job's seed where appropriate, per-job timing/VRAM metrics, and cleanup in `finally`. Concurrency is an explicit later benchmark, not an assumption.
- Download only the job-authorized person and garment bytes; the garment path comes from the verified remote wardrobe row, not from caller input. Decode/validate both images on the worker, apply tested preprocessing and upper mask, infer with the pinned pipeline, validate PNG signature/format/size, upload to the job's output object, then report a safe completion result.
- Map failures to stable codes: `INVALID_IMAGE`, `UNSUPPORTED_IMAGE`, `IMAGE_TOO_LARGE`, `GARMENT_NOT_FOUND`, `GPU_UNAVAILABLE`, `MODEL_LOAD_FAILED`, `CUDA_OUT_OF_MEMORY`, `INFERENCE_TIMEOUT`, `STORAGE_UPLOAD_FAILED`, `JOB_LEASE_LOST`, `WORKER_RESTARTED`, `DATABASE_UPDATE_FAILED`. Store a sanitized user message separately from restricted operational logs.

### Worker lifecycle and queue processing

1. Worker authenticates to a private claim endpoint using a rotated worker credential held only in server secrets.
2. A database function claims one oldest eligible queued job atomically (`FOR UPDATE SKIP LOCKED` or equivalent), creates a lease, increments attempts, and returns only verified job data.
3. Worker obtains narrowly scoped, short-lived input download and result upload grants; it never receives Supabase service-role access.
4. Worker heartbeats the lease; on success it uploads a validated PNG and calls an authenticated completion operation with the job ID, current lease token, and expected result path.
5. Completion is idempotent and accepted only for the current unexpired lease and expected job object path. A stale/duplicate worker cannot overwrite another result.
6. Retry transient network/storage faults with a bounded policy (for example, at most three attempts with backoff). Do not retry malformed images, authorization failures, cancellation, or repeat CUDA OOM on the same GPU. Stale leases are recoverable after worker restart.
7. Graceful shutdown stops new claims and either finishes or releases/lets expire the active lease. Cancellation marks the job and prevents persisting a late result; CUDA inference may not be interruptible immediately.

## 6. Supabase schema and job contract

### Proposed `public.try_on_jobs`

| Column | Type/constraint intent |
|---|---|
| `id` | Server-generated UUID primary key. |
| `user_id` | Non-null FK to `auth.users(id)` with deletion cascade. |
| `garment_id` | Non-null FK to `public.clothing_items(id)` (remote UUID); enforce same-owner garment association using a composite FK or trusted create-job validation. |
| `person_image_path` | Server-generated path in private `try-on-media`; never accepted as an arbitrary client path. |
| `result_image_path` | Nullable private output path; never a signed URL. |
| `status` | Constrained enum/text: `awaiting_upload`, `queued`, `processing`, `completed`, `failed`, `cancelled`, `expired`. |
| `error_code`, `error_message` | Nullable allow-listed code and sanitized message. No traceback, token, signed URL, or user image data. |
| `attempts` | Nonnegative server-managed attempt count. |
| `idempotency_key` | Client-generated UUID; unique with `user_id`. Store/request-fingerprint behavior must reject same key with changed inputs. |
| `worker_lease_until` | Nullable timestamp for active claim/recovery. Also store an unguessable lease token or equivalent in a restricted place. |
| `created_at`, `started_at`, `completed_at`, `expires_at` | Server timestamps for creation, first processing, terminal state, and retention. |
| `cancel_requested_at` | Optional timestamp to prevent a late worker result when GPU execution cannot be interrupted. |

Use indexes for `(user_id, created_at DESC)` and eligible queue jobs/lease expiry. Enforce state transitions and terminal immutability in a trusted RPC/Edge path; clients cannot write status, paths, attempts, or ownership. Decide whether `awaiting_upload` has a short expiry; clean abandoned uploads. Only status endpoint/admin worker can mutate jobs.

### Proposed external operations

| Operation | Purpose and response |
|---|---|
| `POST /functions/v1/virtual-try-on` or `POST /functions/v1/try-on-jobs` | Authenticated create request containing remote `garment_id`, `idempotency_key`, and declared image metadata only. Verify JWT; resolve/verify garment ownership; create `awaiting_upload` job and server-generated path; return job ID plus a short-lived, object-scoped upload grant. Reject unauthenticated, unsynced or foreign garment. |
| Storage upload | Flutter uploads the temporary person image only to the path/grant for that job. Bucket is private. Enforce byte cap and allowed content type at upload, then decode/validate signature, actual format, pixel count and dimensions in worker before inference. |
| `POST /functions/v1/try-on-jobs/:id/submit` | Authenticated owner-only transition after checking the exact expected uploaded object. Return `202 queued`; repeated same idempotent submission returns current job state. |
| `GET /functions/v1/try-on-jobs/:id` | Authenticated owner-only status. For completed jobs, mint a fresh short-lived result URL at read time. Foreign and nonexistent IDs return the same non-disclosing `404`. |
| `GET /functions/v1/try-on-jobs` | Authenticated owner-only recent jobs for screen restoration/resume. Bound pagination and response size. |
| `DELETE /functions/v1/try-on-jobs/:id` | Authenticated owner-only cancellation/deletion intent, then cleanup input/result objects and metadata idempotently. Running work may finish but must discard output after cancellation. |
| Private worker `claim`, `heartbeat`, `complete`, `fail` | Worker credential only. Claim is atomic; heartbeat/complete/fail require current lease, expected state, and request replay protection. Never expose the worker credential or private endpoint to Flutter. |

Use the existing Edge Function only if its current route contract remains clear; otherwise create small named functions under `supabase/functions/`. Never assume Edge Functions can load or host the GPU model. Responses expose structured safe error codes, never raw Deno/Python traces.

## 7. RLS, Storage, and privacy design

- Add a new `try-on-media` bucket with `public=false`; avoid mixing temporary/result lifecycle with long-lived wardrobe media. Owner paths should include server-generated user/job identifiers. Client may upload only its own job input using a scoped grant; direct list/read/write of other users' job objects is denied.
- RLS on `try_on_jobs`: user may `SELECT` only where `user_id = auth.uid()`. Deny direct client `INSERT`, `UPDATE`, and status/path mutation. Trusted Edge/service operations use server-only credentials and re-check the JWT owner and remote garment `user_id`. Any `SECURITY DEFINER` claim/cleanup function must set a fixed safe `search_path`, revoke default/public execution, and grant execution only to the intended server role.
- Edge Function derives the user ID from verified JWT, never request JSON. Resolve `garment_id` to `clothing_items.id` and verify `clothing_items.user_id = auth.uid()`. Reject local integer IDs, arbitrary Storage paths, other-user IDs, and URLs.
- Flutter's local-to-remote garment mapping lives in app preferences and is not server authority. Add an explicit remote-ID resolver; if it is absent or the garment is not synced, block with a localized retry/sync message rather than submitting a local integer.
- Worker receives least-privilege, per-object short-lived signed download/upload grants from trusted server operations. It does not get the Supabase service-role key. Persist paths only; sign on demand and redact signed URLs from logs.
- Consider separate input and output prefixes within the private bucket. Never return public URLs or list bucket contents to the client. A user fetches only their output via the authorized job endpoint.
- Preserve explicit consent; disclose that the person image and garment are processed by Dolabi's backend and the selected GPU host. Consent refusal must occur before upload or job creation. Do not use real user photos in tests without authorization.
- Initial validation should align with the app's 20 MiB and 40-million-pixel limits, but remain independently implemented server-side. Check magic bytes/decoder, actual format, dimensions, orientation, decompression-bomb limits, supported upper-body category, generated output, and request rate.
- Proposed academic pilot retention (confirm before implementation): delete person inputs immediately after successful inference; remove failed/abandoned inputs within 24 hours; delete unsaved outputs/jobs after 30 days; retain a user-saved result until user deletion or account deletion. Store `expires_at` and run a scheduled cleanup operation.
- Update `supabase/functions/delete-account/index.ts` to remove both buckets and ensure `try_on_jobs` cascade/metadata cleanup is complete before Auth deletion. Existing code handles only `wardrobe-media`.
- Log job ID, state, timings, image dimensions, and GPU memory only. Do not log image bytes, signed URLs, credentials, or raw provider errors. Encrypt transport, rotate worker secrets, and keep operational logs access-controlled.

## 8. Flutter integration design

- Keep `TryOnScreen`; do not create a duplicate screen. Introduce a persisted remote job DTO/repository/service and Riverpod providers scoped to the current account.
- Preserve the local `TryOnJob` for the manual workflow or give the remote model a distinct name (`RemoteTryOnJob`) so the temporary timestamp ID cannot be confused with a server UUID.
- Replace "use/replace profile photo to start a try-on" with selecting a temporary person image per job. Keep existing profile photo display as an optional starting/default image only; do not save or delete it as a side effect of a job.
- On submit: validate local image, ask consent, resolve the garment's remote UUID, create idempotent job, upload bytes using scoped target, submit, then display job ID/state. Do not keep indefinite in-memory image bytes after upload.
- Render initial/selecting/uploading/queued/processing/completed/failed/cancelled/expired states, with Arabic/English localization, RTL/LTR, theme, accessible labels, and clear retry/delete actions.
- Use bounded status polling with backoff while a job is active; stop polling when screen/app is inactive and resume from server job history when the user returns. Re-fetch status to mint a new signed URL after expiry.
- Completed output reuses the existing preview/save UI where practical. Preserve `LocalTryOnResultStore` and existing local/manual results during rollout; clearly distinguish local imported results from server jobs/results.
- Account switch/sign-out cancels timers and invalidates account-scoped providers. Never show an old account's job/image. Handle offline/unsynced garments without accidentally enqueueing duplicates; persist idempotency key until create outcome is known.

## 9. GPU hosting recommendation

For low-volume academic testing, a **serverless GPU worker** is the initial pilot candidate, subject to privacy review and user/provider approval. The previous [deployment comparison](./CATVTON_DEPLOYMENT_COMPARISON.md) recorded Modal T4 at $0.000164/GPU-second, about $0.01985 GPU time for a 121.01-second run, excluding CPU/RAM, volume, egress, cold start, retries, and taxes. That arithmetic is a GPU-only estimate, not a provider benchmark. A Runpod L4 Pod was listed at $0.69/hour and Hugging Face A10G at $1/hour; those GPUs do not establish the Kaggle T4 runtime.

Validate actual worker cold start (image boot + model cache restore + pipeline load), warm inference, VRAM, availability, queue wait, network transfer, and full bill before selecting a provider. Cache exact pinned weights on persistent storage, not per request. A dedicated GPU charges idle time; managed endpoints simplify hosting but have higher always-on cost. No reliable free permanent GPU host was evidenced. Kaggle remains for manual experiments only.

Do not create a provider account, deploy, or purchase compute as part of this plan. A local CPU test can cover validation and queue logic, but a full useful inference acceptance test requires the approved CUDA/T4-class GPU.

## 10. Environment variables and secret handling

Names below are proposed. Resolve exact naming during implementation and record only dummy values in `.env.example`.

| Variable | Consumer | Secret? | Use |
|---|---|---:|---|
| `SUPABASE_URL` | Worker | No | Supabase project URL. |
| `SUPABASE_ANON_KEY` | Flutter/Supabase local config only | No, publishable | Client key; never elevate it to worker authority. |
| `SUPABASE_SERVICE_ROLE_KEY` | Supabase Edge Function only, if needed | **Yes** | Server-side admin actions only. Never in worker image, `.env.example` value, logs, or Flutter. Prefer narrowly scoped signed grants/RPC over giving this to worker. |
| `TRY_ON_WORKER_SECRET` | Worker and trusted Edge Function | **Yes** | Rotatable worker authentication for claim/heartbeat/completion. Keep only in server secret stores. |
| `TRY_ON_BUCKET` | Edge/worker config | No | Private bucket name, proposed `try-on-media`. |
| `CATVTON_SOURCE_REVISION` | Worker build/runtime | No | `24a6952918a8c6168b89ae32ad61e7e447e3987b`. |
| `CATVTON_MODEL_REVISION` | Worker build/runtime | No | `2969fcf85fe62f2036605716f0b56f0b81d01d79`. |
| `CATVTON_BASE_REVISION` | Worker build/runtime | No | `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb`. |
| `CATVTON_VAE_REVISION` | Worker build/runtime | No | Initial experimental baseline `c01e0282cf0708e7fdecf07fb5f9089f5bc61c79`; changed only after the controlled comparison and approval. |
| `DETECTRON2_REVISION` | Worker build/runtime | No | `247691a1c292654867deb35cabb27f18d75a1363`. |
| `MODEL_CACHE_DIR` | Worker | No | Persistent cache path; never put weights in source control. |
| `WORKER_POLL_INTERVAL_SECONDS`, `WORKER_LEASE_SECONDS`, `WORKER_MAX_ATTEMPTS` | Worker | No | Bounded queue/lease/retry configuration, validated at startup. |
| `TRY_ON_MAX_IMAGE_BYTES`, `TRY_ON_MAX_IMAGE_PIXELS`, `TRY_ON_RESULT_RETENTION_DAYS` | Edge/worker/cleanup | No | Server-enforced limits and retention settings; do not weaken based on client input. |
| `HF_TOKEN` | Worker build/runtime only if future access requires it | **Yes** | Not required for the currently pinned public sources according to the notebook; omit by default. Never place in Flutter. |

No values from `supabase.env.json` or any local secret file were inspected or copied into this plan. Keep local secret files out of version control and do not print their contents during implementation.

## 11. Testing plan and measurable acceptance criteria

### Unit and worker tests

- Decode valid JPEG/PNG/WebP; reject wrong signature, corrupt/empty bytes, MIME mismatch, missing file, >20 MiB, >40 million pixels, invalid dimensions, unsupported garment category, and invalid/empty mask.
- Verify person crop and garment padding produce 768 x 1024 and match the notebook's pixel behavior for approved fixtures.
- Mock model/Storage to test load-once behavior, queue claim, lease heartbeat, duplicate claim rejection, bounded retry, stale worker, cancellation, graceful shutdown, and completion idempotency without a GPU.
- GPU smoke test on approved public/synthetic image pair verifies exact pins, FP16, mask, successful PNG decode/format/768 x 1024, timing, allocated/reserved memory, and second-job reuse without reloading weights.
- Compare VAE revisions only in the controlled test described above; do not change output configuration based only on one visual impression.

### Supabase/API security tests

- Missing, invalid, expired JWT; user A attempting user B job/garment/path/result; direct client status/path/ownership mutation; wrong owner upload/download/delete.
- Idempotency replay returns same job; different body under same key returns `409`; repeated submit/delete is safe.
- Concurrent workers cannot claim the same job; expired lease recovers; late completion cannot overwrite a newer lease or cancelled job.
- Signed upload/download URLs are short-lived and scoped; expired results can be re-authorized only by the owner; no signed URL persisted in Postgres.
- Account deletion removes job row and every object in both buckets; scheduled expiry removes abandoned input and unsaved output.
- Rate limit and queue cap, timeout, provider outage, storage outage, CUDA OOM, invalid image, duplicate job, database write failure, and safe user error mapping.
- Verify worker/service-role secrets are absent from Flutter assets, API responses, logs, and built mobile/web bundles.

### Flutter tests

- Consent rejection results in zero uploads/job requests; selected remote UUID is correct and local integer is never sent as the server garment UUID.
- Upload/progress/status/success/error/cancel/expired states, bounded polling, leaving and returning to a job, URL refresh, duplicate tap handling, and offline behavior.
- Account switching invalidates prior job data; profile `personPhotoPath` remains unchanged after temporary image try-on; old local imported-result tests still pass.
- Arabic/English strings, RTL/LTR, light/dark theme, narrow screens, and accessibility semantics.

### End-to-end test and reporting

Use synthetic or explicitly approved public images only. Test Flutter → authenticated Edge Function → Postgres job → private input Storage → leased worker → exact CatVTON → private result Storage → authorized Flutter result. Record each value separately: image upload duration, queue wait, worker startup/model load/cache restore, auto-mask duration, warm inference time, output upload, total time, GPU allocation/reservation, retries/failures, and actual billed cost.

The Kaggle warm-run baseline is mean 121.01 seconds, range 119.93-123.35, 10/10 successes, and 4.14 GiB allocated / 5.64 GiB reserved in those batch rows. Proposed initial gates (not existing results): p95 warm inference <=150 seconds on the same GPU class; 100% valid 768 x 1024 PNG among completed jobs; at least 95% successful jobs over 100 valid approved test inputs; zero cross-user access; zero duplicate concurrent claim; and a separately measured cold-start and total-cost report. If the GPU differs from T4, rebaseline instead of claiming the Kaggle latency.

## 12. Deployment plan

1. Build/test worker image locally without credentials and with a mocked model for unit tests.
2. Build the approved GPU image with pinned source/dependencies, no model weights or secrets; fetch allow-listed weights into an access-controlled persistent cache at deployment/worker initialization.
3. Deploy only to an explicitly approved non-production GPU account/region after privacy and budget approval. Set worker auth, private networking where available, worker limits, logs, persistent cache, health checks, and shutdown behavior.
4. Apply reviewed Supabase migration to a non-production project; deploy Edge Functions and scheduled retention cleanup; configure private bucket/RLS and worker secrets.
5. Verify health/readiness, authenticated create/upload/status/delete, RLS/Storage isolation, worker claim and stale lease recovery, account deletion, and cost alarms.
6. Run approved synthetic end-to-end tests, capture cold/warm metrics and billing, then decide whether a limited academic demo is appropriate.
7. Keep manual Kaggle/import behavior behind its existing UI until the new path passes acceptance; enable new path behind a feature flag or reversible configuration; provide rollback and data deletion steps.
8. Promote only after a project review. No deployment, purchase, provider account, or real user image is authorized by this plan.

## 13. License and attribution

The CatVTON author Space/model documents **CC BY-NC-SA 4.0**. For this academic non-commercial use:

- Attribute Zheng Chong et al., *CatVTON: Concatenation Is All You Need for Virtual Try-On with Diffusion Models* (ICLR 2025); include links to the paper, project/author Space, checkpoint, and CC BY-NC-SA 4.0 license in worker documentation and any redistributed adapted source.
- Identify modifications to CatVTON source and retain license/notice information. If distributing an adaptation, review and comply with ShareAlike; do not add incompatible terms.
- Non-commercial restriction applies. Do not represent the model as approved for commercial use.
- Do not redistribute CatVTON, DensePose/SCHP, or Stable Diffusion checkpoint files in Git, app packages, Docker images, or public storage without checking the license and redistribution terms for each artifact. Fetch pinned files at runtime/build deployment into private cache instead.
- Stable Diffusion Inpainting has separate CreativeML OpenRAIL-M terms and restrictions. The VAE revision's model card declares MIT, but that does not remove other component terms. Verify Detectron2 code, DensePose/SCHP checkpoints, and all transitive package notices before sharing a runnable bundle.

See [`CATVTON_LICENSE_AUDIT.md`](./CATVTON_LICENSE_AUDIT.md), [`CATVTON_LICENSE_AND_USAGE.md`](../../CATVTON_LICENSE_AND_USAGE.md), and [`ml/virtual_try_on/catvton/CATVTON_T4_FEASIBILITY.md`](../../ml/virtual_try_on/catvton/CATVTON_T4_FEASIBILITY.md). This plan is not legal advice.

## 14. Risks and unresolved decisions

| Risk/decision | Plan treatment |
|---|---|
| VAE mismatch and conflicting historical status reports | Worker starts on `c01e...` matching the supplied 10/10 batch. Controlled identical-input comparison precedes any notebook/baseline change. Reconcile dated test evidence without rewriting history. |
| Dependency incompatibility | The app/ML Python environment has a NumPy 2.2.6 pin, but auto-mask requires NumPy <2. Use a dedicated locked image and validate Detectron2/CUDA build. |
| No Python worker or remote queue today | Create the worker and trusted internal job claim/lease path; do not overload the Deno Edge Function with GPU inference. |
| Local integer vs remote UUID garment IDs | Add explicit repository mapping API and server ownership verification. Unsynced garment cannot be submitted. |
| Sensitive person photos and third-party GPU | Explicit bilingual consent, private Storage, scoped short-lived grants, no user images in tests without authorization, limited retention, and provider processing review. |
| Worker crash, duplicate processing, CUDA OOM | Atomic lease, heartbeat, attempt counter, stale recovery, idempotent completion, bounded retries, one concurrent T4 job initially. |
| Model files and license obligations | No weights in repository/mobile/container; runtime pinned cache; attribution and ShareAlike notices for adaptations; academic non-commercial scope only. |
| Account deletion and retention | Current deletion only removes `wardrobe-media`; extend cleanup to try-on bucket and job metadata. |
| Infrastructure price/availability | Cost arithmetic is GPU-only. Verify full bill, storage, egress, startup, GPU availability, terms, region, and privacy before account creation/deployment. |
| Unknown UX choices | Keep existing screen; decide if profile image is an optional initial source or whether a separate per-job picker is default. In either case it must not overwrite the profile image. Agree retention/quota and cancellation semantics before migration. |

## 15. Ordered implementation tasks

Tasks are tracked against the implementation progress above. The task order is dependency-aware; parallel work is marked only when it can be isolated safely. A checkbox is checked only after its acceptance criteria pass.

### Stage 1 - Reproducible worker runtime

- [ ] **T001** Create an isolated `backend/catvton_worker/` scaffold, record the successful `c01e...` runtime configuration and license notices, and lock the environment based on the saved notebook; do not use `ml/requirements.txt` or include model weights. **Files:** new `backend/catvton_worker/README.md`, `requirements.lock`, `.env.example`, `Dockerfile`, `app/settings.py`, `app/inference/artifacts.py`; source evidence: `ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`, `F:\Projects\Dolabi\New folder\catvton-kaggle.ipynb`, `ml/requirements.txt`. **Acceptance:** isolated environment resolves the exact observed versions including CUDA/PyTorch; model/artifact hashes and license notices are recorded; no secret values or weight files are tracked; no application behavior changed.
- [ ] **T002** Implement image decode, signature/format/byte/pixel validation and notebook-equivalent person crop/garment padding in `backend/catvton_worker/app/inference/preprocessing.py`; add `tests/test_image_validation.py` and `tests/test_preprocessing.py`. **Acceptance:** valid test fixtures produce 768 x 1024 inputs; corrupt, mismatched, unsupported, oversized, and excessive-pixel inputs fail closed.
- [ ] **T003** Implement upper-body automatic mask adapter and validation in `backend/catvton_worker/app/inference/preprocessing.py`, with mask-specific tests. **Acceptance:** same pinned Detectron2/DensePose/SCHP path produces a correctly sized non-uniform mask; unavailable GPU or model produces a structured error; mask models are released before loading/inference as in the tested workflow.
- [ ] **T004** Implement one-time CatVTON loader/inference/output validation in `backend/catvton_worker/app/inference/catvton_runtime.py` and `output.py`; add a GPU-gated `tests/test_inference_smoke.py`. **Acceptance:** exact source/checkpoint/base/VAE pins, FP16, 50 steps, guidance 2.5, 768 x 1024, valid PNG; second job reuses loaded pipeline; timing and VRAM are measured, not inferred.
- [ ] **T005** Run the controlled same-input VAE comparison and reconcile dated evidence in `ml/virtual_try_on/catvton/CATVTON_T4_FEASIBILITY.md` or a new worker README only after the run. **Acceptance:** no notebook VAE change unless output comparison, visual review, metrics, and owner approval support it; preserve original supplied 10/10 CSV evidence.

### Stage 2 - Supabase jobs and Storage

- [ ] **T006** Add a reviewed migration for `try_on_jobs`, state constraints, indexes, idempotency, lease fields, owner RLS, and private `try-on-media` policies in `supabase/migrations/<timestamp>_try_on_jobs.sql`. **Acceptance:** client selects own jobs only and cannot directly create/change job ownership, state, or paths; database ownership ties job to a real remote garment UUID.
- [ ] **T007** Implement authenticated job create/upload-intent/submit/status/list/delete Edge Functions under `supabase/functions/`; retire the current 410 behavior only when the replacement contract and tests are ready. **Acceptance:** JWT-derived owner, verified garment UUID, server-generated paths, idempotency, structured errors, status-only result URL minting; foreign/nonexistent IDs are indistinguishable.
- [ ] **T008** Implement an atomic claim/heartbeat/complete/fail RPC or private Edge operations with worker authentication and lease-token validation. **Acceptance:** concurrent claim tests prove a job is never processed twice simultaneously; stale lease recovery and replay-resistant completion pass.
- [ ] **T009** Extend `supabase/functions/delete-account/index.ts` and retention cleanup to delete input/output objects and job metadata from `try-on-media`. **Acceptance:** injected Storage failure prevents false successful account deletion; successful deletion leaves no user job or try-on objects.
- [ ] **T010** Add focused Supabase/Edge/RLS/storage tests for ownership, limits, retries, expiry, delete, and signed URL expiration. **Acceptance:** user A cannot access or mutate user B's job/garment/image/result with either a guessed ID or supplied path.

### Stage 3 - Worker service and reliability

- [ ] **T011** Implement health/readiness, polling loop, atomic claim, lease heartbeat, bounded retries, stale-job recovery, duplicate prevention, cancellation handling, and graceful shutdown in `backend/catvton_worker/app/main.py` and `worker.py`. **Acceptance:** health never reports ready before model initialization; restart/replay tests preserve at-most-one active claim and never expose stack traces.
- [ ] **T012** Implement least-privilege Storage and internal Supabase clients in `backend/catvton_worker/app/services/`; receive only short-lived per-job URLs/grants, upload PNG, and complete using current lease. **Acceptance:** no service-role key in the worker, image bytes or signed URLs in logs, or arbitrary path accepted.
- [ ] **T013** Add structured public-safe error mapping and operational metrics for mask, inference, VRAM, upload, total time, attempts, and queue delay. **Acceptance:** all specified fault cases return safe error codes and retain enough redacted diagnostics for an operator.
- [ ] **T014** Build and run the worker locally with mocked Storage/model tests, then run one approved GPU test and a repeated warm job. **Acceptance:** cold and warm timings are separate; result PNG validates; no repeated model download; current test sample remains public/synthetic or explicitly authorized.

### Stage 4 - Flutter integration

- [ ] **T015** Expose account-checked local-to-remote garment UUID resolution in `lib/features/closet/data/wardrobe_repository.dart` and `supabase_wardrobe_repository.dart`. **Acceptance:** synced garment resolves to its exact UUID; local-only or wrong-account garment returns a typed unavailable result and makes no job request.
- [ ] **T016** Add `RemoteTryOnJob`, API/repository, idempotency, upload, status/delete, and Riverpod providers in `lib/features/try_on/data/`, `domain/`, and `lib/providers/app_providers.dart`. **Acceptance:** serialization, account isolation, idempotent retry, status URL refresh, and typed errors are unit tested; existing local job/result behavior remains.
- [ ] **T017** Extend `TryOnScreen` to use temporary per-job person selection, consent-before-upload, remote garment UUID, progress and terminal states, job resume, and existing preview/save/delete; keep manual import/local history available. **Acceptance:** selecting a temporary person image never writes/deletes `UserProfile.personPhotoPath`; a job can be left/reopened and duplicate taps do not create duplicate jobs.
- [ ] **T018** Add/translate Arabic and English strings through existing localization workflow. **Acceptance:** all added states/errors/consent are localized and verified RTL/LTR in widget tests.
- [ ] **T019** Add widget/provider tests for consent, upload, queue/process/result/error, account switch, expired URL, save/delete, profile preservation, and legacy local result preservation. **Acceptance:** old `manual_try_on_workflow_test.dart` and `web_try_on_image_store_test.dart` continue passing alongside the new cases.

### Stage 5 - End-to-end and deployment gate

- [ ] **T020** Add deployment configuration and documented secret provisioning for approved GPU host; persist model cache and apply resource/concurrency caps. **Acceptance:** no provider secret or model checkpoint is committed; configuration has readiness, logging, cost alert, health check, and rollback steps.
- [ ] **T021** Run the full synthetic/approved-image end-to-end flow and security matrix; capture upload, queue, load, mask, inference, upload, total latency, VRAM, success rate, and actual billed cost. **Acceptance:** all owner-isolation and deletion checks pass; performance results are labeled measured; any target miss is resolved or documented before rollout.
- [ ] **T022** Enable a reversible limited academic pilot only after explicit approval; keep manual Kaggle workflow as fallback until acceptance. **Acceptance:** tested rollback, account deletion, retention cleanup, monitoring, and user consent are demonstrated; no commercial-use claim is made.

## Requirement traceability

The IDs below group the user's stated requirements; implementation tasks above provide the evidence expected for each group.

| Requirement ID | Requirement | Tasks |
|---|---|---|
| REQ-01 | Inspect and reuse the actual Flutter/Supabase application; preserve existing local workflow. | T015-T019 |
| REQ-02 | Preserve CatVTON source/checkpoint/inference and establish a reproducible Python runtime. | T001-T005, T011, T014 |
| REQ-03 | Build a reliable asynchronous GPU worker with safe errors, leases, bounded retries, and metrics. | T004, T008, T011-T014 |
| REQ-04 | Add persistent job metadata, idempotency, ownership, secure Edge operations, and remote garment validation. | T006-T010, T015-T016 |
| REQ-05 | Keep person/job images and results private; implement retention and account-deletion cleanup. | T006-T010, T012, T017, T021 |
| REQ-06 | Preserve Arabic/English, RTL, consent, image validation, job states, result save/reopen/delete, and profile photo. | T002, T015-T019 |
| REQ-07 | Compare GPU hosting without deploying or spending; verify real cold/warm performance and costs before a choice. | T014, T020-T022 |
| REQ-08 | Follow academic CC BY-NC-SA use, attribution, ShareAlike and separate component licenses without claiming commercial rights. | T001, T005, T020-T022 |
| REQ-09 | Verify the complete Flutter-to-CatVTON-to-private-Storage workflow and security boundaries. | T010, T014, T019, T021-T022 |

## Current implementation gate

Continue the outstanding tasks in order. The next local gates are to rerun `flutter analyze`, rerun the Python preprocessing suite after the exact-algorithm regression case, add focused lease/worker/storage tests, and validate the SQL/Edge implementation with supported tools when available. Do not enable the remote feature in production or report a completed GPU integration until a real approved T4 and test Supabase deployment demonstrate the full flow.

