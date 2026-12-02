# Dolabi CatVTON E2E Report

Date: 2026-12-02

## End-to-end status

| Check | Status | Result |
|---|---|---|
| CatVTON source revision recorded | PASS | `24a6952918a8c6168b89ae32ad61e7e447e3987b`. |
| CatVTON weights revision recorded | PASS | `2969fcf85fe62f2036605716f0b56f0b81d01d79`, subfolder `mix-48k-1024/attention`. |
| Approved VAE revision recorded | PASS | `31f26fdeee1355a5c34592e401dd41e45d25a493`. |
| Fresh inference in this execution | BLOCKED | The authenticated Kaggle notebook editor was used directly through the open browser session and remained running. It verified Python 3.13.16, PyTorch 2.11.0+cu130, Tesla T4, 14.56 GiB VRAM, and synthetic 768x1024 inputs. No fresh `catvton_result.png`, output hash, or `REAL CATVTON INFERENCE PASS` was produced. |
| Result image visually verified | NOT TESTED | No fresh generated result exists. |
| Try-On UI launch on Android | PASS | The information screen opened on API 37 and states that Kaggle processing happens outside Dolabi. |
| Flutter submit/receive/save/reopen flow | NOT TESTED | No fresh generated CatVTON result existed, so the app could not import, save, restart, or reopen it. |

The actual Try-On UI screenshot is [api37-try-on.png](./screenshots/api37-try-on.png). It is evidence of screen navigation only, not CatVTON inference.

## Local input validation

The ignored local QA case contains:

| File | Dimensions | SHA-256 |
|---|---:|---|
| `person.png` | 960 × 1242 | `42fcba918f5ed51d3b73132ee8784e8f37c18c44b30860f570cc9ab275ccb993` |
| `garment.png` | 960 × 720 | `c2fe0eab303900e5a58a2041132196669d083b82bfd6089443d6565de5263e8c` |
| `manual_mask.png` | 960 × 1242 | `005ead47e3f4be439d4650fb1ce76fa052617db4e361c618ec83e91a0b196a56` |

The mask is grayscale and contains only 0 and 255 values; its dimensions match the person image. The files are local test inputs, not evidence that inference ran, and their PNGs are excluded from Git.

## Runtime/dependency boundary

The integration remains a user-initiated Kaggle workflow. The notebook uses the pinned CatVTON, model, base, and VAE revisions documented in the deliverable. It does not bundle model weights or claim a hosted inference service. Kaggle GPU availability and internet access are external requirements; paid GPUs/APIs are not used.

## Evidence limitations

No historical output, simulated metrics, or old screenshot is treated as a fresh inference result. A new Kaggle run, runtime logs, result image review, and app save/reopen verification are required before marking the CatVTON E2E as `PASS`.

## Continuation status

The user reports that their Kaggle notebook is working. This is recorded as user-provided context, not as fresh inference evidence from this execution: no output file, inference log, image hash, or import/save/reopen proof was available here. The screenshot of the notebook editor alone cannot establish that an output was generated.

The free-hosting feasibility review found that Hugging Face ZeroGPU has a free 5-minute daily quota but is Gradio-only, uses RTX PRO 6000 Blackwell hardware, and requires a verified account older than 30 days to host a free Space. The current worker explicitly gates on Tesla T4 compute capability `(7, 5)`. No compatible CatVTON deployment or private authenticated Flutter endpoint was verified; no Space was deployed.

Current PC hardware was checked: NVIDIA Quadro M1200, compute capability `5.0`, 4 GiB. It does not satisfy the current worker's T4 requirement. The Kaggle handoff remains the only available free workflow in this repository; it is manual and network-dependent, not a Dolabi API or mobile-offline inference.

## Closure verdict

**BLOCKED.** The Kaggle page showed compatible T4 and CatVTON pipeline evidence, but it did not provide a downloadable/verifiable fresh `catvton_result.png` or actual execution-report SHA-256 in this closure evidence. It was therefore not imported into Dolabi or used to prove save/reopen behavior.
