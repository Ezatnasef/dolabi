# CatVTON Kaggle Notebook Setup

Notebook: [ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb](./ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb)

## Requirements

- Use a private Kaggle notebook and an available free GPU accelerator.
- Enable notebook Internet so it can download pinned public code and checkpoints.
- The preflight accepts one Tesla T4 (compute capability 7.5) and tests FP16. It uses `cuda:0` only; T4 x2 does not pool VRAM.
- No Hugging Face token, API secret, paid API, paid compute, public tunnel, or permanent server is used.

Kaggle controls GPU availability and weekly quota. A stopped or unavailable free GPU means the workflow is unavailable until a later session; there is no paid fallback.

## Use the images selected in Dolabi

1. In Dolabi, choose a person photo and one upper-body wardrobe item, then explicitly approve sharing.
2. Share the generated `catvton_kaggle.ipynb`, `person.png`, and `garment.png` to a private location.
3. In Kaggle, create a private dataset containing exactly `person.png` and `garment.png`. Attach it to the private notebook. Do not publish it.
4. In the first configuration cell, set `INPUT_MODE = "kaggle_dataset"`. The notebook requires exactly one attached `person.png` and one `garment.png`; it validates file size, image decoding, and pixel dimensions before preprocessing.
5. Select GPU T4 x2 in Kaggle settings if that free accelerator is available. The notebook selects only the first T4.
6. Run cells in order. The notebook downloads the pinned source/checkpoints, generates an upper-body mask, loads the official masked CatVTON pipeline in FP16, and attempts one inference.
7. Download `/kaggle/working/catvton_outputs/catvton_result.png` only after the inference cell reports a validated real result. If the cell fails, no new output is written. Remove any specific old output before a later attempt.
8. Import the PNG into Dolabi, verify the preview, and explicitly save or discard it.

The notebook defaults to a public male demo image for a reproducible model test. That output is labeled `catvton_male_upper_demo.png` and must not be presented as the result for a Dolabi user's image. The optional second case uses a public female example and writes `catvton_female_upper_demo.png`.

## Masking and dependencies

The default automatic mask is the pinned author's upper-body AutoMasker, which uses official DensePose and SCHP checkpoints. Detectron2 is built from a pinned official source commit. PyTorch and torchvision are not replaced. If Python/CUDA/NumPy or the Detectron2 build is incompatible, stop; do not install arbitrary binaries or force the preflight.

Manual mode is separate and explicit. It requires a prepared binary mask PNG path (white pixels are replaced, black pixels are preserved). Dolabi does not currently create or share a mask. For the optional female test in manual mode, provide a separate female mask. Do not switch to manual mode as an automatic fallback after an error.

## Resource gates and storage

At startup the notebook requires at least 12 GiB free VRAM and 16 GiB free `/kaggle/working` storage. The 12 GiB gate is conservative: the CatVTON model card reports less than 8 GB for its documented setup, but no T4-FP16 peak has been measured. The gate preserves approximately 4 GiB beyond that published target and is intentionally not lowered without real measurements.

The selected automatic-mask checkpoint payload is 5,978,137,116 bytes (5.57 GiB): the inpainting UNet, safety checker, VAE, CatVTON attention, DensePose, and two SCHP checkpoints. The notebook reuses the Hugging Face cache and does not copy the weights to a second `local_dir`. It requires at least 4 GiB free after downloads for runtime/build scratch. Actual peak disk use is not verified until Kaggle completes the run.

## Privacy, result cleanup, and failure

Personal images are transferred to Kaggle only after the owner separately uploads the private dataset. Kaggle processes these files outside Dolabi. The notebook does not provide an API or background service and cannot verify remote deletion. Remove the Kaggle dataset, notebook inputs, outputs, and session files yourself after downloading the result.

CUDA, VRAM, disk, dependency, checkpoint, image-validation, or inference failures stop the notebook. There is no mock output, automatic retry, or success-shaped fallback. The output is saved only after the official pipeline returns a non-placeholder image and PNG validation succeeds.

For license and tested-status details, see [CATVTON_LICENSE_AND_USAGE.md](./CATVTON_LICENSE_AND_USAGE.md) and [CATVTON_ZERO_COST_TEST_REPORT.md](./CATVTON_ZERO_COST_TEST_REPORT.md).
