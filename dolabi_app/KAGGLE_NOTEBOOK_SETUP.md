# Kaggle Notebook Setup

Notebook: [ml/virtual_try_on/kaggle/idm_vton_kaggle.ipynb](./ml/virtual_try_on/kaggle/idm_vton_kaggle.ipynb)

## Prepare inputs privately

1. Save a copy of the person photo and the selected upper-body garment photo.
2. In Kaggle's UI, create a new **private** dataset containing `person.png` and `garment.png`. Dolabi shares PNG copies of the validated images. Do not publish this dataset.
3. Create/open a Kaggle notebook, upload the `.ipynb` shared by Dolabi, and attach the private dataset under notebook inputs.
4. Select Kaggle's free GPU accelerator. No API token, Kaggle credential, notebook secret, paid hosting, or public tunnel is needed.

## Resource and dependency checks

The first executable cell prints Python, PyTorch, CUDA availability, each visible GPU name/VRAM, and free `/kaggle/working` disk. The pinned upstream inference code moves its models to one CUDA device; the notebook does not combine the memory of multiple GPUs. It stops before model downloads unless the first CUDA device has at least 24 GiB VRAM and at least 45 GiB of free working storage is available.

The notebook fetches the official Space code and pre-processing checkpoints at revision `906d38c8a74e7c1cd0bf714a363fe2e939fa28b8` and the official IDM-VTON checkpoint at revision `585a32e74aee241cbc0d0cc3ab21392ca58c916a`. At the pinned model revision, the `unet`, `unet_encoder`, `image_encoder`, and `text_encoder_2` checkpoint files alone total over 27 GB (decimal), before the remaining model, preprocessing checkpoints, source, dependencies, and outputs. The notebook uses the official Space requirements file; some upstream auxiliary dependencies are not version-pinned. A dependency or download failure is a blocker; do not substitute arbitrary mirrors or paid services.

## Run and export

Run cells in order. The notebook validates PNG person/garment inputs, loads the pinned official upstream inference function without launching its Gradio server, makes one inference attempt, validates the returned image, and writes a real result to:

`/kaggle/working/output/idm_vton_result.png`

The notebook displays and links that PNG only if inference returns a valid image. CUDA OOM, unavailable GPU/quota, missing checkpoint, and package failures stop with an error. There is no mock path or automatic retry.

The official inference implementation uses a fixed `upper_body` mask. It does not validate male-person, lower-body, or dress combinations.

## Cleanup

Download the output and import it in Dolabi. Then remove the private dataset from Kaggle and clear notebook/session outputs and cached checkpoints according to Kaggle's current UI. The notebook and Dolabi cannot verify Kaggle's remote deletion. Do not publish the notebook with personal files attached.

## Verification state

**Kaggle runtime preflight (2026-11-13): BLOCKED.** The signed-in Kaggle account offered GPU T4 x2 and showed 30 weekly hours remaining when enabled. The notebook cell executed successfully and reported Python 3.13.16, PyTorch 2.11.0+cu130, CUDA available, `Tesla T4` with 14.6 GiB VRAM on the checked device, and 19.5 GiB free `/kaggle/working` storage. Both resources are below the notebook gates (24 GiB VRAM on one device; 45 GiB disk). No images were attached, no model or preprocessing checkpoints were downloaded, no dependencies were installed, and no inference was run. The GPU session was stopped after the preflight. The real inference status remains **NOT TESTED**; this account's observed free Kaggle allocation cannot run the pinned workflow as written.
