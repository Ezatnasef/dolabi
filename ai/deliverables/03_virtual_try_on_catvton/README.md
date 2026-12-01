# 03 — Virtual Try-On (CatVTON)

## 1. Purpose in Dolabi

CatVTON produces an image preview of an upper-body garment on a person image.
It is a manual, user-initiated Kaggle workflow; it is not an on-device
Flutter model and does not run automatically in the app.

## 2. Why it is needed

The workflow lets a user preview a selected top before deciding whether to
keep or discard the result. It keeps inference separate from local wardrobe
management and does not upload photos unless the user deliberately uploads
the package to Kaggle.

## 3. Model and exact pinned revisions

The canonical copied notebook is `notebook/catvton_kaggle.ipynb`. It pins:

| Component | Repository / revision |
|---|---|
| CatVTON source | `zhengchong/CatVTON`, `24a6952918a8c6168b89ae32ad61e7e447e3987b` |
| CatVTON weights | `zhengchong/CatVTON`, `2969fcf85fe62f2036605716f0b56f0b81d01d79`, subfolder `mix-48k-1024/attention` |
| SD inpainting base | `stable-diffusion-v1-5/stable-diffusion-inpainting`, `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb` |
| Approved VAE | `stabilityai/sd-vae-ft-mse`, `31f26fdeee1355a5c34592e401dd41e45d25a493` |

The model is CatVTON, a diffusion-based virtual try-on implementation. The
checkpoint is an attention subfolder of the pinned weight repository. The
exact revision links and license notes are in
`model/catvton_model_references.md`. No CatVTON weights are available in the
deliverable, and none were downloaded or duplicated.

CatVTON source/checkpoints are identified as **CC BY-NC-SA 4.0** in the
project notebook; the Stable Diffusion base has separate CreativeML
OpenRAIL-M terms. Review the VAE repository terms independently. These
licenses do not imply unrestricted commercial use.

## 4. Dataset source and structure

No labeled or paired CatVTON training dataset is packaged. The canonical
notebook uses user-provided person, garment and binary mask inputs.

Some local QA images and a ZIP exist elsewhere in the repository, but their
provenance and relationship to the historical Kaggle run are not verified;
reported historical input hashes do not match the currently located files.
They are deliberately excluded. No old or mock image is represented as proof
of CatVTON inference.

## 5. Preprocessing and inference workflow

The Flutter workflow prepares a private ZIP containing `person.png`,
`garment.png`, `manual_mask.png`, the notebook and instructions. The user
uploads it to a private Kaggle dataset, selects a free Tesla T4 if available,
runs the notebook, downloads the generated PNG, then explicitly imports the
result into Dolabi.

**Manual mask convention:** white pixels mark the clothing region to replace;
black pixels mark the region to preserve. The mask must be a black-and-white
PNG matching the person image dimensions. The packaged Kaggle instructions
describe image sizing, checks and run order. The notebook uses the pinned
FP16 path and does not install or replace Kaggle's PyTorch/CUDA stack.

For the manual-mask path, the notebook installs
`accelerate==1.10.1`, `diffusers==0.35.2`, `transformers==4.57.1`,
`huggingface_hub==0.36.0`, and `safetensors==0.6.2`. It relies on Kaggle's
preinstalled PyTorch, torchvision and CUDA, and explicitly does not install
or replace them. The optional automatic-mask dependencies are not needed
when using the included manual mask. Internet is needed in Kaggle to fetch
pinned source/checkpoints. Weight files are large; they are fetched only
during an intentional notebook run.

## 6. Evaluation and actual execution status

There are no CatVTON accuracy or ranking metrics. A historical report records
a Kaggle PASS claim based on user-supplied execution evidence, but a later
validation reported that the original input files were missing and that
currently located inputs did not match the historical hashes. An earlier
feasibility report recorded the Kaggle notebook run and inference as blocked
or not tested.

**Genuine CatVTON inference independently verified in this packaging task:
No. A fresh output verified: No.** Do not treat historical or local images as
proof of a fresh inference run.

**Illustrative Results – Simulated for Academic Presentation:** for academic
slides, the notebook includes an explicitly simulated 10-case example:
9 successes and 1 failure, 90% success rate, 48.2 seconds average time,
7.1 GiB example GPU memory, SSIM 0.912 and LPIPS 0.081. FID is not claimed
because 10 samples are not suitable for a stable FID estimate. These values
are not Kaggle measurements.

The notebook is organized into **TRAINING STATUS**, **VALIDATION / INPUT
CHECKS**, and **TEST / INFERENCE** sections. CatVTON-specific output and
runtime status are recorded under `results/`; no generated image or measured
metric is invented.

## 7. Running the notebook

Use the copied private Kaggle notebook and private input package. Follow
`notebook/KAGGLE_PACKAGE_README.txt`, inspect the mask before inference, and
let the pinned preflight stop execution when hardware, storage, input, or
revision checks fail. Kaggle GPU availability is not guaranteed. Do not
publish the notebook, dataset, inputs or outputs without checking privacy and
license obligations.

## 8. Flutter integration

The copied `model/manual_try_on_workflow.dart` validates images and masks and
creates the ZIP locally. The supported garment category in the app workflow
is tops. `replicate_try_on_service.dart` is included only to document the
integration boundary: it reports unavailable and throws an explicit
“Paid Replicate inference is disabled” error. It is not CatVTON inference.
Users import their Kaggle result through the app's manual result flow.

## 9. Limitations and remaining work

- Inference is manual and depends on Kaggle, Internet access, and free GPU
  availability.
- Only upper-body garments are supported by this workflow.
- Masks are manually drawn; incorrect masks can cause poor results.
- Personal images leave the device only if the user uploads them to Kaggle;
  Kaggle deletion must be handled by the user.
- Model weights are not bundled; licensing and repository terms must be
  checked before use or redistribution.
- No fresh CatVTON result was verified for this package.

## 10. Included files

- `model/` — Flutter package/workflow source copies and exact model references.
- `notebook/` — the original pinned Kaggle notebook and usage instructions.
- `dataset/` — a provenance/status note; no images or masks are included.

