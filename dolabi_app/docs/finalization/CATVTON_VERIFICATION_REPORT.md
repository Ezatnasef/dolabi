# CatVTON Verification Report

Generated: 2026-11-14  
Zero-cost/manual workflow static checks: **PASS**.  
Real inference: **BLOCKED**.

## Notebook and app checks

- Notebook: `ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`.
- Current check: valid notebook JSON; 14 total cells; all 9 Python code cells
  compile with Python's built-in `compile`.
- Prior static review records pinned CatVTON source/checkpoint/base/VAE
  revisions, a one-T4 FP16 path, GPU/compute capability/VRAM/disk preflight,
  input/output validation, and no paid-provider call.
- Flutter's manual workflow prepares files only after user action and imports,
  previews, saves, or discards an actual selected result. Tests reject
  unconfirmed/mock results and verify account-scoped ownership.
- The historical IDM-VTON notebook remains in `pubspec.yaml`; no model weights
  are bundled in the app.
- Legacy `virtual-try-on` endpoint returns HTTP 410; no Replicate path is
  reactivated.

## Verification matrix

| Check | Status | Evidence |
|---|---|---|
| Notebook parses and Python code cells compile | PASS | Ran local Python JSON parse and `compile` for all 9 code cells. |
| Pinned revisions and license documentation | PASS | `CATVTON_LICENSE_AND_USAGE.md` records revisions and CC BY-NC-SA 4.0 plus separate base-model terms. |
| GPU/disk/FP16 safety gate | PASS | Notebook's preflight is present; no GPU kernel started. |
| Kaggle editor/GPU availability | BLOCKED | 2026-11-14 recovery evidence reports a blank/loading editor, 403/reCAPTCHA issues, and prior WebSocket 404. |
| GPU model, VRAM, free disk, CUDA/FP16 runtime | NOT TESTED | No Kaggle kernel was started. |
| Model download or inference | NOT TESTED | No weights downloaded; no generated output exists. |
| Public male and female sample cases | NOT TESTED | No image was run through the model. |
| Output image correctness/visual quality | NOT TESTED | No generated image available to inspect. |
| Flutter manual import/preview/save of generated output | NOT TESTED | No real CatVTON output available. |
| Paid API / personal-photo use | PASS | No paid service or personal image was used. |

## Privacy, budget, and licensing

No personal image was uploaded, no paid inference or hosting was used, and no
checkpoint was downloaded. A future Kaggle run requires an explicit,
user-controlled transfer of suitable public or manually supplied test images.
The user must remove Kaggle inputs and outputs. CatVTON is documented as
CC BY-NC-SA 4.0 (non-commercial/share-alike); the Stable Diffusion inpainting
base has separate terms. No unrestricted commercial-use claim is made.

## Next safe action

In an attended normal browser session, resolve Kaggle sign-in/reCAPTCHA,
confirm a harmless CPU cell runs, import the unchanged notebook, and run only
its GPU preflight first. Continue to inference only if the legitimate free
runtime passes its checks and explicit user-controlled test images are
available. See the [recovery evidence](../../../DOLABI_RELEASE_EVIDENCE_2026/20261114_163721_KAGGLE_RECOVERY/RECOVERY_REPORT.md).
