# IDM-VTON License and Usage

## Verified upstream artifacts

- Official code repository: [yisol/IDM-VTON](https://github.com/yisol/IDM-VTON), inspected at commit `06ad89ba2f78d77a5ba21d7f7fd392254971fda2`.
- Official Hugging Face model: [yisol/IDM-VTON](https://huggingface.co/yisol/IDM-VTON), pinned to revision `585a32e74aee241cbc0d0cc3ab21392ca58c916a`.
- Official Hugging Face demo source: [yisol/IDM-VTON Space](https://huggingface.co/spaces/yisol/IDM-VTON), pinned to revision `906d38c8a74e7c1cd0bf714a363fe2e939fa28b8`.
- Paper: Yisol Choi, Sangkyung Kwak, Kyungmin Lee, Hyungwon Choi, and Jinwoo Shin, “Improving Diffusion Models for Authentic Virtual Try-on in the Wild,” [arXiv:2403.05139](https://arxiv.org/abs/2403.05139), ECCV 2024.
- The code and checkpoints are marked [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). The upstream model card identifies the license and links the repository and paper.

## Required attribution and restrictions

Attribute IDM-VTON to the authors and retain links to the [source repository](https://github.com/yisol/IDM-VTON), [model/checkpoints](https://huggingface.co/yisol/IDM-VTON), [paper](https://arxiv.org/abs/2403.05139), and [license](https://creativecommons.org/licenses/by-nc-sa/4.0/). Indicate modifications when redistributing adapted material.

CC BY-NC-SA 4.0 permits only non-commercial use of the licensed material. If adapted material is shared, the applicable share-alike terms require a compatible CC BY-NC-SA license. Do not claim unrestricted commercial rights, sublicense, or impose additional restrictions that conflict with the license. This is a project notice, not legal advice.

The notebook downloads official public checkpoints at a pinned revision; it does not redistribute weights. It also retrieves official Space pre-processing checkpoints. Those components may have their own upstream notices; review the source repository and checkpoint metadata before redistributing any of them. Dolabi does not include model weights in the app.

## Actual model capabilities and unverified cases

The inspected official Space inference function accepts a person image, a garment image, a text garment description, and inference settings. Its automatic mask call is hard-coded to `upper_body`. The UI has no gender selection. This establishes that those images can be submitted to the code, not that every gender/body/clothing combination works.

No representative male-person, female-person, lower-body, dress, or upper-body inference was run for this task. Lower-body and dress support are excluded from Dolabi's guided workflow. Male-person output is unvalidated and must not be presented as a verified capability.

## Optional official hosted demo (not integrated)

At research time, the official public Space API reported `RUNNING`, enabled, public, ungated, and using ZeroGPU hardware. The visible upstream UI accepts user-uploaded person and garment images. It also uses the same fixed upper-body auto-mask. Availability and quotas can change.

Hugging Face's current [ZeroGPU usage documentation](https://huggingface.co/docs/hub/spaces-zerogpu) lists free daily quotas (2 minutes unauthenticated and 5 minutes for free accounts) and explains that PRO/Team/Enterprise accounts can continue beyond included quota using prepaid credits, billed at `$1 per 10 minutes`. That behavior conflicts with Dolabi's strict `$0` budget for accounts with chargeable credits. Dolabi does not call, scrape, automate, or link into the demo; there is no verified guarantee of image retention/deletion or explicit permission for application integration. Do not upload sensitive photos unless you separately review the host's terms and privacy policy.

## Upstream references

- [Official model card](https://huggingface.co/yisol/IDM-VTON)
- [Official Space](https://huggingface.co/spaces/yisol/IDM-VTON)
- [Official source code](https://github.com/yisol/IDM-VTON)
- [CC BY-NC-SA 4.0 legal code](https://creativecommons.org/licenses/by-nc-sa/4.0/legalcode)
- [ZeroGPU documentation and quotas](https://huggingface.co/docs/hub/spaces-zerogpu)
