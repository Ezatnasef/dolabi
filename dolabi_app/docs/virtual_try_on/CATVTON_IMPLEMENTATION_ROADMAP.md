# CatVTON Production Integration Roadmap

**Execution boundary:** planning only. Do not change application code, apply migrations, create provider accounts, upload private images, or deploy before the reports are reviewed and the gates below are approved.

## Prioritized phases

| Phase | Work | Exit criteria |
|---|---|---|
| **0. Rights and privacy go/no-go** | Obtain written commercial permission for CatVTON code/weights and verify auxiliary checkpoint terms. Decide whether user photos may leave Dolabi-controlled infrastructure; review provider DPA, region, logs, retention, subprocessors, and deletion. | Written license/privacy approval or an explicit stop. No production deployment under the presently documented CC BY-NC-SA license without separate rights. |
| **1. Freeze and reproduce the tested model** | Pin CatVTON Space revision `24a695...`, checkpoint `2969...`, inpainting base `8a428...`, Detectron2 `247691...`, and choose one VAE after investigating the `c01e...` successful-run versus `31f...` embedded-notebook mismatch. Record artifact hashes, Python/CUDA/PyTorch versions, dependency lock, model load, mask, inference, and VRAM metrics. | Reproducible clean-worker smoke test on approved hardware with valid 768 x 1024 PNG and no silent model fallback; licenses for every artifact documented. |
| **2. Design Supabase ownership and lifecycle** | Add reviewed `try_on_jobs` schema, idempotency, RLS, private bucket/policies, scoped upload paths, status constraints, indexes, expiry cleanup, and account deletion for try-on objects. Verify remote garment UUID ownership server-side. | Migration review and tests prove a user cannot read, create, update, upload, download, or delete another user's job/media; deletion removes all try-on data. |
| **3. Build the asynchronous backend and worker** | Implement Edge create/submit/status/delete and internal worker claim/complete contracts; build Python validation, mask/preprocess, one-time pipeline loader, inference, PNG encoder, signed Storage access, lease/heartbeat, retry and sanitized errors. | Worker starts and loads once, processes one authorized job, persists private output, survives worker restart/stale lease, and exposes no secret or internal error. |
| **4. Integrate Flutter** | Add an API/repository/model/provider for jobs; submit the remote garment UUID; upload the temporary person image; show queued/processing/success/failure; refresh expired result URLs; save/delete/reopen results. Reuse the current consent and image picker where possible. | UI remains bilingual/RTL-safe; account switching prevents cross-account reads; temporary try-on input never overwrites `UserProfile.personPhotoPath`; old local workflow remains intact until the new path is accepted. |
| **5. Security, functional, and performance verification** | Run the matrix below on a provider-backed test environment using synthetic/public test images first. Capture cold and warm latency, resource costs, upload/download timing, and failure behavior. | All security and functional tests pass; benchmark report and billable-time check are reviewed; pilot limits and retention are approved. |
| **6. Limited pilot and release gate** | Enable behind a feature flag for a small authorized cohort, monitor queue, failure, cost, deletion, and support metrics; keep provider abstracted behind the worker contract. | Legal/privacy approval remains valid; measured service level and cost fit approved budgets; rollback and data deletion are rehearsed. |

## Focused test strategy

### Model and worker

- Valid person/garment inputs; supported top category; expected mask is non-empty and matches the person dimensions.
- Reject wrong signatures, corrupt images, empty files, oversized files (>20 MiB), excessive pixels (>40 million), unsupported category, missing/expired signed URL, and invalid mask.
- Verify inference uses the pinned model bundle, a single loaded pipeline per process, inference mode, supported FP16, and a PNG at exactly 768 x 1024.
- Inject timeout, worker restart, transient Storage error, CUDA OOM, malformed output, and cancellation. Confirm structured status/error, bounded retries, no duplicate output, and cleanup.
- Verify that a cached pipeline-load measurement is not mislabeled as cold start; separately time empty-worker startup, model download/cache restore, pipeline load, mask, inference, upload, and total job time.

### Supabase and API security

- Missing/expired JWT; valid user; user A attempting to submit user B's remote garment UUID, job ID, or object path.
- Client attempts direct insert/update of jobs; cross-user select; public object read; expired signed URL; output URL refresh through an authorized status request.
- Idempotency replay with the same request returns the same job; same key with changed request returns `409`.
- Two workers racing for one job; stale lease recovery; terminal validation errors are not retried; transient failures stop at the retry limit.
- Per-user/global rate limit, duplicate submission, deletion during processing, object expiration, and complete account deletion across both Storage and Postgres.
- Ensure logs, errors, analytics, and database rows never contain service-role keys, worker credentials, signed URLs, or raw image bytes.

### Flutter behavior

- Upload/loading/queued/processing/success/error/cancelled/expired states; user can navigate away and reopen a job.
- Signed URL expiration refresh; Save/Unsave/Delete; reopening saved results; network retry without duplicate job.
- Consent rejection creates no upload/job; account switch cannot access prior account's job; profile photo remains unchanged after a temporary person-image try-on.
- Arabic/English localization, RTL layout, small-screen state, and accessibility labels.

Existing focused tests are `test/unit/manual_try_on_workflow_test.dart` and `test/web_try_on_image_store_test.dart`; add new coverage beside the appropriate existing tests rather than replacing the manual-flow tests.

## Measurable pilot metrics and proposed gates

The following are proposed acceptance thresholds, not results measured on a production host. Approve or adjust them after selecting hardware and region.

| Metric | Measurement | Evidence/baseline | Proposed pilot gate |
|---|---|---|---|
| Cold start | Empty worker to ready model, with and without cached weights; report p50/p95 and separate download time. | Not measured. The saved notebook's 1.89 seconds is a cached pipeline-load sample only. | Report p50/p95; cold worker ready within 5 minutes with cached weights. |
| Warm inference latency | Mask + inference per job, p50/p95, same pinned model and image shape. | Kaggle T4: 10 jobs average 121.01 seconds, range 119.93-123.35; separate demo max observed 122.38 seconds inference. | p95 <=150 seconds on the chosen T4-equivalent worker; rebaseline if GPU differs. |
| Peak VRAM | Maximum allocated and reserved GiB per job and across at least 100 representative jobs. | Batch rows report 4.14/5.64 GiB; separate demo reports up to 7.63 GiB reserved. | Reserved <=12 GiB on a T4-class GPU and zero OOM in the 100-job run. |
| Output | Decode, format, width, height, and file signature. | Ten saved outputs were valid PNG, 768 x 1024. | 100% valid PNG at 768 x 1024 for successful jobs. |
| Inference success rate | Successful valid outputs / valid submitted jobs, with failures categorized. | 10/10 in a public/test-garment batch; not representative of user images. | >=95% over at least 100 approved representative inputs; report confidence and failure reasons. |
| API response | Create/submit and status endpoint p50/p95, excluding image transfer and inference. | Not measured. | Create/submit p95 <=2 seconds; status p95 <=1 second in the selected region. |
| Storage transfer | Upload and result download p50/p95 for representative 20 MiB maximum inputs and 768 x 1024 outputs. | Not measured. | Measure separately from inference; set region/network-specific SLO after provider test. |
| Cost | Actual billed GPU, CPU, memory, storage, egress, startup, and retries per completed job. | Published GPU-only scenarios are in `CATVTON_DEPLOYMENT_COMPARISON.md`. | Reconcile provider bill against completed-job counts and approved per-job/monthly budget before pilot expansion. |

Do not claim a warm or cold-start SLO, production success percentage, user-image quality, or cost per successful result from the Kaggle notebook alone.

## Required implementation surfaces

The following are proposed areas, not existing files: a Supabase migration for `try_on_jobs`; Edge Functions for create/submit/status/delete and worker claim/complete; a Python worker package for validation, preprocessing/mask, model loader, inference, Storage, and worker authentication; Flutter job DTO/repository/provider and screen state; and focused tests for RLS, ownership, lifecycle, UI, inference, and deletion. Update `supabase/functions/delete-account/index.ts` if a new bucket is introduced.

## Decisions to close before implementation

1. Do we have commercial rights to CatVTON and every required checkpoint?
2. Is external processing of private user images acceptable under consent and vendor terms, or must inference be self-hosted?
3. Which VAE revision is the tested production baseline, and has the exact bundle been reproduced?
4. Which GPU provider/region meets latency, privacy, availability, and budget needs?
5. Should unsaved outputs expire after 30 days, and should saved outputs persist until user deletion? What are the initial per-user/global quotas?
6. Should cancellation only mark the result discardable, or is best-effort GPU interruption required?

