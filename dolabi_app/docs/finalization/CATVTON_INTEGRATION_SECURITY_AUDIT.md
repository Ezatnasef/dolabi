# Dolabi CatVTON Integration Verification & Security Audit

**Audit date:** 2026-11-15  
**Scope:** Current source in `dolabi_app/`; no live Supabase project, GPU,
Docker, Deno, or PostgreSQL service was available.  
**Decision:** **NOT READY — SECURITY OR INTEGRATION GAPS**  
**Feature flag:** Remote try-on remains off by default. No deployment, paid
infrastructure, or real user photos were used.

This report distinguishes source-level behavior from executed tests. A function
or policy in source is not evidence that it is deployed or operational.
Every check below uses one of the requested status labels: PASS, FAIL,
BLOCKED, or NOT TESTED. Source-only passes are explicitly identified as such
and do not imply live integration.

## 1. Executive Summary

| Area | Status | Summary |
|---|---|---|
| Flutter local validation | PASS | Localization generation, scoped analysis, full tests, and debug APK build completed. |
| Python worker tests | PASS | 22 tests passed under both pytest and unittest; this does not verify GPU inference or Supabase integration. |
| User JWT and worker action separation | PASS | User requests call Supabase Auth `getUser`; worker actions require the separate worker secret. Live Edge verification is blocked. |
| Upload grant handling | FAIL | The upload grant is scoped to the job result path and created with upsert disabled, but remains a two-hour bearer grant that is not revoked by cancellation or account deletion. |
| Account deletion | FAIL | A worker holding a grant can upload after deletion has purged storage and deleted the Auth user; cascading job deletion removes the cleanup record. |
| Consent and deletion promise | FAIL | Consent text promises input deletion after processing, but deletion can be pending and no independently configured cleanup scheduler was found in the repository. |
| Database/RLS, Edge, Storage, Docker, GPU | BLOCKED | Required tools, credentials, or hardware are unavailable. |

The remote implementation is a source-level scaffold, not a verified service.
The manual Kaggle workflow and local result store remain available. No CatVTON
revision, model weights, VAE setting, or inference parameter was changed.

## 2. Verified Architecture

| Component | Status | Evidence |
|---|---|---|
| Flutter try-on screen | PASS | [TryOnScreen](../../lib/features/try_on/presentation/try_on_screen.dart) retains the manual flow, obtains consent before the remote upload path, bounds polling, lists/resumes jobs, and retries a result download after refreshing its signed URL. |
| Temporary/profile photo separation | PASS | The screen displays `_temporaryPersonPath ?? user.personPhotoPath`; remote upload uses temporary image bytes. No profile update is made by the remote job flow. |
| Feature flag | PASS | [app_providers.dart](../../lib/providers/app_providers.dart) uses `bool.fromEnvironment('DOLABI_REMOTE_TRY_ON_ENABLED')`; its default is `false`. |
| Clothing ID resolution | PASS | [supabase_wardrobe_repository.dart](../../lib/features/closet/data/supabase_wardrobe_repository.dart) checks the active account and looks up the mapped remote UUID constrained by `user_id`. |
| Edge Function | PASS | [try-on-jobs](../../supabase/functions/try-on-jobs/index.ts) authenticates user operations through `supabase.auth.getUser(token)`. Worker actions take a separate `X-Try-On-Worker` secret. |
| Database and private bucket | BLOCKED | [try_on_jobs migration](../../supabase/migrations/20261115120000_try_on_jobs.sql) defines owner-scoped records, private media policies, and worker RPC permissions. The migration and RLS have not been executed against PostgreSQL. |
| Python worker | BLOCKED | [Worker](../../backend/catvton_worker/app/worker.py) and [runtime settings](../../backend/catvton_worker/app/settings.py) are present; clean image startup and model initialization were not possible to verify. |
| Account deletion and cleanup | BLOCKED | [delete-account](../../supabase/functions/delete-account/index.ts) includes both buckets and removes objects before deleting Auth. Deployed behavior and scheduler configuration could not be inspected. |

## 3. Security Findings

### F-01 — Upload grant can outlive account deletion

**Status:** FAIL. **Severity:** MEDIUM. **Confidence:** 9/10.

The Edge Function creates a two-hour upload grant for the active job's result
path. Account deletion separately lists/removes existing objects and then
deletes the Auth user. If a worker already has a grant, it can upload after
that listing/removal. Deleting the Auth user cascades the job row, so the
scheduled cleanup no longer has the job record needed to find this late object.
The object remains private, but erasure is not guaranteed.

Evidence: [delete-account](../../supabase/functions/delete-account/index.ts)
removes objects before `deleteUser`; [try-on-jobs](../../supabase/functions/try-on-jobs/index.ts)
issues the grant and later runs job-based cleanup;
[worker.py](../../backend/catvton_worker/app/worker.py) uploads with the
grant after receiving it. The security review found no test covering this race.

**Smallest safe direction:** Persist a service-only deletion tombstone that
survives Auth/job cascade. Block new upload grants for tombstoned users, then
repeat a user-prefix purge after the maximum outstanding grant lifetime before
removing the tombstone. This requires an isolated database/Storage test before
implementation; no fix was applied in this audit.

### F-02 — Consent promises input deletion that is not guaranteed

**Status:** FAIL. **Severity:** MEDIUM privacy/integration issue.
**Confidence:** 9/10.

English consent text says the temporary person photo “is deleted after
processing.” Completion attempts immediate deletion, but reports
`input_cleanup_pending` if Storage deletion fails. Retry is performed by the
`cleanup` action; no Supabase Cron/scheduler configuration was found in the
repository, and the worker's own hourly cleanup stops when the worker is down.
Consequently, a failed input deletion may not be retried promptly or at all.

Evidence: [completeJob](../../supabase/functions/try-on-jobs/index.ts) allows
completion despite input deletion failure and reports a pending cleanup; the
consent string is in [app_en.arb](../../lib/l10n/app_en.arb). The scheduler
must be configured separately per [worker README](../../backend/catvton_worker/README.md).

**Smallest safe direction:** Either make cleanup independently scheduled and
alerted before promising deletion after processing, or revise the consent
wording to state that deletion is attempted and may be delayed. No copy change
was made in this audit.

## 4. Signed Grant Assessment

| Check | Status | Result |
|---|---|---|
| Exact job path | PASS | The Edge Function selects `result_image_path` from the job record; it does not accept a path from the worker request. The worker checks that the returned path equals the claimed job path. |
| No overwrite | PASS | Grant creation uses `upsert: false`; worker upload also sends `x-upsert: false`. |
| Grant duration | PASS | The official [Supabase `createSignedUploadUrl` documentation](https://supabase.com/docs/reference/javascript/storage-from-createsigneduploadurl) states that upload URLs work without further authentication and are valid for two hours. The grant is created immediately before output upload, not before inference. |
| Cross-user/arbitrary path | PASS | (Source-level) The grant path is server-selected from the lease-checked job row; the worker validates origin, bucket, and exact object path before use. |
| Job/operation scope | BLOCKED | Result grants are path-scoped, but worker authentication itself is a shared worker secret. Claim and cleanup are worker-wide operations; lease-token checks scope job mutations. No deployed credential test was run. |
| Reuse semantics | BLOCKED | No live Storage test was available, and the cited API documentation does not establish one-time-use or revocation behavior. Do not assume a grant is single-use. |
| Cancellation/lease invalidation | FAIL | Cancellation and lease expiry cannot revoke an already-issued Storage bearer grant. The prepare step checks the lease before issuing it, but a cancellation can race after issuance. |
| Exposure in logs/client | PASS | (Source-level) The upload URL is returned only on the worker-authenticated action; inspected worker logs emit job IDs, timing, and error codes, not URLs or tokens. Deployed logs were not available for inspection. |

The grant is not a five-minute URL. Its two-hour lifetime remains a material
limitation even though it is issued just before use and scoped to one object.

## 5. Queue and Lease Race Analysis

| Scenario | Status | Evidence / limitation |
|---|---|---|
| Two workers claim one queued job | BLOCKED | SQL uses `FOR UPDATE SKIP LOCKED` and updates the row in the same RPC, but no concurrent PostgreSQL test was run. |
| Lease expires during inference | BLOCKED | Worker heartbeats on a separate thread and verifies the lease after inference. Inference itself is not interruptible; no real inference race test was run. |
| Stale worker completes after reclaim | BLOCKED | Completion checks status, lease token, and expiry; each claim assigns a new result path. No database concurrency test was run. |
| Cancellation immediately before output upload | FAIL | A fresh heartbeat and `prepare_upload` check precede grant creation, but cancellation after grant issuance cannot invalidate that grant. |
| Cancellation during inference | BLOCKED | The heartbeat can detect cancellation; a post-inference lease check prevents requesting a grant/upload. CatVTON inference is not interrupted. Synthetic worker tests cover cancellation checkpoints, not a real inference. |
| Cancellation after upload, before completion | BLOCKED | Completion rejects a cancelled/lost lease, but the already uploaded object remains until cleanup. No integration test covers the interval. |
| Duplicate completion | BLOCKED | SQL treats completion by the same completed lease token as idempotent; database execution was unavailable. |
| Worker crash after claim | BLOCKED | The SQL claim path can recover expired leases and caps attempts; no database failure-injection test was run. |
| Crash after upload, before completion | BLOCKED | Reclaim changes to a lease-unique result path; old objects rely on prefix cleanup. No runtime test was run. |
| Transient storage retry | BLOCKED | SQL failure handling requeues retryable errors up to configured attempts; no Supabase Storage fault-injection test was run. |

## 6. Supabase RLS and Storage Results

- **PASS:** (source-level) Job reads require `user_id = auth.uid()`; authenticated
  users receive SELECT-only columns. Direct client writes are revoked.
- **PASS:** (source-level) Worker claim/heartbeat/complete/fail RPC execution is
  revoked from public, anon, and authenticated roles and granted to
  `service_role`.
- **PASS:** (source-level) Storage buckets are private. Input upload, result
  read, and deletion policies delegate to owner/job-path helper functions.
- **BLOCKED:** A two-user pgTAP suite exists at
  [try_on_jobs_rls.test.sql](../../supabase/tests/try_on_jobs_rls.test.sql).
  It exercises job visibility, garment ownership, grants, direct status update,
  and storage-policy helper decisions, but does not execute actual
  `storage.objects` operations. It was not run.
- **BLOCKED:** No live tests were run for unauthenticated Storage reads,
  cross-user input/result object access, or invalid/expired worker grants.
  PostgreSQL, Supabase CLI, and Deno are unavailable.

Source inspection is not proof that RLS is correct in a deployed database.

## 7. Account Deletion and Retention Results

| Check | Status | Result |
|---|---|---|
| Delete both media buckets before reporting success | PASS | (Source-level) `delete-account` processes `wardrobe-media` and `try-on-media`; it returns success only after object removal and Auth deletion. |
| Partial storage failure | PASS | (Source-level) A storage listing/removal error prevents Auth deletion and returns a safe retry message. |
| Retry after partial deletion | BLOCKED | Re-invocation can retry remaining files, but no deployed Storage failure test was run. |
| Late upload after account deletion | FAIL | See F-01; no tombstone survives the Auth cascade to discover the late object. |
| Expired inputs / unsaved results | BLOCKED | Cleanup removes expired records/media and retries failed person-input cleanup. No database or Storage execution test was run. |
| Cleanup scheduler | BLOCKED | No Cron/`pg_cron` schedule declaration was found in the repository. A deployed schedule cannot be inspected from this workspace; hourly scheduling is a deployment prerequisite, not a verified active job. |

## 8. Worker Runtime and Docker Results

- **PASS:** (Source-level) The worker configuration does not request or contain
  a service-role key. It uses the project anon/publishable key and a dedicated
  worker secret. Settings enforce HTTPS except exact localhost development,
  and cap image size/pixels, lease duration, and retries.
- **PASS:** (Source-level) Input downloads stream under a 20 MiB cap; signed
  URLs are checked for configured origin, expected bucket/path, and token;
  redirects are disabled.
- **PASS:** (Source-level) `/health/live` remains live independently from
  model readiness; `/health/ready` is not ready until model initialization
  succeeds. The Docker healthcheck probes liveness only, so deployment must
  configure a separate readiness probe.
- **PASS:** (Source-level) Worker heartbeats during inference and processes one
  job at a time. Shutdown stops new queue claims but does not interrupt an
  active CatVTON inference. Polling is a fixed configured interval; retries
  are bounded by the job attempt limit. Runtime shutdown behavior was not
  tested.
- **BLOCKED:** `requirements.lock` pins direct packages, including NumPy 1.26.4
  (below 2), and pinned Detectron2 source. It is not a complete transitive
  lock. The shared `ml/requirements.txt` uses NumPy 2.2.6 and remains separate.
- **BLOCKED:** Docker image build/startup, package compatibility, health
  probes, artifact downloads, hash verification, and GPU readiness. Docker is
  unavailable. Existing model hashes are trust-on-first-use, not independently
  verified publisher checksums.
- **BLOCKED:** Real CatVTON/T4 inference and controlled VAE comparison. The
  checked-in notebook uses VAE
  `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44`; the successful historical
  experiment and worker baseline use
  `c01e0282cf0708e7fdecf07fb5f9089f5bc61c79`. Neither was changed.

## 9. Flutter Integration Results

| Check | Status | Result |
|---|---|---|
| Consent before remote upload | PASS | (Source-level) Dialog is shown before resolving/submitting the job and uploading the temporary person image. Consent names the person photo and selected garment. |
| Temporary photo / profile preservation | PASS | (Source-level) Remote flow uses the temporary path and does not write `personPhotoPath`; existing profile-photo management remains separate. |
| Local integer to remote UUID | PASS | (Source-level) Resolver requires the active account and verifies the mapped row's `user_id`; a missing mapping returns an explicit sync-required message. |
| Polling | PASS | (Source-level) Polling is bounded to 60 attempts with delay capped at 15 seconds. |
| Resume and account switching | PASS | (Source-level) Job list/resume is present; repository checks current account and screen clears remote state on account changes. |
| Result refresh and local save | PASS | (Source-level) A failed signed-result download refreshes the job/result URL once; accepted output is saved through the local result store. |
| Manual fallback / Replicate | PASS | (Source-level) Manual Kaggle/import flow remains. The legacy Replicate service is an inactive stub; no active paid inference path was found. |
| Arabic/English resources | PASS | `flutter gen-l10n` succeeded. Both ARB files have 342 content keys with matching placeholder metadata. |
| RTL/LTR, dark mode, small-screen visual behavior | BLOCKED | Widget tests exist, but no full visual/device matrix was run in this audit. No connected Android device was available. |
| Live upload/job/result flow | BLOCKED | Supabase and worker services were not deployed or exercised. |

## 10. Offline Behavior

**FAIL — known limitation remains.** For an authenticated account,
`SupabaseWardrobeRepository.getItems()` fetches Supabase rows before returning
the local repository. A network failure therefore prevents that call from
returning cached wardrobe data. No durable outbox/retry mechanism was found;
local-first writes can persist locally and still surface a remote error. Guest
local storage remains available, but this does not provide authenticated
offline synchronization.

Evidence: [supabase_wardrobe_repository.dart](../../lib/features/closet/data/supabase_wardrobe_repository.dart).
No network-disconnect journey was executed during this audit.

## 11. Automated Test Results

### Existing application tests

| Command | Status | Result |
|---|---|---|
| `flutter gen-l10n` | PASS | Completed using the checked-in `l10n.yaml`. |
| `dart format` on the four recovery-candidate Dart files | PASS | Four files checked; no formatting changes. |
| `flutter analyze --no-pub lib test` | PASS | No issues found. |
| `flutter test --no-pub --concurrency=1` | PASS | 129 passed; one existing test skipped; no failures. |
| `flutter build apk --debug --no-pub` | PASS | Debug APK built; Gradle/AGP/Kotlin and SDK XML compatibility warnings were emitted. Device runtime was not tested. |

### Python worker tests

Before the final grant/error handling cases, the existing worker suite had 19
passing tests. Three focused cases cover mismatched upload-grant paths and
preserving safe API error codes. Current total:

| Command | Status | Result |
|---|---|---|
| `python -m compileall -q backend\catvton_worker\app backend\catvton_worker\tests` | PASS | No syntax errors. |
| `python -m pytest -q backend\catvton_worker\tests` with worker package on `PYTHONPATH` | PASS | 22 passed. |
| `python -m unittest discover -s backend\catvton_worker\tests -v` with worker package on `PYTHONPATH` | PASS | 22 passed. |

### Prepared but unexecuted tests

- **BLOCKED:** [try_on_jobs_rls.test.sql](../../supabase/tests/try_on_jobs_rls.test.sql)
  — requires local PostgreSQL/Supabase CLI.
- **BLOCKED:** delete-account auth freshness Deno tests — Deno is unavailable;
  these test freshness-claim validation, not Supabase's cryptographic token
  verification end-to-end.
- **NOT TESTED:** concurrent claim, stale lease, cleanup scheduler, and live
  Storage grant behavior.

## 12. Failed Checks

| Check | Status | Result |
|---|---|---|
| Python test invocation from repository root without setting worker `PYTHONPATH` | FAIL | Invocation failed with `ModuleNotFoundError: app`; rerunning with `backend\catvton_worker` on `PYTHONPATH` passed all 22 tests. |
| Authenticated offline wardrobe read | FAIL | Source calls the remote query before returning local items; network-failure behavior was not separately reproduced. |
| Account deletion with an already-issued output grant | FAIL | Source-level late-upload path described in F-01; not reproduced against Storage. |
| Guaranteed input-photo erasure after processing | FAIL | Cleanup failure is reported as pending; no independent scheduler was found in source. |

No Flutter analyzer or test failure remained after running the documented
commands.

## 13. Blocked Checks and Exact Reasons

| Check | Status | Exact blocker |
|---|---|---|
| Deno tests/type-check | BLOCKED | `deno` executable unavailable. |
| SQL migration/pgTAP | BLOCKED | `psql` and Supabase CLI unavailable. |
| Live Edge/RLS/Storage tests | BLOCKED | No authorized local or staging Supabase project/credentials. |
| Docker clean build | BLOCKED | `docker` executable unavailable. |
| GPU/model startup and inference | BLOCKED | No approved T4-class GPU; no model downloads or external image uploads were performed. |
| VAE comparison | BLOCKED | Requires controlled GPU run; no benchmark was fabricated. |
| Android device journeys | BLOCKED | No connected device/emulator in this audit. |
| Retention scheduler deployment state | BLOCKED | No deployed Supabase project access; no schedule declaration found in repository. |

## 14. Changes Made

No application source, schema, model, or configuration was changed during this
audit. This report is the only file created for the audit. The prior
hardening—including worker-side exact grant-path checks, lease checks, and
focused Python tests—was present in the audited workspace.

## 15. Remaining Risks

1. F-01 account-deletion race can leave private output media after Auth deletion.
2. F-02 consent copy overstates input deletion reliability when cleanup fails.
3. Existing signed upload grants remain usable for up to two hours and are not
   revoked by cancellation; reuse semantics were not live-tested.
4. No deployed cleanup scheduler was verified; worker-driven cleanup alone
   stops when the worker is down.
5. Database/RLS, Edge Function authorization, Storage behavior, Docker,
   dependency resolution, and GPU inference remain unverified.
6. Worker dependencies are not fully transitive-locked, and model artifact
   checksums are trust-on-first-use.
7. Authenticated offline reads still require remote access and there is no
   durable outbox.
8. No visual/device accessibility pass has been run for Arabic/English,
   RTL/LTR, dark mode, and small screens.

## 16. Go/No-Go Recommendation

**NOT READY — SECURITY OR INTEGRATION GAPS**

Keep the remote feature flag **OFF**. Before any controlled staging test:

1. Add deletion tombstones and post-expiry orphan cleanup, then test the
   account-deletion/upload race against isolated Supabase Storage.
2. Either guarantee an independently scheduled cleanup or correct the consent
   text so it does not promise immediate deletion.
3. Run the pgTAP suite and add real `storage.objects` RLS checks.
4. Test grant cancellation, expiry, reuse, and stale-worker races against a
   local Supabase instance.
5. Build the worker image from a complete lock, verify readiness on approved
   GPU infrastructure, and run synthetic end-to-end tests without personal
   images.
6. Verify scheduler configuration, Android device behavior, and the offline
   limitation with explicit failure-injection tests.
