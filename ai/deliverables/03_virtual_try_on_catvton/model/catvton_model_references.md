# CatVTON model references and license notes

No CatVTON, Stable Diffusion, or VAE weights are packaged locally. The
canonical Kaggle notebook downloads required files only when explicitly run.

| Component | Exact pinned revision | Repository link |
|---|---|---|
| CatVTON author Space/source | `24a6952918a8c6168b89ae32ad61e7e447e3987b` | [zhengchong/CatVTON Space](https://huggingface.co/spaces/zhengchong/CatVTON/tree/24a6952918a8c6168b89ae32ad61e7e447e3987b) |
| CatVTON weights | `2969fcf85fe62f2036605716f0b56f0b81d01d79`; `mix-48k-1024/attention` | [zhengchong/CatVTON model](https://huggingface.co/zhengchong/CatVTON/tree/2969fcf85fe62f2036605716f0b56f0b81d01d79/mix-48k-1024/attention) |
| Stable Diffusion inpainting base | `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb` | [stable-diffusion-v1-5/stable-diffusion-inpainting](https://huggingface.co/stable-diffusion-v1-5/stable-diffusion-inpainting/tree/8a4288a76071f7280aedbdb3253bdb9e9d5d84bb) |
| Approved VAE | `31f26fdeee1355a5c34592e401dd41e45d25a493` | [stabilityai/sd-vae-ft-mse](https://huggingface.co/stabilityai/sd-vae-ft-mse/tree/31f26fdeee1355a5c34592e401dd41e45d25a493) |

The packaged notebook uses the author's public Hugging Face Space as the
pinned source. Its documentation notes that the project's GitHub URL was
unavailable when the notebook was prepared. CatVTON code/checkpoints are
identified as CC BY-NC-SA 4.0; the base inpainting model has separate
CreativeML OpenRAIL-M terms. Review the VAE repository's license separately.
Do not assume that any of these terms permit commercial use or unrestricted
redistribution.
