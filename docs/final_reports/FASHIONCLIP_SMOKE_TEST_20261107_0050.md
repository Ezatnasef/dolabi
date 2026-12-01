# FashionCLIP Local Smoke Test

## Result

- Status: **passed**
- Checkpoint loaded locally: True
- Full benchmark run: **No** (smoke test only)
- Network download attempted: **No** (`local_files_only=True`, Hugging Face offline mode)

## Snapshot verification

- Model: `Marqo/marqo-fashionCLIP`
- Revision: `44f4c655124ed71e90cbf528d82f508d69d8a81b`
- Snapshot directory: `F:\Projects\Dolabi\dolabi_app\ml\experiments\fashionclip_benchmark\.cache\huggingface\hub\models--Marqo--marqo-fashionCLIP\snapshots\44f4c655124ed71e90cbf528d82f508d69d8a81b`
- Required files: 9 checked; missing: []
- Checkpoint size: 598518820 bytes
- Checkpoint SHA-256: `9491b78dc04d0d18828075a2654c74f3c9134151f6d85ee8e8a0b022f24cc598`
- No checkpoint copy was made.

## Loading and architecture

- Custom config class: `MarqoFashionCLIPConfig`
- Custom model class: `MarqoFashionCLIP`
- OpenCLIP architecture used to initialize the weight-compatible model: `ViT-B-16`
- Loaded config model type: `clip`
- Device: `cpu`
- Model load time: 13.588520499999504 seconds
- Warnings: []

## Single-image and single-text embedding checks

- Image: `F:\Projects\Dolabi\dolabi_app\ml\experiments\classifier_candidates\dataset_split\train\tops\longsleeve_00588f87-cda1-46d7-93be-71f0fa889895.jpg`
- Prompt: `A black casual shirt`
- Image embedding shape: `[1, 512]`
- Text embedding shape: `[1, 512]`
- Finite values: image `True, text True`
- L2 norms: image `1.0`, text `1.0`
- Image inference: 3150.7105999990017 ms
- Text inference: 698.3307999998942 ms
- Cosine similarity: 0.16097596287727356
- Similarity finite and within [-1, 1]: True

## Failure details

None

All model weights and generated report files remain under `ml/experiments/fashionclip_benchmark/`.
