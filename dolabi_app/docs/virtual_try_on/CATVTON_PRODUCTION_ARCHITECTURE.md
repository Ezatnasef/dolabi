# CatVTON Production Architecture Proposal

This design keeps Supabase as Dolabi's authenticated control plane and places CatVTON behind a replaceable Python GPU worker. No worker, endpoint, schema, or migration exists in the audited project today.

## Proposed architecture

<!-- mermaid-checked: no \n, no em-dash/en-dash, no {} in labels, subgraphs are id["label"], arrows are -->|"label"|, all subgraphs closed by end, ids unique -->
~~~mermaid
flowchart TD
    subgraph ClientLayer["Dolabi client"]
        Flutter["Flutter app"]
    end
    subgraph SupabaseLayer["Supabase control plane"]
        Auth["Supabase Auth"]
        Edge["Deno Edge Functions"]
        Jobs[("Postgres jobs and wardrobe")]
        Media[("Private try-on storage")]
    end
    subgraph WorkerLayer["GPU processing"]
        Claim["Private job claim"]
        Worker["Python worker"]
        Pipeline["CatVTON pipeline"]
    end

    Flutter -->|"JWT authenticated job request"| Edge
    Edge -->|"validate user token"| Auth
    Edge -->|"verify garment and create job"| Jobs
    Flutter -->|"scoped temporary upload"| Media
    Edge -->|"mint short lived object grants"| Media
    Claim -->|"claim one queued job"| Edge
    Edge -->|"job data and scoped grants"| Worker
    Worker -->|"load once and infer"| Pipeline
    Worker -->|"read inputs and write PNG"| Media
    Worker -->|"signed completion callback"| Edge
    Edge -->|"update status and result path"| Jobs
    Flutter -->|"poll own job and fetch result"| Edge
    Edge -->|"new short lived result URL"| Flutter
~~~

### Request flow

<!-- mermaid-checked: every participant uses `participant Id as "Label"`, no \n in aliases/messages/notes, every alt/opt/loop closed by end, no `:` inside any alias -->
~~~mermaid
sequenceDiagram
    participant App as "Flutter app"
    participant Auth as "Supabase Auth"
    participant Edge as "Supabase Edge Function"
    participant DB as "Postgres"
    participant Store as "Private Storage"
    participant Worker as "Python GPU worker"
    participant Model as "CatVTON"

    App->>Edge: POST /try-on/jobs with JWT and remote garment id
    Edge->>Auth: Verify JWT
    Auth-->>Edge: Authenticated user id
    Edge->>DB: Verify garment owner and create upload intent
    DB-->>Edge: Job id and server-generated object path
    Edge-->>App: 201 awaiting_upload and scoped upload target
    App->>Store: Upload person image to the scoped target
    Store-->>App: Upload accepted
    App->>Edge: POST /try-on/jobs/:job_id/submit
    Edge->>Store: Check staged object metadata and size
    Store-->>Edge: Valid object
    Edge->>DB: Set queued status
    Edge-->>App: 202 queued
    Worker->>Edge: Claim job using worker credential
    Edge->>DB: Atomically claim and lock one job
    DB-->>Edge: Job and verified garment path
    Edge->>Store: Mint short lived input and output grants
    Store-->>Edge: Scoped grants
    Edge-->>Worker: Job context and grants
    Worker->>Store: Read inputs and upload result PNG
    Worker->>Worker: Decode and validate input image bytes
    Worker->>Model: Generate upper-body try-on
    Model-->>Worker: 768 by 1024 result
    Worker->>Edge: Signed completion callback
    Edge->>Store: Verify output object
    Edge->>DB: Set succeeded and result path
    App->>Edge: GET /try-on/jobs/:job_id
    Edge->>DB: Read job owned by JWT user
    DB-->>Edge: Current status and result path
    Edge->>Store: Mint a fresh result URL
    Store-->>Edge: Expiring URL
    Edge-->>App: Status and optional result URL
~~~

## API contracts

The routes below are a proposal, not existing endpoints. Edge Functions authenticate every client request with the Supabase JWT. Do not expose a worker URL or service-role key to Flutter.

| Operation | Request | Response and behavior |
|---|---|---|
| `POST /try-on/jobs` | `{ "garment_id": "<remote UUID>", "idempotency_key": "<client UUID>" }` | `201` with `{ "id": "<job UUID>", "status": "awaiting_upload", "upload_target": "<short-lived scoped target>" }`. Server verifies the garment belongs to the JWT user and creates the input path. No caller-supplied Storage path is accepted. |
| Storage upload | PNG/JPEG/WebP person image uploaded to the server-authorized per-job target | Private object only. Upload size/content are checked again by the submit function; a successful object upload alone does not queue inference. |
| `POST /try-on/jobs/:job_id/submit` | Empty body or upload receipt; job id is the path parameter | `202` with `{ "id": "...", "status": "queued" }` only after the Edge Function checks job ownership, expected path, object metadata/byte limit, and garment ownership. The worker decodes and validates file signature, format, pixel count, and dimensions before inference. |
| `GET /try-on/jobs/:job_id` | JWT and job id | `200` with `{ "id": "...", "status": "...", "created_at": "...", "result_url": null }`; completed jobs receive a newly minted short-lived URL. A missing or foreign job returns the same non-disclosing `404`. |
| `DELETE /try-on/jobs/:job_id` | JWT and job id | `204` after setting cancellation/deletion intent and removing owned temporary/result objects. A running CUDA call may not be immediately interruptible; the worker must discard its result after cancellation. |
| Private worker claim/complete | Worker-only credential, never an app JWT | Claim is atomic and leases one queued job; completion callback accepts only the job's expected output object and current lease. Protect with a secret/HMAC or provider identity, timestamp/nonce replay checks, rotation, and network restrictions where available. |

Return structured errors (`INVALID_IMAGE`, `FILE_TOO_LARGE`, `GARMENT_NOT_OWNED`, `JOB_NOT_FOUND`, `RATE_LIMITED`, `INFERENCE_TIMEOUT`, `GPU_OUT_OF_MEMORY`, `WORKER_UNAVAILABLE`) without returning stack traces, storage keys, or provider internals.

## Data model and state

Create `public.try_on_jobs` through a reviewed migration. Required columns:

| Column | Purpose |
|---|---|
| `id` | Server-generated UUID primary key. |
| `user_id` | Authenticated owner; references `auth.users(id)` with account-deletion cascade. |
| `garment_id` | Remote `clothing_items.id` UUID, not Flutter's local integer. |
| `person_image_path` | Server-generated private per-job input object path. |
| `result_image_path` | Nullable private output object path; store a path, never a signed URL. |
| `status` | Constrained state: `awaiting_upload`, `queued`, `processing`, `succeeded`, `failed`, `cancelled`, `expired`. |
| `error_message` | Sanitized user-safe error code/message; no secret or traceback. |
| `attempts` | Claim/inference attempt counter. |
| `created_at`, `started_at`, `completed_at`, `expires_at` | Queue, processing, completion, and cleanup timestamps. |

Add `idempotency_key` and a unique `(user_id, idempotency_key)` constraint; store a request fingerprint so reusing a key with different inputs returns `409`. Index `(user_id, created_at desc)` and the worker's queued/lease fields. Consider a `saved_at` marker if saved results have longer retention than unsaved jobs.

## Authentication, ownership, and Storage controls

- Verify Supabase JWTs at the Edge boundary; derive `user_id` only from the verified claim. RLS on `try_on_jobs` allows a user to select only their rows. Direct client inserts/updates are denied; server writes are performed through trusted Edge code.
- The Edge Function resolves `garment_id` against `clothing_items` with `id = garment_id AND user_id = auth.uid()`. Never trust a client local SQLite ID, a path, or a signed URL as proof of ownership.
- Prefer a new `try-on-media` bucket with `public=false`, user-first folder paths, and RLS that limits client access to the caller's own scope. Issue a short-lived, per-object upload grant only after creating the job. The worker receives short-lived grants for exactly that job's input/output; it does not receive a general-purpose service-role key.
- If reusing `wardrobe-media` instead, explicitly extend its policies and account-deletion cleanup. The present deletion function traverses only `wardrobe-media`; a separate bucket requires an explicit deletion update.
- Keep service-role credentials only in Edge Function secrets. Keep the worker credential separate, least-privileged, private, and rotatable. Do not persist signed URLs in Postgres or logs. Mint result URLs on each authorized read; an expired URL is refreshed through the status endpoint.
- TLS in transit, private buckets, request/body limits, per-user rate limits, output PNG signature checks, and redacted logs are required. Provider processing terms, region, retention, support access, and subcontractors must be approved before images are sent.

## Worker and inference behavior

Separate the worker into testable modules: request/image validation; orientation, crop/resize, and mask generation; pinned artifact loader; inference; PNG encoding; private Storage client; queue lease/heartbeat and completion callback. Load the frozen model bundle once per worker process; use FP16 when supported, `torch.inference_mode()`, one job at a time per T4 until concurrency is measured, and release temporary tensors/caches after each job. Keep GPU OOM and timeout errors structured; do not silently fall back to another model.

Validate actual file signatures, decoded format, byte size (initial maximum 20 MiB), pixel count (initial maximum 40 million), image dimensions, orientation, and upper-body garment support. The server repeats all checks independently of Flutter. Normalize the person/garment/mask to the tested 768 x 1024 pipeline input and save/verify a PNG result. Reject invalid masks and avoid using arbitrary user-provided masks unless explicitly supported.

## Queue, retries, rate limits, retention

- State transitions are one-way and server-enforced. Claim with a lease/heartbeat or atomic database lock so two workers cannot process the same job. `attempts` increments on a claim; stale leases are recoverable.
- Retry transient network/provider failures with exponential backoff, at most three total attempts. Do not retry invalid images, ownership failures, or user cancellation. Treat GPU OOM as terminal unless an explicitly approved alternate-capacity retry is available; never loop on the same undersized GPU.
- Pilot rate-limit proposal: one active job per user and ten submissions per user per rolling 24 hours, plus a global queue cap. These are starting guardrails, not observed product requirements; tune after cost and abuse testing.
- Suggested privacy default: delete person input immediately after successful inference (or within 24 hours after terminal failure); delete unsaved results after 30 days; a user-saved result remains until explicit deletion or account deletion. Confirm these periods with product/privacy owners before implementation.
- `expires_at` drives a scheduled cleanup job that removes storage objects and marks jobs expired. Account deletion must remove all try-on input/output objects and job metadata. No user image is made public.

## Required implementation surfaces (not present today)

- Supabase migration for `try_on_jobs`, state constraints, indexes, RLS, and private storage policy.
- Edge Functions for create/upload-intent, submit, get-status, delete/cancel, worker claim, and worker completion, plus an update to `delete-account`.
- Python worker package/container with frozen CatVTON artifacts, loader, preprocessing/mask, inference, output, storage, and internal authentication.
- Flutter API/repository/provider and UI state for upload, queued/processing, success/error, result refresh, save/delete, and account changes. Reuse existing consent and image validation but keep temporary inputs separate from `UserProfile.personPhotoPath`.
- Focused Edge/RLS, Storage, worker, and Flutter tests listed in `CATVTON_IMPLEMENTATION_ROADMAP.md`.

## Unresolved design gates

1. Commercial CatVTON rights and auxiliary checkpoint terms.
2. Resolve and freeze the VAE revision discrepancy without changing the model silently.
3. Decide whether user images may be processed by a third-party GPU provider; if not, select owned/self-hosted hardware.
4. Approve retention, save semantics, worker authentication, request quotas, and chosen provider/region.

