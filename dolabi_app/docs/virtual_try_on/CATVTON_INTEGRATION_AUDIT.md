# Dolabi CatVTON Integration Audit

**Audit date:** 2026-11-14  
**Scope:** Read-only architecture audit and implementation planning. This audit creates no application changes, dependencies, migrations, Supabase configuration, or deployments.  
**Decision:** CatVTON inference has a successful saved Kaggle run in a workspace-level notebook export, but Dolabi has no active server-side VTON integration. Keep the current manual workflow until an implementation phase is explicitly approved.

## Executive summary

- **Actual backend:** Supabase is the app's backend-as-a-service: Auth, Postgres/PostgREST, private Storage, and Deno Edge Functions. No separate FastAPI service, Python inference server, or deployed GPU API was found in the application source inspected.
- **Active VTON path:** The Flutter screen prepares a user-approved image/notebook share for manual Kaggle execution. The user manually imports the result; Flutter stores it on the current device. No app call to CatVTON, Replicate, or the VTON Edge Function was found.
- **Existing server-side VTON:** `supabase/functions/virtual-try-on/index.ts` is a stub that returns HTTP 410 for non-`OPTIONS` requests. Its deployed status is unknown.
- **CatVTON inference evidence:** `F:\Projects\Dolabi\catvton-kaggle (1).ipynb` contains saved T4 execution outputs: male and female example PNGs passed notebook validation, and a separate batch cell reports 10 of 10 garment outputs passed PNG/dimension checks. The outputs report about 120-123 seconds per inference. The embedded images were not visually reviewed in this audit.
- **Evidence conflict:** The workspace-level export is newer than the app's canonical notebook by local file timestamp, while `CATVTON_ZERO_COST_TEST_REPORT.md`, `CATVTON_LICENSE_AND_USAGE.md`, and older evidence still say inference was not tested. Reconcile this record before treating the test as a release sign-off. The saved export supports successful inference and output-format validation; it does not prove visual quality, API integration, or reliable hosting.
- **Recommended design:** Keep Supabase as the authenticated control plane and add a separate, private Python GPU worker that loads the pinned CatVTON pipeline once and processes durable jobs. Flutter should upload to private Storage and call an authenticated job API; it should not know which GPU host or model implementation runs the job.
- **Free hosting:** The saved notebook demonstrates free Kaggle T4 experimentation. It does not provide production uptime. The local Quadro M1200 has 4 GiB VRAM, below the notebook's 12 GiB free-VRAM preflight gate. No reliable, always-on, free GPU host was established.

## 1. Existing architecture overview

### Verified application structure

The application is a bilingual Flutter client using Riverpod for dependency injection/state, GoRouter for navigation, and repository abstractions for wardrobe data. `main.dart` initializes Supabase only when the compile-time URL and publishable key are configured. If they are absent or initialization fails, the app continues in its local/guest path.

Native wardrobe data uses account-scoped SQLite repositories. The web account scope wraps an in-memory wardrobe repository; private wardrobe photos still use Supabase Storage for authenticated accounts. Try-On result metadata is account-scoped in SharedPreferences. Native result images are stored locally; web result image bytes use IndexedDB. These saved results are not uploaded to Supabase and are not available on another device.

### Verified backend and data paths

| Area | Verified behavior | Evidence |
|---|---|---|
| Authentication | Supabase Auth is initialized in Flutter; account changes select an account-scoped local repository and authenticated remote repository. Guests remain local-only. | `lib/main.dart`, `lib/supabase_options.dart` |
| Wardrobe metadata | `SupabaseWardrobeRepository` synchronizes profile, clothing, outfit, and planning metadata through Supabase tables. Row Level Security policies scope rows to `auth.uid()`. | `lib/features/closet/data/supabase_wardrobe_repository.dart`, `supabase/migrations/20261105173000_wardrobe_sync.sql` |
| Wardrobe images | Native and web upload helpers use the private `wardrobe-media` bucket and paths beginning with the authenticated user's ID. | `lib/features/closet/data/supabase_storage_uploader_io.dart`, `lib/features/closet/data/supabase_storage_uploader_web.dart`, `supabase/migrations/20261105173000_wardrobe_sync.sql` |
| Private image reads | The repository requests a signed Storage URL with a 3600-second expiry. The actual live bucket settings and deployed policies were not queried. | `lib/features/closet/data/supabase_wardrobe_repository.dart` |
| Edge Functions | Two Deno functions are present: account deletion and the VTON 410 stub. Source presence does not establish that either is deployed. | `supabase/functions/delete-account/index.ts`, `supabase/functions/virtual-try-on/index.ts` |
| Python backend | No app-level Python API service or FastAPI deployment manifest was found in the relevant source directories. The `ml/virtual_try_on` assets are notebooks and documentation, not a running API. | `ml/virtual_try_on/`, `ml/source/`, `ml/requirements.txt` |
| Image metadata | Wardrobe image paths are stored in profile/clothing records. There is no `try_on_jobs` or remote result record in the inspected migrations. | `lib/shared/models/models.dart`, the inspected migrations |

### Current architecture

<!-- mermaid-checked: no \n, no em-dash/en-dash, no {} in labels, subgraphs are id["label"], arrows are -->|"label"|, all subgraphs closed by end, ids unique -->
```mermaid
flowchart TD
    subgraph A_Client["Dolabi client"]
        A_App["Flutter app"]
        A_TryOn["TryOnScreen"]
        A_Local[("SQLite or memory repository")]
        A_Result["Account scoped result store"]
        A_WebImage[("Browser IndexedDB")]
    end
    subgraph A_Supabase["Supabase platform"]
        A_Auth["Supabase Auth"]
        A_Postgres[("Postgres with RLS")]
        A_WardrobeMedia[("Private wardrobe media")]
        A_Delete["Account deletion Edge Function"]
        A_Vton["VTON Edge Function 410 stub"]
    end
    subgraph A_Manual["Manual inference path"]
        A_Share["Explicit share package"]
        A_Kaggle["Kaggle notebook"]
        A_T4["Temporary free T4 session"]
    end

    A_App -->|"routes to"| A_TryOn
    A_App -->|"local cache and guest data"| A_Local
    A_App -->|"sign in and refresh session"| A_Auth
    A_App -->|"authenticated table access"| A_Postgres
    A_App -->|"private image upload"| A_WardrobeMedia
    A_WardrobeMedia -->|"signed image URL"| A_App
    A_App -->|"delete account request"| A_Delete
    A_TryOn -->|"save metadata and image locally"| A_Result
    A_Result -->|"web image bytes"| A_WebImage
    A_TryOn -->|"user controlled share"| A_Share
    A_Share -->|"manual upload by user"| A_Kaggle
    A_Kaggle -->|"runs on"| A_T4
    A_T4 -->|"downloaded PNG imported by user"| A_TryOn
```

`A_Vton` is intentionally shown as an isolated backend component: the function exists in source, but no Flutter call site was found. The actual VTON Edge Function response in source is HTTP 410; it does not run inference.

## 2. Existing Virtual Try-On implementations

| Implementation | Status | Notes |
|---|---|---|
| `TryOnScreen` plus `ManualTryOnWorkflow` | Active, manual | The screen selects a person photo and an upper-body garment, asks for consent, packages PNG copies plus the CatVTON notebook, and opens the share sheet. Kaggle execution and result download/import are user actions. No automatic upload or polling occurs. |
| `TryOnJob` | In-memory UI state | Tracks a local job/session state; it is not persisted to a backend job table and does not represent a remote inference request. |
| `LocalTryOnResultStore` | Active, device-local | Saves account-scoped result metadata and images locally; web image bytes are stored in IndexedDB. It does not sync results through Supabase. |
| `TryOnService` and `ReplicateTryOnService` | Legacy/unavailable | `tryOnServiceProvider` constructs a fail-closed Replicate implementation. The Try-On screen does not use this provider; the implementation throws instead of returning a fake result or calling a paid service. |
| `virtual-try-on` Edge Function | Inactive stub in source | Returns 410 for requests other than `OPTIONS`. No CatVTON call, job queue, image validation, or result storage is implemented there. |
| `catvton_kaggle.ipynb` | Executable manual notebook | Pins CatVTON and related model sources, performs image validation/preprocessing/masking, then runs the pipeline in a Kaggle notebook. It is not an API server or persistent worker. |
| `idm_vton_kaggle.ipynb` | Historical reference | Preserved in the app assets; the Try-On screen and current user guide identify CatVTON as the current manual route. |

### Current Try-On component relationships

<!-- mermaid-checked: no \n, no em-dash/en-dash, no {} in labels, subgraphs are id["label"], arrows are -->|"label"|, all subgraphs closed by end, ids unique -->
```mermaid
flowchart LR
    subgraph R_Presentation["Presentation"]
        R_Screen["TryOnScreen"]
        R_Router["GoRouter"]
    end
    subgraph R_Workflow["Try-On workflow"]
        R_Manual["ManualTryOnWorkflow"]
        R_Validator["TryOnImageValidator"]
        R_Store["LocalTryOnResultStore"]
    end
    subgraph R_Data["Data and external tools"]
        R_Wardrobe["WardrobeRepository"]
        R_SupaRepo["SupabaseWardrobeRepository"]
        R_Storage["Private Storage"]
        R_Share["SharePlus and file picker"]
        R_Kaggle["Kaggle notebook"]
        R_Local["SharedPreferences and local files"]
        R_Indexed[("Browser IndexedDB")]
        R_Provider["tryOnServiceProvider"]
        R_Replicate["Unavailable Replicate service"]
    end

    R_Router -->|"opens route"| R_Screen
    R_Screen -->|"validates images and creates share files"| R_Manual
    R_Manual -->|"uses"| R_Validator
    R_Screen -->|"shares notebook and images"| R_Share
    R_Share -->|"user uploads and runs manually"| R_Kaggle
    R_Screen -->|"imports and saves confirmed result"| R_Store
    R_Store -->|"native metadata and image bytes"| R_Local
    R_Store -->|"web image bytes"| R_Indexed
    R_Screen -->|"reads profile and wardrobe"| R_Wardrobe
    R_Wardrobe -->|"authenticated remote implementation"| R_SupaRepo
    R_SupaRepo -->|"uploads and signs wardrobe images"| R_Storage
    R_Provider -->|"provides legacy unavailable service"| R_Replicate
```

The person photo is selected in the Try-On flow but is saved into the profile's `personPhotoPath`; it is not an isolated per-job input. A later integration should not silently overwrite the profile image when a user selects a one-time Try-On photo. The current garment selection is limited to tops/upper-body garments. The app validator rejects empty files, files over 20 MiB, unsupported PNG/JPEG/WebP signatures, undecodable images, and images over 40 million pixels; the inference server must repeat validation independently.

The share package has a `delete()` method and stale-package cleanup after 24 hours. The screen does not call `delete()` after sharing; therefore, temporary images may remain until later cleanup or OS cleanup. The import flow asks for confirmation, but the client cannot prove that a PNG was generated by CatVTON.

## 3. CatVTON notebook reuse and verified test evidence

### Reusable pipeline details

The canonical app notebook is `ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`. It uses:

- Author Space source revision `24a6952918a8c6168b89ae32ad61e7e447e3987b`.
- CatVTON checkpoint revision `2969fcf85fe62f2036605716f0b56f0b81d01d79`, `mix-48k-1024/attention`.
- Stable Diffusion inpainting revision `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb`, VAE revision `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44`, and Detectron2 revision `247691a1c292654867deb35cabb27f18d75a1363`.
- One Tesla T4, GPU 0 only, FP16, 768 x 1024 images, 50 inference steps, guidance scale 2.5, and an upper-body mask. The notebook requires at least 12 GiB free VRAM and 16 GiB free working storage before setup.
- A pipeline loader, image resize/crop and padding, automatic mask generation, output PNG validation, and model/checkpoint caching. The serving implementation should split these into testable modules and load the pipeline once per worker process; it must not download checkpoints per request.

### Saved T4 run in the workspace export

The separate workspace-level export `F:\Projects\Dolabi\catvton-kaggle (1).ipynb` contains persisted code-cell outputs and image outputs. Its recorded preflight reports PyTorch 2.11.0+cu130, two visible T4 cards with only GPU 0 used, 14.56 GiB total and 14.46 GiB free on GPU 0. The output cells report:

| Run | Saved notebook evidence | What it establishes |
|---|---|---|
| Male demo | `REAL INFERENCE PASS`; 122.38 seconds; peak allocated/reserved 4.16/5.28 GiB; PNG reported at 768 x 1024 | The notebook code returned an image and its output checks passed. |
| Female demo | `REAL FEMALE-CASE INFERENCE PASS`; 121.68 seconds; peak allocated/reserved 6.49/7.63 GiB; PNG reported at 768 x 1024 | The notebook code returned an image and its output checks passed. |
| Ten-garment batch | 10 selected garments, 10 `SUCCESS` outputs, and 10 valid generated outputs; each output is checked as PNG at 768 x 1024. Per-run time is 119.93-123.35 seconds; the batch cell reports peak VRAM of 4.14 GiB. | A saved batch run validated 10 generated files. It does not establish visual quality or service uptime. |

The batch-selection output reports 876 valid images available before selecting 10. The exported notebook's saved output images were not rendered or visually assessed in this audit. Its metrics and success lines are saved execution evidence, not a new inference run performed during the audit. The 10-garment batch code is in the workspace-level export, not in the canonical Flutter asset notebook.

This evidence changes the technical conclusion from “no inference evidence” to “successful notebook inference and PNG-validation evidence exists.” It does **not** make the Flutter feature backend-integrated or production-ready. The prior same-date records `CATVTON_ZERO_COST_TEST_REPORT.md`, `CATVTON_LICENSE_AND_USAGE.md`, `DOLABI_RELEASE_EVIDENCE_2026/20261114_161701_CATVTON_COMPLETION/status.txt`, and `DOLABI_RELEASE_EVIDENCE_2026/20261114_CATVTON_T4_FEASIBILITY/catvton_phase1_and_execution_status.txt` still say no inference ran. These records should be reconciled in a later approved documentation/testing task; this audit does not edit them.

### Model loading and error handling for a service

Implement a Python inference package with separate configuration, image validation, preprocessing, mask generation, pipeline loading, inference, job orchestration, and storage adapter modules. Pin the source/checkpoint revisions and record hashes. Stage or pre-cache model weights outside request handling, verify them before starting the worker, and load model weights once per process. Run one active inference per T4 initially; a single GPU's memory must not be oversubscribed by concurrent jobs.

Use `torch.inference_mode()` around inference unless the pinned pipeline already provides equivalent behavior. Normalize image orientation, enforce file/pixel limits before decode, resize person and garment consistently, check that the mask is nonempty and matches the person image, and verify a non-placeholder PNG before marking a job successful. On CUDA OOM, record a stable error code, clean up request tensors and temporary files, and leave the worker healthy if possible. Do not retry invalid images; retry only explicitly classified transient failures with bounded attempts and idempotency.

## 4. Proposed architecture

### Recommendation

Use Supabase as the **control plane** and a separate, private Python worker as the **inference plane**:

1. Flutter requires a signed-in Supabase user for cloud Try-On, collects explicit per-request consent, uploads the person image to a private, owner-scoped temporary location, and selects a wardrobe item.
2. Flutter calls an authenticated job operation. The Edge Function verifies the JWT, confirms the garment belongs to that user, validates the referenced storage object, applies request limits, and creates a durable job.
3. The worker claims queued jobs through an internal authenticated channel. The control plane provides short-lived input URLs and a short-lived output upload URL; the GPU worker does not need a Supabase key in Flutter and need not receive a Supabase service-role key.
4. The Python worker runs the already-loaded CatVTON pipeline, stores a validated PNG in private Storage, and reports a terminal job status through the internal control plane.
5. Flutter polls job status and gets a short-lived signed result URL only after the owner check. Job history and generated images remain private; the user can reopen or delete results.

Keep the GPU worker behind a private endpoint or a trusted outbound-polling channel. Do not expose a public tunnel or put CatVTON model/provider details into Flutter. If the deployment later moves from self-hosted hardware to another host, replace the worker adapter without changing the Flutter contract.

<!-- mermaid-checked: no \n, no em-dash/en-dash, no {} in labels, subgraphs are id["label"], arrows are -->|"label"|, all subgraphs closed by end, ids unique -->
```mermaid
flowchart TD
    subgraph P_Client["Flutter client"]
        P_App["Dolabi Try-On screen"]
        P_Auth["Supabase user token"]
        P_Upload["Private person image upload"]
    end
    subgraph P_Control["Supabase control plane"]
        P_Edge["Authenticated job Edge Function"]
        P_Jobs[("try_on_jobs with RLS")]
        P_Closet[("Wardrobe rows with RLS")]
        P_Media[("Private try-on media bucket")]
    end
    subgraph P_Inference["Private inference plane"]
        P_Worker["Python job worker"]
        P_CatVton["Loaded CatVTON FP16 pipeline"]
    end

    P_App -->|"uses"| P_Auth
    P_App -->|"uploads with owner scope"| P_Upload
    P_Upload -->|"stores person input"| P_Media
    P_App -->|"creates job with JWT"| P_Edge
    P_Edge -->|"verifies garment ownership"| P_Closet
    P_Edge -->|"creates and reads owner job"| P_Jobs
    P_Worker -->|"claims and completes jobs"| P_Edge
    P_Edge -->|"returns short lived input and output URLs"| P_Worker
    P_Worker -->|"one active job per GPU"| P_CatVton
    P_CatVton -->|"validated 768x1024 PNG"| P_Worker
    P_Worker -->|"signed upload to private bucket"| P_Media
    P_App -->|"polls owner status"| P_Edge
    P_Edge -->|"returns short lived result URL"| P_App
```

The current Supabase SDK convention can implement this as a `try-on-jobs` Edge Function with method/action dispatch. The REST-like paths below are a logical contract, not a decision to add a separate public FastAPI API. The Edge Function must not wait synchronously for the GPU inference.

## 5. Proposed API contract

All public job operations require `Authorization: Bearer <Supabase access token>` over HTTPS. The server derives the user ID from the verified token; it never trusts a caller-supplied `user_id`. The person object is a storage key or upload ID, never a caller-provided arbitrary URL.

### Create job

`POST /try-on/jobs`  
`Idempotency-Key: <client-generated unique request key>`

```json
{
  "garment_item_id": "remote-wardrobe-item-uuid",
  "person_image_upload_id": "owner-scoped-upload-id"
}
```

`202 Accepted`

```json
{
  "job_id": "uuid",
  "status": "queued",
  "created_at": "2026-11-14T20:00:00Z",
  "poll_after_seconds": 3
}
```

The `garment_item_id` is the remote Supabase row ID, not the current device-local integer ID. `SupabaseWardrobeRepository` stores the remote mapping in local preferences and the current `ClothingItem` model does not expose it; the implementation must add a repository-level way to resolve the remote ID without trusting an arbitrary client path. The Edge Function must still query the row under the authenticated owner.

### Read job

`GET /try-on/jobs/{job_id}`

```json
{
  "job_id": "uuid",
  "status": "succeeded",
  "created_at": "2026-11-14T20:00:00Z",
  "updated_at": "2026-11-14T20:02:03Z",
  "result": {
    "url": "short-lived-signed-url",
    "expires_at": "2026-11-14T20:07:03Z",
    "mime_type": "image/png",
    "width": 768,
    "height": 1024
  },
  "error": null
}
```

Do not persist signed URLs in job rows. Return one only after verifying ownership, and provide a refresh path after expiry. For `failed`, return a stable, user-safe error object, for example `{"code":"gpu_oom","message":"Try-on could not be completed on the available GPU.","retryable":true}`. Do not return stack traces, filesystem paths, secrets, or model internals.

### Optional cancellation

`DELETE /try-on/jobs/{job_id}` marks a queued job cancelled or a running job `cancel_requested`. A CUDA inference already in progress may not stop immediately; the worker should check cancellation before preprocessing, before inference, and before output upload. Return `202 Accepted` with the resulting status.

### Error and duplicate behavior

| Status | Meaning |
|---|---|
| 400 / 422 | Malformed request, unsupported garment, invalid or undecodable image |
| 401 | Missing, invalid, or expired Supabase token |
| 403 or owner-safe 404 | Job, item, or image is not owned by the authenticated user |
| 409 | Idempotency conflict or invalid state transition |
| 413 | Upload exceeds configured byte or decoded-pixel limit |
| 429 | Per-user or global GPU request limit reached; include `Retry-After` |
| 503 | Worker unavailable or queue is not accepting jobs |
| 500 | Unexpected internal error with a correlation ID; no success-shaped fallback |

Repeated create requests with the same user and idempotency key return the same job. The same key with a different validated payload returns 409. Begin with one active job per GPU and a bounded per-user queue; set daily quotas only after measuring the real host and product requirements.

## 6. Supabase schema and Storage changes

These are **design proposals only**. No migration or dashboard change was made.

### Job metadata

Add a `try_on_jobs` table with at least:

| Field | Purpose |
|---|---|
| `id` UUID primary key | Unpredictable job identifier |
| `user_id` UUID references `auth.users` | Ownership and RLS |
| `garment_item_id` UUID | Remote wardrobe item selected for the job |
| `person_object_path` text | Owner-scoped temporary input path; never a public URL |
| `result_object_path` text nullable | Private output key; no signed URL persisted |
| `status` constrained text | `queued`, `validating`, `preprocessing`, `running`, `succeeded`, `failed`, `cancel_requested`, `cancelled` |
| `error_code` text nullable | Stable, user-safe failure category |
| `idempotency_key` text | Duplicate request protection, unique per user |
| `attempt_count` integer | Bounded retry tracking |
| `created_at`, `updated_at`, `started_at`, `completed_at` | Queue and latency metrics |
| `expires_at` timestamp | Automated cleanup and retention |

Enable RLS. Users may read only their own rows. Create/update job state through a verified Edge Function or restricted RPC, not unrestricted client writes. The worker must be authenticated separately and must not accept a job ID from an unauthenticated caller.

### Private object storage

Prefer a dedicated private `try-on-media` bucket for temporary inputs and generated outputs. This isolates retention and deletion from permanent wardrobe photos. Store object keys under an authenticated user prefix and validate the job-to-object relationship server-side. Add explicit file-size and allowed-MIME limits at the bucket/API boundary; the current migration creates `wardrobe-media` as private and scopes access by the first path segment, but does not show file-size or MIME restrictions.

The existing `delete-account` Edge Function removes objects from `wardrobe-media` only. If a new bucket/table is introduced, account deletion must also remove the user's jobs and all objects from `try-on-media`; deletion must be idempotent and report partial failures. A scheduled cleanup should remove orphaned uploads and expired raw inputs.

## 7. Security and privacy

### Verified controls

- The inspected migration enables RLS for profile, clothing, outfit, outfit-item, and planned-outfit data and scopes those policies to `auth.uid()`.
- `wardrobe-media` is created with `public = false`; its object policies scope paths to the authenticated user ID.
- Flutter uses the Supabase publishable key through compile-time values. The `SUPABASE_SERVICE_ROLE_KEY` is read by the server-side account-deletion Edge Function; no service-role value was found in Flutter source.
- The screen has an explicit consent prompt before the manual external share. The current app does not automatically upload Try-On photos to Kaggle.
- `supabase.env.json` is ignored by `.gitignore`; its contents were not read. Local `supabase/.temp` link metadata was observed but not read. No secret values are included in this report.

### Required controls for the proposed service

1. Verify every access token with Supabase Auth; derive `user_id` only from the verified session.
2. Confirm garment ownership by querying the remote wardrobe row as the caller, not by accepting a client-supplied storage URL or local integer ID.
3. Use a private, job-specific input/output prefix; enforce Storage ownership policies and short-lived scoped upload/download URLs.
4. Validate magic bytes, decoded format, byte count, width, height, pixel count, and mask dimensions on the server. Never trust Flutter-only validation or MIME headers.
5. Keep worker credentials, internal endpoint tokens, Supabase service keys, and model download credentials out of Flutter, notebook outputs, logs, and API responses. The CatVTON worker should receive only the job and short-lived object URLs it needs.
6. Apply per-user and global queue limits, duplicate-job protection, payload caps, bounded retries, and request timeouts. Record correlation IDs without logging signed URLs or image contents.
7. Keep images and results private by default. Choose and document retention before launch. Suggested starting point: delete raw inputs after completion or a short retry window; retain generated results only under an explicit user-visible policy; delete all job data and objects on user deletion.
8. Use a short result URL lifetime (for example, five minutes) and refresh it through the owner-checked API. The current wardrobe URL lifetime is 3600 seconds and should not be copied automatically.
9. Test cross-user reads/writes for both Postgres rows and Storage objects, including guessed job IDs, stale signed URLs, path traversal, and account deletion.
10. Restrict Edge Function CORS to deployed Dolabi web origins where possible. The existing VTON stub has a wildcard CORS policy; it carries no active image service, but that is not an appropriate default for new job APIs.

### Retention and deletion decision

Current Try-On result images are local-only; Kaggle input/output cleanup is a manual user action. A server-backed implementation changes that privacy boundary. Before launch, choose a user-visible raw-input retention window, result retention policy, and deletion semantics. The implementation checklist below assumes raw inputs are deleted after successful processing (or a bounded retry window) and that explicit result deletion/account deletion immediately removes the private PNG and metadata.

## 8. Free development and deployment feasibility

| Option | $0 development/testing | Reliable production hosting | Assessment |
|---|---:|---:|---|
| Local CPU/GPU | Yes for API, UI, and validation tests | Only if the owner supplies always-on, adequately sized hardware and secures networking/operations | The inspected machine has an NVIDIA Quadro M1200 with 4 GiB VRAM, below the notebook's 12 GiB free-VRAM gate. It is not a validated CatVTON host. |
| Kaggle Notebook | Demonstrated for interactive T4 testing in the saved export | No | The saved notebook records successful T4 inference, but a notebook session is temporary, quota-bound, user-controlled, and has no service uptime guarantee. Do not use it as an app backend. |
| Google Colab free runtime | Potentially useful for experiments when resources are available | No | Google's FAQ says free resources are not guaranteed and sessions are subject to limits/timeouts. It is not a dependable always-on GPU worker. [Official FAQ](https://research.google.com/colaboratory/faq.html) |
| Self-hosted GPU worker on existing hardware | Yes if suitable hardware already exists | Potentially, subject to uptime, network, security, disk, and monitoring | Best zero-inference-fee route only if the owner has a suitable GPU host. No such host was confirmed here. |
| Public free GPU API or notebook tunnel | Not selected | No reliable option established | No service account was created and no third-party GPU provider or public tunnel was added. Do not assume a permanent free GPU endpoint exists. |

**Conclusion:** $0 inference has been demonstrated for notebook experiments, but a reliable, always-on, free production GPU service has not been established. Keep the worker transport and inference provider replaceable. Do not make a temporary Kaggle/Colab URL a Flutter configuration value.

## 9. Testing strategy and measurable metrics

### Focused test plan

| Layer | Tests and acceptance evidence |
|---|---|
| Python validation | Valid PNG/JPEG/WebP; spoofed extension/MIME; empty/truncated/corrupt image; over-byte limit; decompression/pixel limit; EXIF orientation; invalid or uniform mask; wrong dimensions. |
| API/auth | Missing/expired JWT; valid user; forged user ID; non-owned garment; guessed/non-owned job ID; malformed object key; expired signed URL; duplicate idempotency key; queue full; rate limit; cancel in each job state. |
| Supabase integration | RLS isolation for two users; private bucket denies unauthenticated access; job row visibility; object upload/download ownership; signed URL expiry; user deletion removes jobs and objects from every Try-On bucket. |
| Worker/inference | One loaded pipeline reused across sequential jobs; success PNG validation; model/checkpoint missing; worker restart; CUDA OOM; timeout; storage failure; cancellation before/after inference; bounded retry and temp-file cleanup. Use mocked pipeline only in unit tests; never return a mock success in production. |
| Flutter | Sign-in gate; person selection without overwriting profile; consent required; upload/job loading states; polling and retry; queued/running/success/failure/cancel states; expired URL refresh; save/reopen/delete result; account switch isolation; offline and worker-unavailable behavior. |
| Real GPU acceptance | Run male and female baseline plus a reproducible 10-garment set on the pinned model. Confirm model/source revisions, visible quality review, output format/dimensions, no placeholder images, cleanup, and repeatability. Record the exact host/runtime. |

Relevant existing tests are `test/unit/manual_try_on_workflow_test.dart`, `test/unit/ai_service_readiness_test.dart`, `test/web_try_on_image_store_test.dart`, `test/unit/account_local_data_cleaner_test.dart`, and `test/unit/account_deletion_service_test.dart`. These cover manual/local behavior and fail-closed legacy readiness; they do not prove a live backend or real CatVTON service. No files were found in `integration_test/`, and no GitHub Actions workflow was found in the inspected workspace.

### Metrics to record

| Metric | Unit and measurement point | Current evidence |
|---|---|---|
| Cold start | Seconds from worker process start to loaded, ready pipeline; include dependency import and checkpoint availability separately | Not measured from a clean worker. Notebook pipeline-load output of 1.89 seconds used already available local checkpoints and is not a cold-start measurement. |
| Warm inference latency | Seconds from validated input to validated output; report p50/p95 over sequential jobs | Saved T4 notebook runs: male 122.38 s, female 121.68 s; 10-garment cases 119.93-123.35 s each. |
| Peak VRAM | GiB allocated and reserved per stage and total | Saved notebook: male 4.16/5.28 GiB, female 6.49/7.63 GiB; batch reports 4.14 GiB peak. |
| Disk | GiB before model staging, after staging, and peak scratch | Notebook preflight requires 16 GiB free; actual production peak and cold download disk use are not established by this audit. |
| Output | Format, width, height, byte count, and non-placeholder check | Saved outputs report valid 768 x 1024 PNGs. The 10-case saved batch reports 10/10 format/dimension-valid outputs. Visual quality was not assessed here. |
| Inference success rate | Successful validated jobs divided by submitted jobs, with failures grouped by code | Saved notebook cells report 2/2 demo cases and 10/10 batch outputs; this is a notebook test, not an API uptime/SLO measure. |
| API latency | p50/p95 for job creation, status polling, signed URL refresh, excluding GPU time | Not measured; API does not exist. |
| Storage latency | Upload/download seconds and bytes for person, garment, and result | Not measured for Try-On; current signed wardrobe reads use a 3600-second URL. |
| Queue delay | Seconds from accepted job to worker claim and from claim to start | Not measured; no durable job queue exists. |

Do not claim an API SLO until these metrics are captured on the actual self-hosted target and under representative sequential load.

## 10. Required implementation files

No files in this section were created or modified. Exact filenames should follow project conventions during an approved implementation.

| Area | Expected files or changes |
|---|---|
| Flutter UI and state | Extend `lib/features/try_on/presentation/try_on_screen.dart` with authenticated upload, consent, job status/progress, failure, cancellation, and result history states. Keep per-job person selection separate from `UserProfile.personPhotoPath`. |
| Flutter contracts and DI | Add a typed Try-On API/repository interface and job/result models; wire through `lib/providers/app_providers.dart`. Do not reuse the unavailable Replicate provider as a fake success path. |
| Wardrobe identifier seam | Extend the wardrobe repository contract/implementation so the Try-On flow can resolve a remote wardrobe row ID for a device-local `ClothingItem.id`. |
| Supabase control plane | Add a job Edge Function (or evolve the current stub only after explicit review) for create/read/cancel, ownership checks, signed input/output URLs, worker claim/completion, and stable errors. |
| Database and Storage | Add a reviewed migration for `try_on_jobs`, RLS, private `try-on-media` bucket policies, upload limits, indexes, idempotency, and retention metadata. Update account deletion to remove job rows and objects from all relevant buckets. |
| Python inference service | Add a separate service package for pinned configuration, image validation, preprocessing, mask generation, one-time pipeline loading, inference, job worker, storage adapter, structured errors, health/readiness, and metrics. Package/weights must not be downloaded per request. |
| Security configuration | Document server-only worker authentication and secret injection, private network/TLS restrictions, CORS origins, quota/rate limits, and retention policy. No credentials or temporary public URLs in Flutter or committed files. |
| Tests and operations | Add Python unit/integration tests, Supabase ownership/RLS tests, Flutter widget/service tests, a GPU acceptance runner, and a self-host deployment/monitoring runbook after hosting is decided. |

## 11. Risks, limitations, and unresolved decisions

1. **Evidence drift:** The successful T4 export and earlier `NOT TESTED` reports coexist. Confirm the export's provenance, pinned revisions, and whether the output images were manually quality-reviewed; then update the status report in a separately approved documentation change.
2. **No production backend:** There is no durable job table, worker, queue, API status polling, cloud result storage, or automatic retry.
3. **Remote item identifier:** Flutter's public `ClothingItem.id` is a device-local integer; the Supabase row ID mapping is private to the repository/preferences. The API contract must not confuse these IDs.
4. **GPU capacity:** The saved T4 run provides useful baseline timings but does not establish concurrency, cold start, runtime uptime, deployment packaging, or workload behavior beyond the recorded cases. Start with one active job per GPU.
5. **Image quality and coverage:** Saved outputs passed file/dimension checks; this audit did not review visual quality. The existing workflow is upper-body only; lower-body and dress support are not established.
6. **Privacy boundary:** The manual workflow explicitly transfers images to Kaggle. A server integration will retain images in a different trust boundary and needs consent, retention, deletion, and incident handling before release.
7. **Temporary file cleanup:** The current share package is not deleted immediately after sharing; it is eligible for stale cleanup after 24 hours. The user-facing privacy promise should match actual cleanup behavior.
8. **Service-role risk:** Edge Functions already use the service-role key server-side for account deletion. Avoid giving that key to Flutter or a general-purpose public inference endpoint; prefer scoped, short-lived storage URLs and a private worker channel.
9. **Deployment unknowns:** Source migrations and functions do not prove live Supabase policies, Edge Function deployments, or project environment. Local `supabase/.temp` metadata was not read and no live project was queried.
10. **License:** CatVTON code/checkpoints are documented as CC BY-NC-SA 4.0; the inpainting base model has separate OpenRAIL-M terms. Confirm the intended commercial use before any commercial release.
11. **Free hosting:** A free Kaggle experiment is verified, but production uptime is not. A user-owned suitable GPU host or a later explicitly chosen hosting budget is still required for a reliable backend.
12. **No CI gate:** There is no discovered automated pipeline to validate Flutter, Edge Functions, Python service, migrations, and GPU acceptance together.

Open decisions before implementation: hosting machine/network; result retention period; whether the private bucket is new or shared; maximum queue wait and per-user quota; how users download/export generated images; allowed web origins; and whether commercial use is intended.

## 12. Phased implementation checklist

### Phase 0 - Evidence and product decisions

- [ ] Reconcile the saved T4 export with the older `NOT TESTED` reports and record model revisions, environment, timings, output checks, and visual-review status.
- [ ] Decide whether the feature is authenticated-only and define per-job photo consent.
- [ ] Choose the zero-cost host (if suitable owner hardware exists), networking model, result retention, queue limits, and commercial-use policy.

### Phase 1 - Contract and security design

- [ ] Finalize the job API shape and stable status/error enums.
- [ ] Define how the client resolves a remote wardrobe item ID.
- [ ] Review the job table, RLS, private Storage policies, signed URL TTLs, deletion, and idempotency before writing a migration.
- [ ] Freeze upload limits and define audit/metrics fields.

### Phase 2 - Backend control plane and worker

- [ ] Implement authenticated job creation/status/cancellation and owner checks.
- [ ] Implement private worker claim/report operations and signed object access.
- [ ] Split the notebook logic into tested Python modules and load pinned weights once at process startup.
- [ ] Add failure handling, cleanup, queue bounds, structured logs, and metrics.

### Phase 3 - Flutter integration

- [ ] Add per-job image selection that does not overwrite the profile image.
- [ ] Upload person input to private job-scoped storage only after consent.
- [ ] Use the typed job repository, expose loading/success/failure states, and poll with bounded backoff.
- [ ] Display, save, reopen, delete, and refresh access to a signed result URL; preserve account-switch isolation.

### Phase 4 - Verification and release gate

- [ ] Pass validation, RLS, two-user isolation, signed URL expiry, duplicate, cancellation, OOM, deletion, and Flutter UI tests.
- [ ] Run the reproducible 10-garment GPU acceptance set and male/female examples on the chosen host.
- [ ] Record cold/warm startup, p50/p95 inference, peak VRAM/disk, success rate, queue/API/storage times, and a manual image-quality review.
- [ ] Verify raw input/result cleanup and account deletion end to end; release only after operational and license review.

## 13. Exact files inspected

The following application and evidence files were inspected for this audit. Paths are relative to `dolabi_app/` unless marked as workspace-level.

### Application, architecture, and Try-On

- `pubspec.yaml`
- `lib/main.dart`
- `lib/supabase_options.dart`
- `lib/providers/app_providers.dart`
- `lib/core/router/app_router.dart`
- `lib/shared/models/models.dart`
- `lib/features/try_on/presentation/try_on_screen.dart`
- `lib/core/services/manual_try_on_workflow.dart`
- `lib/core/services/try_on_service.dart`
- `lib/core/services/replicate_try_on_service.dart`
- `lib/core/services/local_image_storage.dart`
- `lib/core/services/web_try_on_image_store_web.dart`
- `lib/core/services/account_local_data_cleaner.dart`
- `lib/features/closet/data/supabase_wardrobe_repository.dart`
- `lib/features/closet/data/supabase_storage_uploader_io.dart`
- `lib/features/closet/data/supabase_storage_uploader_web.dart`
- `lib/features/auth/presentation/auth_screen.dart` and the relevant Auth use in `main.dart`

### Supabase schema and functions

- `supabase/migrations/20261105173000_wardrobe_sync.sql`
- `supabase/migrations/20261106210000_recommendation_history.sql`
- `supabase/functions/virtual-try-on/index.ts`
- `supabase/functions/delete-account/index.ts`
- `supabase.env.example.json`
- `.gitignore`

### CatVTON assets, reports, and tests

- `ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`
- `ml/virtual_try_on/kaggle/idm_vton_kaggle.ipynb`
- `ml/requirements.txt`
- `CATVTON_KAGGLE_NOTEBOOK_SETUP.md`
- `CATVTON_LICENSE_AND_USAGE.md`
- `CATVTON_ZERO_COST_TEST_REPORT.md`
- `FREE_VIRTUAL_TRY_ON_GUIDE.md`
- `KAGGLE_NOTEBOOK_SETUP.md`
- `test/unit/manual_try_on_workflow_test.dart`
- `test/unit/ai_service_readiness_test.dart`
- `test/web_try_on_image_store_test.dart`
- `test/unit/account_local_data_cleaner_test.dart`
- `test/unit/account_deletion_service_test.dart`
- `test/widget/auth_screen_test.dart`

### Workspace-level execution evidence

- `F:\Projects\Dolabi\catvton-kaggle (1).ipynb` - inspected cell source, saved execution text, output metadata, and run metrics; embedded images were not visually rendered.
- `DOLABI_RELEASE_EVIDENCE_2026/20261114_CATVTON_T4_FEASIBILITY/catvton_phase1_and_execution_status.txt`
- `DOLABI_RELEASE_EVIDENCE_2026/20261114_161701_CATVTON_COMPLETION/status.txt`
- `DOLABI_RELEASE_EVIDENCE_2026/20261114_162954_KAGGLE_SESSION_DIAGNOSTIC/diagnostic.txt`

`supabase.env.json` and the contents of `supabase/.temp/` were not read. The live Supabase project, live bucket policies, and deployed Edge Function state were not queried. No notebook was executed, no private image was uploaded, and no existing source, configuration, migration, or evidence file was changed.
