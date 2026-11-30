# Dolabi Zero-Cost Virtual Try-On Test Report

## Status summary

| Requirement | Status | Evidence |
|---|---|---|
| Paid Replicate path | **PASS** | Client provider always reports unavailable and throws without network access; the legacy Supabase function returns HTTP 410. The fail-closed test passed with `DOLABI_ENABLE_PAID_TRY_ON=true`. |
| Kaggle notebook deliverable | **PASS** (static checks and cell execution) | Notebook JSON parsed; 16 cells found and all 7 regular Python cells compiled. The first Kaggle preflight cell executed successfully. |
| Free GPU availability | **BLOCKED** (hardware below requirements) | Kaggle offered GPU T4 x2 and showed 30 weekly hours remaining when enabled. The executed preflight measured a Tesla T4 with 14.6 GiB VRAM on the checked device and 19.5 GiB free `/kaggle/working`, below the notebook's 24 GiB single-device and 45 GiB disk gates. |
| Real IDM-VTON inference | **NOT TESTED** | No model weights were downloaded and no generated result was fabricated. |
| Men/women representative cases | **NOT TESTED** | No person-image inference was run. The upstream implementation's fixed mask is `upper_body`; gender support is not established. |
| Garment-category coverage | **PASS** (scope enforced) | The Dolabi workflow accepts tops only. Lower-body garments and dresses are not offered because the pinned upstream path is upper-body-only. |
| Local result import/save/delete | **PASS** (unit-tested) | Image validation, explicit confirmation, account/guest isolation, result saving, and deletion are covered by the focused workflow tests. End-to-end import of a real Kaggle output was not tested. |
| Full Flutter tests | **PASS** | `flutter test --no-pub`: 124 tests passed. |
| Flutter analysis | **PASS** | `flutter analyze --no-pub`: no issues found. |
| Android debug build | **PASS** | Debug APK built successfully for this source with the old paid flag set. |
| Android API 35 runtime install | **BLOCKED** | The API 35 emulator is online, but package installation failed with `INSTALL_FAILED_UPDATE_INCOMPATIBLE` because its existing `com.dolabi.app` has a different signing certificate. The existing app was not uninstalled and its data was preserved. No updated-app startup is claimed. |
| License and attribution | **PASS** (documented) | CC BY-NC-SA 4.0, attribution, non-commercial restriction, and share-alike obligations are documented. |

## Implementation delivered

- Added the pinned IDM-VTON Kaggle notebook at `ml/virtual_try_on/kaggle/idm_vton_kaggle.ipynb`. It checks CUDA, GPU/VRAM, disk, input images, and official pinned checkpoints; runs one upstream inference attempt; and exports a PNG only when real inference succeeds.
- Added the manual workflow to the Flutter Try-On screen: person and top selection, privacy notice and explicit sharing consent, notebook/image sharing, Kaggle guidance, result import, preview, and explicit save or discard.
- Results are local and scoped to the signed-in account or guest. They are deleted with that account's managed local data. The original wardrobe image is not overwritten.
- Removed stale localization copy that described automatic Replicate uploads. Current copy states that images are not shared automatically and that Kaggle processing happens outside Dolabi.
- Added `FREE_VIRTUAL_TRY_ON_GUIDE.md`, `IDM_VTON_LICENSE_AND_USAGE.md`, and `KAGGLE_NOTEBOOK_SETUP.md`.
- The existing Replicate service is retained only as a fail-closed implementation. The retired Edge Function responds with 410; no paid provider call, retry, or mock-success fallback remains in the Try-On execution path.

## Source, demo, and license findings

- IDM-VTON code: `yisol/IDM-VTON`, commit `06ad89ba2f78d77a5ba21d7f7fd392254971fda2`.
- Official model revision: `585a32e74aee241cbc0d0cc3ab21392ca58c916a`.
- Official Space source revision: `906d38c8a74e7c1cd0bf714a363fe2e939fa28b8`.
- The official Space was observed as running during research and accepted person/garment image inputs, but its free quota is limited and accounts with chargeable credits may incur cost after included use. Image retention and permission for Dolabi integration were not verified, so it is not integrated or presented as a guaranteed route.
- CC BY-NC-SA 4.0 is non-commercial. Preserve attribution and share adaptations under compatible terms; this project does not redistribute model weights.

## Remaining owner actions

1. Find a genuinely free, legally permitted runtime with at least 24 GiB VRAM on one CUDA device and 45 GiB free working storage, or keep the current notebook workflow marked **BLOCKED**. Do not select paid compute.
2. Before any future external processing, explicitly consent to uploading the intended person and garment images to Kaggle and attach them privately.
3. If suitable free resources become available, verify real outputs for representative women's and men's person images using upper-body garments only; do not infer support for pants or dresses.
4. Import any real output in Dolabi, confirm its preview, then explicitly save or delete it.
5. Remove the private Kaggle dataset and notebook outputs manually; Dolabi cannot verify remote deletion. Repeat Android runtime QA on a disposable API 35 install with a matching signing key or on a fresh test device; do not uninstall the existing signed app merely to bypass the certificate mismatch.

The UI, notebook, and unit tests do **not** establish that end-to-end Virtual Try-On inference is working. Real inference remains **NOT TESTED**.

## Latest Kaggle GPU preflight

On 2026-11-13, the Kaggle notebook editor successfully executed the preflight cell, despite unrelated Jupyter WebSocket 404 and widget warnings. Kaggle reported Python 3.13.16, PyTorch 2.11.0+cu130, CUDA available, GPU `Tesla T4` with 14.6 GiB VRAM on the checked device, and 19.5 GiB free working storage. The preflight stopped before any download because the available single-device VRAM and working storage are below the documented requirements. At the pinned model revision, four main checkpoint files alone (`unet`, `unet_encoder`, `image_encoder`, and `text_encoder_2`) total over 27 GB (decimal), before preprocessing weights and dependencies.

The notebook had no attached inputs. No person or garment photo was uploaded; no checkpoints were downloaded; no packages were installed; no inference was attempted; and no result was generated. The Kaggle GPU session was stopped after the preflight. The earlier CPU-only probe confirmed the notebook execution path but correctly failed because CUDA was unavailable. No paid service was invoked.

**Conclusion:** Kaggle execution is no longer blocked by cell initialization. The available free T4 allocation is blocked by insufficient resources for this pinned single-device workflow. Do not bypass the preflight, download weights, or claim inference success on this allocation. Real inference remains **NOT TESTED**.

## Earlier Kaggle run attempt

The initial signed-in attempt imported the notebook into a new Kaggle draft and selected GPU T4 x2; Kaggle showed 30 weekly hours remaining. The preflight cell initially appeared unexecuted while Kaggle reported Jupyter WebSocket 404 and cell-bootstrap warnings. No images were attached, no checkpoints were downloaded, and no inference ran. This was followed by the successful cell execution and resource-blocked preflight above.

To continue, the owner needs a legal free runtime with at least 24 GiB VRAM on one CUDA device and 45 GiB free working storage, plus explicit consent before uploading any personal images to Kaggle. If no such free runtime is available, this workflow remains blocked; do not switch to a paid provider or misrepresent the result. Real inference remains **NOT TESTED**.
