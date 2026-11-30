# CatVTON License and Usage

## Pinned implementation and model

- Author-linked GitHub repository: [Zheng-Chong/CatVTON](https://github.com/Zheng-Chong/CatVTON). The URL returned 404 during the latest inspection.
- Pinned author Space source used by the notebook: [zhengchong/CatVTON](https://huggingface.co/spaces/zhengchong/CatVTON), revision `24a6952918a8c6168b89ae32ad61e7e447e3987b`.
- CatVTON model checkpoint: [zhengchong/CatVTON](https://huggingface.co/zhengchong/CatVTON), revision `2969fcf85fe62f2036605716f0b56f0b81d01d79`, `mix-48k-1024/attention`.
- Base inpainting model: [stable-diffusion-v1-5/stable-diffusion-inpainting](https://huggingface.co/stable-diffusion-v1-5/stable-diffusion-inpainting), revision `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb`. The selected UNet and safety-checker LFS hashes match the files configured by the pinned author Space. The base model has separate CreativeML OpenRAIL-M terms.
- VAE: [stabilityai/sd-vae-ft-mse](https://huggingface.co/stabilityai/sd-vae-ft-mse), revision `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44`.
- Automatic-mask source dependency: [facebookresearch/detectron2](https://github.com/facebookresearch/detectron2), commit `247691a1c292654867deb35cabb27f18d75a1363`.
- Paper: Zheng Chong et al., “CatVTON: Concatenation Is All You Need for Virtual Try-On with Diffusion Models,” [arXiv:2407.15886](https://arxiv.org/abs/2407.15886), ICLR 2025.

The notebook uses the masked CatVTON pipeline and the `upper` AutoMasker path. It does not load the FLUX pipeline, the separate CatVTON-MaskFree checkpoint, training datasets, or training code. It pins the source and checkpoint revisions and does not redistribute model weights.

## License and attribution

The CatVTON model card marks the code/checkpoint material as [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). Attribute Zheng Chong et al. and retain links to the [project](https://github.com/Zheng-Chong/CatVTON), [author Space](https://huggingface.co/spaces/zhengchong/CatVTON), [model/checkpoints](https://huggingface.co/zhengchong/CatVTON), [paper](https://arxiv.org/abs/2407.15886), and [license](https://creativecommons.org/licenses/by-nc-sa/4.0/). Indicate modifications when sharing adapted material.

CC BY-NC-SA 4.0 permits non-commercial use only. Shared adaptations must follow compatible share-alike terms. Do not claim unrestricted commercial usage, redistribute model weights, or add restrictions inconsistent with the license. The separate Stable Diffusion base model has its own license terms and must be reviewed independently. This notice is not legal advice.

## Hosted demo and privacy

The public [author Space](https://huggingface.co/spaces/zhengchong/CatVTON) accepted person/garment image inputs in its UI, but the latest runtime inspection failed during startup because it attempted to load gated `black-forest-labs/FLUX.1-Fill-dev` without access (HTTP 401). The demo is therefore **BLOCKED** for this investigation. Dolabi does not call, scrape, automate, or depend on it.

The Kaggle notebook is an interactive user-controlled workflow, not a permanent backend. Dolabi never uploads personal photos automatically. Any owner who attaches photos to a private Kaggle dataset is sharing them with a third party and must review Kaggle's terms and retention policy. The notebook cannot verify remote deletion; the owner must delete Kaggle inputs and outputs manually.

## Capability limits and test status

- The notebook uses the official upper-body mask path. Lower-body garments and dresses are not supported by this Dolabi workflow.
- The upstream demo contains male and female example images, but that does not prove that representative outputs succeed. Male and female inference remain **NOT TESTED** until real generated images are validated.
- The model card's `<8 GB` claim is not a measured T4-FP16 peak. The notebook uses FP16 because T4 is compute capability 7.5; it does not use or assume BF16.
- Kaggle availability, quota, Python/CUDA dependency compatibility, and actual peak VRAM/disk must be verified by a real notebook run.

See [CATVTON_KAGGLE_NOTEBOOK_SETUP.md](./CATVTON_KAGGLE_NOTEBOOK_SETUP.md) for execution steps and [CATVTON_ZERO_COST_TEST_REPORT.md](./CATVTON_ZERO_COST_TEST_REPORT.md) for the current status.
