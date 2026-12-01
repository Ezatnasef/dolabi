# Dolabi Free Kaggle CatVTON Try-On

## Status

This workflow packages the selected inputs locally in Dolabi, runs the pinned
CatVTON notebook only when the user explicitly uploads the private package to
Kaggle, and imports the resulting PNG back into Dolabi for local saving.
Dolabi does not upload photos to Supabase, Replicate, or any other service in
this manual workflow.

The notebook and package contract are implemented and covered by local tests.
On 2026-11-29, a real CatVTON run completed on the authenticated Kaggle
Tesla T4 session using a synthetic adult test person, a garment image, and a
visually inspected binary mask. The run produced and validated
`catvton_result.png`.

## Phone workflow

1. In Dolabi, open **Virtual Try-On**, choose a person photo, then choose one
   upper-body garment that has a photo.
2. Tap **Prepare free Kaggle try-on** and accept the privacy notice. In the
   mask editor, paint only the clothing region CatVTON should replace. Red is
   the marked area. Use **Erase** to correct it, switch on **Show
   black-and-white mask**, inspect it, and tap **Use this mask**.
3. Tap **Create Kaggle package (ZIP)** and save/share the resulting
   `dolabi_try_on_package_<id>.zip` somewhere private on the device.
4. Sign in to Kaggle. Create a **private Dataset** and upload that ZIP without
   publishing the Dataset. Keep the notebook private.
5. Extract the ZIP on the device using the Files app. In Kaggle Code, create a
   new notebook by importing the extracted `catvton_kaggle.ipynb`. Attach the
   private Dataset containing the ZIP.
6. In Notebook Settings, select a free Tesla T4 GPU. Enable Internet if
   required for pinned model downloads. Run the cells in order. Inspect the
   black-and-white mask in the mask cell before running the following inference
   cell. If preflight, dependency installation, model loading, or inference
   reports an error, stop; no result has been produced.
7. After the notebook reports a validated `catvton_result.png`, download it
   from Kaggle Outputs to the device.
8. Return to Dolabi's Try-On screen. Choose **Import result from Files** (or
   Photos), select the PNG, confirm the source, review the preview, and tap
   **Save result on this device**. The saved result can be reopened from Saved
   Looks.

## Package contract

The app-created ZIP contains:

| File | Purpose |
|---|---|
| `person.png` | Normalized selected person image |
| `garment.png` | Normalized selected upper-body garment |
| `manual_mask.png` | Binary mask painted in Dolabi; white replaces, black preserves |
| `catvton_kaggle.ipynb` | Notebook with approved pinned revisions and inference checks |
| `README.txt` | Compact usage/privacy instructions |

The mask is prepared and validated in Dolabi and displayed again in Kaggle
before inference. It is not a fabricated rectangular mask and does not require
Detectron2 or a Python edit. A user must paint the intended garment region.

## Model and settings

- CatVTON source: `24a6952918a8c6168b89ae32ad61e7e447e3987b`
- CatVTON weights: `2969fcf85fe62f2036605716f0b56f0b81d01d79`,
  `mix-48k-1024/attention`
- Inpainting base: `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb`
- VAE: `31f26fdeee1355a5c34592e401dd41e45d25a493`
- Tesla T4, GPU 0, FP16, 768 x 1024, 50 steps, guidance 2.5, seed 2026

The notebook does not reinstall or replace PyTorch/CUDA. It installs only its
pinned CatVTON Python dependencies if needed and stops if the existing
PyTorch version changes. Kaggle GPU availability, session quota, internet
access, account verification, and free-tier limits are controlled by Kaggle;
free compute is not guaranteed. The notebook requires enough free disk and GPU
memory and reports specific preflight failures. Lower-body clothing and dresses
are not supported.

## Privacy and licensing

The ZIP is created locally. Nothing is sent to Kaggle until the user chooses
to upload it. After upload, Kaggle receives and processes the selected photos.
Use private Kaggle resources and delete the uploaded Dataset, notebook outputs,
and downloaded copies yourself. Dolabi cannot verify or perform remote
deletion. Do not include real photos in source control or public datasets.

CatVTON's code/checkpoint/demo use is subject to CC BY-NC-SA 4.0 (non-commercial
use, attribution, and applicable share-alike terms). The Stable Diffusion
inpainting base has separate license terms. Review all licenses before reuse.

## Files changed for this workflow

- `dolabi_app/lib/features/try_on/presentation/try_on_screen.dart`
- `dolabi_app/lib/features/try_on/presentation/try_on_mask_editor.dart`
- `dolabi_app/lib/core/services/manual_try_on_workflow.dart`
- `dolabi_app/ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`
- `dolabi_app/ml/virtual_try_on/catvton/kaggle/KAGGLE_PACKAGE_README.txt`
- `dolabi_app/lib/l10n/app_en.arb`
- `dolabi_app/lib/l10n/app_ar.arb`
- Generated localization files under `dolabi_app/lib/core/l10n/generated/`
- `dolabi_app/test/unit/manual_try_on_workflow_test.dart`
- `dolabi_app/test/widget/try_on_mask_editor_test.dart`
- `dolabi_app/backend/catvton_worker/tests/test_kaggle_notebook_contract.py`
- `FREE_KAGGLE_TRYON_GUIDE.md`

## Validation status

| Check | Status |
|---|---|
| `flutter analyze --no-pub` | **PASS** - exit 0, no issues found |
| `flutter test --no-pub` | **PASS** - exit 0, 143 passed, 1 skipped |
| Python CatVTON worker and notebook contract tests | **PASS** - `pytest -q backend/catvton_worker/tests`, exit 0, 27 passed |
| ZIP member, mask validation, import/save/reopen, and bundled notebook contract | **PASS** - covered by Flutter workflow tests |
| Notebook JSON and cell syntax/contract checks | **PASS** - covered by Python notebook contract tests |
| Android release APK build and signature/integrity checks | **PASS** - split APKs built and locally signed with the Android debug key for testing; owner upload signing credentials were not configured |
| Android runtime launch | **PARTIAL** - a physical Android 13 device was available; package process/MainActivity resumed, but full UI/persistence/notification journey remains unverified |
| Kaggle GPU inference from this package | **PASS** — genuine CatVTON inference completed on Tesla T4; 50/50 steps; 768 x 1024; 115.0 seconds; SHA-256 `fefc40150c70c48722f569a8a83a2c6cf2883dd15360184ceb75a9606cdf87da` |
| Generated result visual review | **PASS** — the Kaggle result preview shows the person wearing the selected light garment while preserving pose and background |
| Private Kaggle upload and mobile end-to-end | **PARTIAL** — Kaggle and result generation passed; no Android device was connected and the downloaded bytes could not be persisted by the VS Code browser bridge |
