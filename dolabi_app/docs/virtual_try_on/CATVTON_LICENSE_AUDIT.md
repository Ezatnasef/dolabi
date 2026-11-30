# CatVTON Model and License Audit

**Audit date:** 2026-11-15  
**Scope:** Read-only inspection of the pinned Kaggle notebook, embedded app notebook, model cards, and source metadata. This is a technical license inventory, not legal advice.

## Tested model bundle

The successful `F:\Projects\Dolabi\New folder\catvton-kaggle.ipynb` pins and loads these artifacts:

| Component | Repository/revision | Evidence and notes |
|---|---|---|
| CatVTON inference code / Space | `zhengchong/CatVTON`, `24a6952918a8c6168b89ae32ad61e7e447e3987b` | The pinned Hugging Face Space revision exists. Its pinned `README.md` declares `license: cc-by-nc-sa-4.0` and Gradio 5.49.1. |
| CatVTON weights | `zhengchong/CatVTON`, `2969fcf85fe62f2036605716f0b56f0b81d01d79` | The notebook loads `mix-48k-1024/attention/model.safetensors`; the pinned Hugging Face revision exists. |
| Inpainting base | `stable-diffusion-v1-5/stable-diffusion-inpainting`, `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb` | The pinned revision exists. Its model card declares CreativeML OpenRAIL-M and describes the model's intended use as research. |
| VAE used by successful batch | `stabilityai/sd-vae-ft-mse`, `c01e0282cf0708e7fdecf07fb5f9089f5bc61c79` | The pinned revision exists; the model card metadata declares MIT. |
| Auto-mask implementation | Detectron2 `247691a1c292654867deb35cabb27f18d75a1363`, plus DensePose/SCHP checkpoints from the CatVTON model repository | The notebook uses the auto upper-body mask. The exact license/redistribution terms of each auxiliary checkpoint were not separately verified here. |

The separate notebook bundled in `dolabi_app/ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb` instead pins VAE `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44`. Do not silently substitute either revision in a production build: first reproduce the successful result with one frozen, documented artifact bundle and record its hashes.

## Runtime and hardware evidence

| Attribute | Upstream statement or observed Kaggle value |
|---|---|
| Python | CatVTON model card's install example specifies Python 3.9.0. The successful notebook actually ran on Python 3.13.16. This demonstrates that notebook's environment, not general upstream support for Python 3.13. |
| PyTorch / CUDA | Observed `torch 2.11.0+cu130`, CUDA build 13.0, CUDA available. |
| Other observed packages | Diffusers 0.35.2; Transformers 4.57.1; Detectron2 0.6; torchvision 0.26.0+cu130. The notebook pins Accelerate 1.10.1, Hugging Face Hub 0.36.0, Safetensors 0.6.2, and its auto-mask dependencies. |
| GPU / precision | One Tesla T4 (compute capability 7.5); FP16; only `cuda:0` used. Kaggle reported 14.56 GiB total and 14.46 GiB free before loading. |
| Resolution / inference | 768 x 1024, 50 steps, guidance scale 2.5, automatic upper-body mask. The CatVTON card describes under 8 GB VRAM at 1024 x 768; the notebook's observed female-demo peak was 7.63 GiB reserved. |
| Timings | Ten-garment mean 121.01 seconds (range 119.93-123.35). Auto-mask example 9.77 seconds; cached pipeline load example 1.89 seconds. Cold start, first-time checkpoint download, provider initialization, and network transfers were not measured. |

The 10-garment test reused a fixed public demo person and test garments. It establishes a successful inference experiment only, not a deployment or user-data validation.

## License findings

| Artifact | License evidence | Production implication |
|---|---|---|
| CatVTON Space/code | Pinned Space `README.md` declares `cc-by-nc-sa-4.0`; the CatVTON model card also displays CC BY-NC-SA 4.0. | **Non-commercial restriction applies.** Attribution and ShareAlike obligations also need review. The license does not authorize commercial use. |
| CatVTON checkpoint | CatVTON model card displays the same CC BY-NC-SA 4.0 license for the published model repository. | Treat the tested checkpoint as non-commercial unless the rights holder grants separate written permission. |
| Stable Diffusion Inpainting | Pinned model card declares CreativeML OpenRAIL-M and lists use restrictions. The card describes the model as intended for research use. | This is a separate license with its own use restrictions; do not infer unrestricted commercial permission from the license name. It does not override CatVTON's non-commercial condition. |
| `sd-vae-ft-mse` | The model card's repository metadata declares MIT. | MIT does not remove restrictions imposed by the other components. |
| DensePose/SCHP weights and other dependencies | Exact per-checkpoint terms were not established in this audit. | Inventory the complete artifact/dependency SBOM and applicable notices before redistribution or commercial use. |

## Go/no-go conclusion

**Commercial production is a no-go under the currently documented CatVTON license.** Obtain explicit written commercial permission covering the code, checkpoint, and all required auxiliary weights, or stop before production deployment. Do not treat successful Kaggle execution, an API provider, or a private endpoint as a license grant. Have counsel review the OpenRAIL-M restrictions, attribution/ShareAlike obligations, image/data terms, and the intended product use.

This audit makes no change to the tested model and does not recommend silently replacing it. The VAE mismatch and auxiliary-checkpoint rights are unresolved gates for a reproducible, authorized deployment.

## Sources

- [Pinned CatVTON Hugging Face Space revision](https://huggingface.co/spaces/zhengchong/CatVTON/tree/24a6952918a8c6168b89ae32ad61e7e447e3987b) and its [pinned README/license metadata](https://huggingface.co/spaces/zhengchong/CatVTON/raw/24a6952918a8c6168b89ae32ad61e7e447e3987b/README.md); see also the [CC BY-NC-SA 4.0 license text](https://creativecommons.org/licenses/by-nc-sa/4.0/).
- [CatVTON model card and license badge](https://huggingface.co/zhengchong/CatVTON).
- [Pinned CatVTON checkpoint revision](https://huggingface.co/zhengchong/CatVTON/tree/2969fcf85fe62f2036605716f0b56f0b81d01d79).
- [Pinned Stable Diffusion Inpainting revision](https://huggingface.co/stable-diffusion-v1-5/stable-diffusion-inpainting/tree/8a4288a76071f7280aedbdb3253bdb9e9d5d84bb) and [model card](https://huggingface.co/stable-diffusion-v1-5/stable-diffusion-inpainting).
- [Pinned VAE revision](https://huggingface.co/stabilityai/sd-vae-ft-mse/tree/c01e0282cf0708e7fdecf07fb5f9089f5bc61c79) and [model card metadata](https://huggingface.co/stabilityai/sd-vae-ft-mse).

