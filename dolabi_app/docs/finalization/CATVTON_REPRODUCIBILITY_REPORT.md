# CatVTON Reproducibility Report

**Status date:** 2026-11-15  
**Scope:** Repository and saved Kaggle evidence review; no Kaggle cell was run
for this report.

## Summary

| Verification | Status | Evidence |
|---|---|---|
| CatVTON source/checkpoint revisions | PASS (source inspection) | Pinned revisions below match the established project configuration. |
| Current Kaggle T4 preflight | NOT TESTED | No live runtime or fresh `nvidia-smi` output was obtained. |
| New inference using the historical 10/10 configuration | BLOCKED | No inference was run in the current Kaggle session. |
| Historical model-only output | PASS (historical evidence only) | Saved notebook output reports a valid 768×1024 PNG in 122.38 seconds; it does not prove a current run or app round trip. |
| Controlled VAE comparison | BLOCKED | The two revisions have not been compared with identical inputs and settings. |
| Current peak GPU memory, model-load time, and output size | NOT TESTED | No live run or fresh measurements. |
| Dolabi → Kaggle T4 → Dolabi image round trip | BLOCKED | No image was submitted from Dolabi or returned from Kaggle. |

**Reproducibility verdict: BLOCKED.** The notebook source is pinned, but current
inference and the VAE comparison have not been reproduced.

## Pinned configuration

| Component | Revision/configuration |
|---|---|
| CatVTON source | `24a6952918a8c6168b89ae32ad61e7e447e3987b` |
| CatVTON weights | `2969fcf85fe62f2036605716f0b56f0b81d01d79` |
| Weight subfolder | `mix-48k-1024/attention` |
| SD inpainting base | `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb` |
| Detectron2 | `247691a1c292654867deb35cabb27f18d75a1363` |
| Historically successful VAE | `c01e0282cf0708e7fdecf07fb5f9089f5bc61c79` |
| VAE embedded in the checked-in Kaggle notebook | `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44` |
| Established inference settings | 768×1024, FP16, 50 steps, guidance 2.5, seed 2026 |

The two VAE revisions remain separate. The checked-in notebook currently uses
`31f26fde...`; the historical 10/10 experiment used `c01e0282...`. Neither
revision was changed in this task.

## Runtime and evidence

The following values are recorded in prior notebook/report outputs and are
**historical**, not freshly observed in this run:

| Environment detail | Historical record |
|---|---|
| GPU | Kaggle Tesla T4 allocation; one saved notebook page showed T4 ×2. The inference code uses GPU 0 and does not pool GPU memory. |
| Python | 3.13.16 |
| PyTorch / CUDA build | 2.11.0+cu130 / CUDA build 13.0 |
| Diffusers | 0.35.2 |
| Transformers | 4.57.1 |
| torchvision | 0.26.0+cu130 |
| Detectron2 | 0.6 |
| NumPy | 1.26.4 in the saved environment record; below NumPy 2 as required by the mask path. |

Saved output evidence reports a previous 10/10 batch with a mean near 121
seconds and an individual validated run of 122.38 seconds. A saved public-demo
artifact is identified as
`/kaggle/working/catvton_outputs/catvton_male_upper_demo.png` (768×1024).
These values are not a current T4 measurement. No fresh `nvidia-smi`, package
probe, model-load time, peak allocated/reserved VRAM, file size, or image
quality comparison was recorded.

The current Kaggle editor previously showed WebSocket/resource errors and saved
outputs also contain a separate CUDA-unavailable failure. Do not treat either
the old successful output or the selected accelerator in the editor as proof
that a live GPU kernel is ready.

## Controlled VAE comparison

| VAE revision | Same inputs/settings run now? | Loading | Valid output | Time/VRAM | Visual comparison |
|---|---:|---|---|---|---|
| `c01e0282cf0708e7fdecf07fb5f9089f5bc61c79` | No | NOT TESTED | NOT TESTED | NOT TESTED | NOT TESTED |
| `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44` | No | Historical notebook output only | Historical public-demo output only | Not comparable to a fresh run | NOT TESTED |

**VAE comparison: BLOCKED.** A valid comparison still requires the same
synthetic or explicitly approved person/garment pair, weights, preprocessing,
resolution, precision, seed, steps, and guidance for both runs. Preserve both
outputs and record visible differences; do not choose a VAE based on speed or a
single unpaired output.

## Kaggle app-API feasibility

**NOT VERIFIED / NOT FEASIBLE for the requested app-job bridge on the evidence
available.** Kaggle's [public API documentation](https://www.kaggle.com/docs/api)
describes programmatic Kaggle operations, while the previously reviewed
[notebook documentation](https://www.kaggle.com/docs/notebooks#kaggle-jupyter-server)
describes an experimental Jupyter Server connection for notebook editors. No
documented stable, authenticated endpoint was established for submitting
person/garment jobs from Dolabi, polling isolated job states, and returning
images. A notebook-editor/kernel connection is not a least-privilege app-job
API, and Kaggle notebook sessions can expire or disconnect.

No tunnel, undocumented WebSocket route, Kaggle credential, or paid service was
used. The $0/month constraint is compatible only with a temporary, manually
started free notebook session, subject to availability and quota.

## Test evidence and remaining work

Automated synthetic image tests exercise PNG, JPEG, WebP, size/pixel rejection,
and local-result storage. They do not execute CatVTON.

| Check | Status |
|---|---|
| Fresh Kaggle GPU/environment preflight | NOT TESTED |
| Fresh CatVTON inference on T4 | BLOCKED |
| Two-VAE controlled comparison | BLOCKED |
| Output dimension, corruption, and safety checks from a fresh run | NOT TESTED |
| Full Dolabi image round trip | BLOCKED |

Do not use `Run All` on the currently opened private Kaggle notebook until its
additional non-CatVTON cells have been reviewed. The checked-in notebook is the
reviewed manual reference; run only its intended CatVTON cells and verify the
selected GPU and inputs before spending Kaggle quota.

