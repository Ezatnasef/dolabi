# CatVTON Current-State Audit

**Audit date:** 2026-11-15  
**Scope:** Read-only inspection of the Dolabi Flutter/Supabase project and the supplied Kaggle evidence. No application code, database configuration, migration, or deployment was changed.

## Executive summary

The deployed application architecture found in the repository is Flutter plus Supabase. Supabase provides authentication, Postgres/PostgREST, private Storage, and two Edge Functions; there is no Python/FastAPI inference service or CatVTON job backend in the application. The active Virtual Try-On experience is a user-operated Kaggle workflow with local result storage. CatVTON inference was separately demonstrated in Kaggle, but it is not integrated into Dolabi.

| Status | Finding |
|---|---|
| Already implemented | Supabase Auth; local SQLite/repository abstractions; Supabase wardrobe synchronization; user-scoped RLS; private `wardrobe-media`; consent, image selection/validation, manual Kaggle handoff, result import/save/delete on the device. |
| Tested and verified | The supplied 10-garment Kaggle run records 10/10 successful PNG outputs at 768 x 1024. The saved CSV records 119.93-123.35 seconds per inference (121.01-second mean). This is a model experiment, not an end-to-end app test. |
| Partially implemented | A local `TryOnJob` state machine and a registered but disabled Replicate service exist. The Edge Function with the try-on name is only a 410 stub. |
| Not implemented | Persistent try-on jobs, a Python worker/API, queue/retry handling, job status polling, private cloud result storage, server-side ownership validation for VTON, and cloud result retention/deletion. |
| Requires a decision | Commercial rights for CatVTON; which tested VAE revision is canonical; external image-processing/privacy terms; GPU host; retention and quota policy. |

## Existing architecture and backend identification

### Verified facts

- **Flutter application:** `pubspec.yaml` is the project build manifest. The app uses Riverpod providers and Supabase Flutter. `main()` calls `Supabase.initialize` with the app's publishable key when configured and tracks Supabase auth state in [`lib/main.dart`](../../lib/main.dart#L25). `DolabiAuthService` wraps Supabase password sign-up/sign-in and sign-out in [`lib/core/services/auth_service.dart`](../../lib/core/services/auth_service.dart#L1).
- **Data and synchronization:** `SupabaseWardrobeRepository` synchronizes local wardrobe data with Supabase. `clothing_items.id` is a remote UUID, while the app-facing `ClothingItem.id` is a local integer; the bidirectional mapping is stored in SharedPreferences in [`lib/features/closet/data/supabase_wardrobe_repository.dart`](../../lib/features/closet/data/supabase_wardrobe_repository.dart#L532). A VTON API must not treat that local integer as a server garment identifier.
- **Database and Storage:** [`supabase/migrations/20261105173000_wardrobe_sync.sql`](../../supabase/migrations/20261105173000_wardrobe_sync.sql#L12) defines profiles, clothing, outfits, and wardrobe planning. RLS policies bind rows to `auth.uid()`. It creates `wardrobe-media` with `public=false` and limits object access to the user's first path segment (lines 163-174). No `try_on_jobs` table or try-on-specific policy exists in the migrations inspected.
- **Private image access:** The Flutter repository uploads wardrobe/profile images to `wardrobe-media` and creates signed URLs valid for 3,600 seconds in [`lib/features/closet/data/supabase_wardrobe_repository.dart`](../../lib/features/closet/data/supabase_wardrobe_repository.dart#L479). The client checks that remote paths begin with the active user's ID, but that is not a substitute for server-side VTON ownership validation.
- **Edge Functions:** The repository contains `delete-account` and `virtual-try-on`. [`supabase/functions/virtual-try-on/index.ts`](../../supabase/functions/virtual-try-on/index.ts) answers `OPTIONS` and otherwise returns HTTP 410 with “Paid virtual try-on is disabled.” It does not authenticate, enqueue, or run inference. [`supabase/functions/delete-account/index.ts`](../../supabase/functions/delete-account/index.ts#L4) keeps the service-role key server-side, verifies the user's recent authentication, removes that user's objects from `wardrobe-media`, then deletes the auth account. It does not know about a future try-on bucket or job table.
- **No independent Python backend found:** The project root has the Flutter manifest and ML notebook assets, but no `pyproject.toml`, `requirements*.txt`, Dockerfile, or backend service manifest. The only deployed backend evidenced in the application source is Supabase.

### Current Virtual Try-On behavior

- The screen is [`lib/features/try_on/presentation/try_on_screen.dart`](../../lib/features/try_on/presentation/try_on_screen.dart#L175). It selects a person image from the existing profile and a supported top from the wardrobe, validates both locally, then requests user consent before creating an in-memory job.
- `TryOnJob` in [`lib/core/services/manual_try_on_workflow.dart`](../../lib/core/services/manual_try_on_workflow.dart#L45) has a timestamp-derived local ID and transient states; it is not a Postgres job. `ManualTryOnWorkflow` packages `person.png`, `garment.png`, and the notebook for sharing. The app opens Kaggle separately; it does not call an inference API or upload a job to a backend.
- Both the embedded notebook and the supplied results notebook default to `INPUT_MODE = "public_demo"`. The saved notebook has a separate dataset mode, but the Flutter share action does not automatically configure a Kaggle dataset or wire the selected images into a running notebook. A user must complete the external Kaggle steps.
- The screen imports an output from Photos or Files, asks for confirmation, previews it, and offers explicit save/discard. [`LocalTryOnResultStore`](../../lib/core/services/manual_try_on_workflow.dart#L294) stores image files and account-scoped metadata locally (device storage or browser IndexedDB), not in Supabase; the screen supports reopening and deleting these local results.
- Adding a person photo currently saves it as `UserProfile.personPhotoPath`. A production job should reference a temporary per-job input and must not overwrite this profile field.
- Local image checks accept PNG/JPEG/WebP, cap files at 20 MiB, decode the image, and reject images above 40 million pixels. The server must independently enforce equivalent or stricter checks.
- `tryOnServiceProvider` is wired to `ReplicateTryOnService`, but [`lib/core/services/replicate_try_on_service.dart`](../../lib/core/services/replicate_try_on_service.dart) reports `isAvailable == false` and throws that paid inference is disabled. The Try-On screen uses the manual workflow instead; no active Replicate request path was found.
- Existing focused tests include [`test/unit/manual_try_on_workflow_test.dart`](../../test/unit/manual_try_on_workflow_test.dart) and [`test/web_try_on_image_store_test.dart`](../../test/web_try_on_image_store_test.dart). Tests were not run because this task is an audit/report-only request.

### Kaggle evidence and limits

The supplied `F:\Projects\Dolabi\New folder\catvton_report.csv` records **10/10 `SUCCESS`**, 119.93-123.35 seconds per garment, mean **121.01 seconds**, and 4.14 GiB allocated / 5.64 GiB reserved for the batch rows. The supplied result archive was previously checked: all ten output files are valid PNGs at 768 x 1024. These tests use a fixed public demo person and a set of test garments; the notebook's `INPUT_MODE` is `public_demo`. They do not prove operation on Dolabi user photos, an API, multi-user isolation, or production quality.

The saved notebook output reports Python 3.13.16, PyTorch 2.11.0+cu130, CUDA build 13.0, Diffusers 0.35.2, Transformers 4.57.1, Detectron2 0.6, and a Tesla T4 with 14.56 GiB VRAM. It reports a 1.89-second pipeline load after the weights were already downloaded/cached; this is not a cold-container or cold-download measurement. The notebook's male/female demo outputs include a larger 7.63 GiB reserved peak, so the batch-only number should not be used as a universal VRAM maximum.

**Important model mismatch:** The successful notebook in `New folder` pins `stabilityai/sd-vae-ft-mse` revision `c01e0282cf0708e7fdecf07fb5f9089f5bc61c79`; the copy embedded in the app pins `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44`. The CatVTON Space, CatVTON weight, and inpainting model revisions match. The tested result is therefore not an exact reproduction of the VAE bundle currently embedded in the app.

### Missing information

- No Supabase project dashboard, deployed function configuration, production logs, provider contract, or billing account was inspected. Repository policies are evidence of intended configuration, not proof that the remote project currently has exactly those settings.
- The supplied Kaggle notebook does not measure production cold start, queue time, request/upload latency, concurrent-user throughput, or user-image quality. No evidence establishes a commercial license for the CatVTON bundle.

