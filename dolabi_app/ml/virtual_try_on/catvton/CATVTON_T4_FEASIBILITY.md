# CatVTON on Kaggle T4: Feasibility and Run Status

Date: 2026-11-14

## Decision

**Feasibility: PASS, conditional on the notebook runtime preflight.** A single Tesla T4 is a credible inference target for the official masked CatVTON path. The model card reports less than 8 GB VRAM at 1024x768 for its documented setup; that is not a measured T4-FP16 peak. The available Kaggle allocation was previously measured/reported as two T4s with about 14.6 GiB per GPU and 19.5 GiB free working storage. The notebook selects GPU 0 only; two GPU memories are not combined.

The official project inference CLI accepts `fp16`, and NVIDIA identifies T4 as compute capability 7.5 with FP16 Tensor Core support. The official app defaults to BF16 and its own argument help requires Ampere for BF16; this notebook explicitly uses FP16 and rejects non-T4 hardware. BF16 is not used.

This is not yet a successful inference. The current Kaggle editor has repeatedly failed to establish its Jupyter WebSocket (`404` from `kkb-production.jupyter-proxy.kaggle.net`). No GPU session was started for this attempt, no model weights were downloaded, and no inference result exists. The notebook has a fail-closed preflight; runtime measurements remain **NOT TESTED**.

## Pinned sources

| Component | Pinned source |
|---|---|
| Official author Space code | `zhengchong/CatVTON`, Space commit `24a6952918a8c6168b89ae32ad61e7e447e3987b` |
| CatVTON checkpoint | `zhengchong/CatVTON`, model commit `2969fcf85fe62f2036605716f0b56f0b81d01d79`, `mix-48k-1024/attention` |
| Stable Diffusion inpainting base | `stable-diffusion-v1-5/stable-diffusion-inpainting`, commit `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb` |
| Base mirror verification | The FP32 UNet and safety-checker LFS SHA-256/OIDs match the files at the Space's configured `booksforcharlie/stable-diffusion-inpainting` commit `d260cf3646fe94c6d5d70820b77512f836d7cce2`. The selected Hub repository discloses that it is a mirror and is not affiliated with RunwayML; it is used only because the exact checkpoint files are hash-identical to the Space-configured source. |
| VAE | `stabilityai/sd-vae-ft-mse`, commit `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44` |
| Optional auto-mask build dependency | `facebookresearch/detectron2`, commit `247691a1c292654867deb35cabb27f18d75a1363` |
| Test images | Public male, female, and upper-garment examples in the pinned author Space; no personal images are included or uploaded by this work. |

The GitHub URL in the original project card currently returns 404. The notebook therefore pins the implementation from the author's public Hugging Face Space, rather than pretending the unavailable GitHub checkout was used. It imports only the masked CatVTON pipeline; it does not load FLUX, CatVTON-MaskFree, or any unrelated checkpoints.

## Checkpoint storage calculation

The official masked app uses the following model files:

| Files | Bytes |
|---|---:|
| Stable Diffusion inpainting UNet | 3,438,412,325 |
| Safety checker | 1,216,061,799 |
| Standalone VAE | 334,707,217 |
| CatVTON `mix-48k-1024` attention | 198,303,368 |
| DensePose auto-mask checkpoint | 255,757,821 |
| SCHP ATR checkpoint | 267,449,349 |
| SCHP LIP checkpoint | 267,445,237 |
| **Total with automatic upper-body masking** | **5,978,137,116 bytes (5.98 GB / 5.57 GiB)** |

The paper's model inference itself does not require pose estimation or human parsing; DensePose and SCHP are used by the Space's optional automatic mask generator. A manually supplied mask avoids those last three files and reduces the model payload to **5,187,484,709 bytes (5.19 GB / 4.83 GiB)**.

The full CatVTON Hub repository is about 1.423 GB and includes unused adapters/FLUX files. The full inpainting base repository is much larger than the parts the pipeline loads. The notebook uses `snapshot_download` with allow-lists and reuses the Hugging Face cache path directly; it does not copy cached checkpoints into a second `local_dir`. Thus model-weight cache duplication is **0 bytes by design**. Copying the selected weights into a second directory would add up to another 5.57 GiB and is explicitly avoided.

For the auto-mask route, the measured free space from the prior Kaggle probe was 19.5 GiB. The notebook requires at least 16 GiB before downloads and preserves at least 4 GiB afterward for package wheels/build scratch. A conservative unmeasured working budget is therefore 5.57 GiB of model weights plus a 4 GiB package/build reserve, or about **9.57 GiB** total before small source/config files. This fits the prior free-space measurement, but the actual peak must be recorded in Kaggle; package/build storage is **NOT TESTED**.

## Runtime and preprocessing

- The Space's default resolution is 768x1024 (width x height), with 50 inference steps and guidance scale 2.5 in its UI.
- The pipeline calls `torch.nn.functional.scaled_dot_product_attention`; it does not require xFormers. On T4, the notebook uses PyTorch's supported FP16 path and does not request BF16, TF32, model parallelism, or pooled multi-GPU memory.
- Automatic masking uses DensePose and two SCHP parsers. The notebook runs masking before loading CatVTON and releases the mask models before diffusion inference to reduce overlapping VRAM use.
- Preflight checks CUDA, the exact T4 compute capability, FP16 execution, free disk, and available VRAM. A failed preflight stops execution.
- The notebook saves an output only after inference completes, validates the PNG, rejects the official safety-checker replacement image, and records elapsed time, peak allocated/reserved VRAM, and disk usage.

## License and privacy

CatVTON code, checkpoints, and demo are licensed [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). Attribute Zheng Chong et al., “CatVTON: Concatenation Is All You Need for Virtual Try-On with Diffusion Models,” ICLR 2025 ([paper](https://arxiv.org/abs/2407.15886), [project](https://github.com/Zheng-Chong/CatVTON), [author Space](https://huggingface.co/spaces/zhengchong/CatVTON)). Use is non-commercial, and adaptations must follow share-alike terms. Do not redistribute checkpoint weights or claim unrestricted commercial rights. The Stable Diffusion inpainting base has separate [CreativeML OpenRAIL-M terms](https://huggingface.co/spaces/CompVis/stable-diffusion-license).

The default test inputs are public examples from the pinned author Space. Personal photos are not uploaded automatically. A user who chooses to use personal images must explicitly upload them to their private Kaggle notebook; those images are then processed outside Dolabi. Kaggle session cleanup does not establish remote deletion, so the owner must delete notebook inputs and outputs through Kaggle.

## Exact statuses

- Source/checkpoint identification: **PASS**
- Single-T4 FP16/resource feasibility: **PASS, conditional on Kaggle preflight**
- Kaggle Python/dependency installation and actual peak disk: **NOT TESTED**
- Kaggle notebook execution: **BLOCKED** by the editor's Jupyter WebSocket 404; no session was started to avoid spending free GPU quota
- Real CatVTON inference and valid generated PNG: **NOT TESTED**
- Male and female inference cases: **NOT TESTED** (official demo assets exist for both)
- Paid services or compute: **PASS — none invoked**
