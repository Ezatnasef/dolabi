# FashionCLIP Local Smoke Test

## Result

- Status: **failed**
- Checkpoint loaded locally: False
- Full benchmark run: **No** (smoke test only)
- Network download attempted: **No** (`local_files_only=True`, Hugging Face offline mode)

## Snapshot verification

- Model: `Marqo/marqo-fashionCLIP`
- Revision: `44f4c655124ed71e90cbf528d82f508d69d8a81b`
- Snapshot directory: `F:\Projects\Dolabi\dolabi_app\ml\experiments\fashionclip_benchmark\.cache\huggingface\hub\models--Marqo--marqo-fashionCLIP\snapshots\44f4c655124ed71e90cbf528d82f508d69d8a81b`
- Required files: 9 checked; missing: []
- Checkpoint size: None bytes
- Checkpoint SHA-256: `None`
- No checkpoint copy was made.

## Loading and architecture

- Custom config class: `Not loaded`
- Custom model class: `Not loaded`
- OpenCLIP architecture used to initialize the weight-compatible model: `Not loaded`
- Loaded config model type: `Not loaded`
- Device: `Not loaded`
- Model load time: Not measured seconds
- Warnings: []

## Single-image and single-text embedding checks

- Image: `Not available`
- Prompt: `A black casual shirt`
- Image embedding shape: `None`
- Text embedding shape: `None`
- Finite values: image `False, text False`
- L2 norms: image `Not available`, text `Not available`
- Image inference: Not measured ms
- Text inference: Not measured ms
- Cosine similarity: Not available
- Similarity finite and within [-1, 1]: False

## Failure details

{'type': 'NotImplementedError', 'message': 'Cannot copy out of meta tensor; no data! Please use torch.nn.Module.to_empty() instead of torch.nn.Module.to() when moving module from meta to a different device.', 'traceback': 'Traceback (most recent call last):\n  File "F:\\Projects\\Dolabi\\dolabi_app\\ml\\experiments\\fashionclip_benchmark\\smoke_test.py", line 167, in run\n    model, model_info = load_encoder(device=device, snapshot_dir=snapshot_dir)\n                        ~~~~~~~~~~~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^\n  File "F:\\Projects\\Dolabi\\dolabi_app\\ml\\experiments\\fashionclip_benchmark\\model_loader.py", line 108, in load_encoder\n    model = model_class.from_pretrained(\n        str(snapshot),\n    ...<3 lines>...\n        use_safetensors=True,\n    )\n  File "F:\\Projects\\Dolabi\\dolabi_app\\ml\\experiments\\fashionclip_benchmark\\.venv\\Lib\\site-packages\\transformers\\modeling_utils.py", line 309, in _wrapper\n    return func(*args, **kwargs)\n  File "F:\\Projects\\Dolabi\\dolabi_app\\ml\\experiments\\fashionclip_benchmark\\.venv\\Lib\\site-packages\\transformers\\modeling_utils.py", line 4508, in from_pretrained\n    model = cls(config, *model_args, **model_kwargs)\n  File "F:\\Projects\\Dolabi\\dolabi_app\\ml\\experiments\\fashionclip_benchmark\\.cache\\huggingface\\modules\\transformers_modules\\44f4c655124ed71e90cbf528d82f508d69d8a81b\\marqo_fashionCLIP.py", line 23, in __init__\n    self.model = create_model(config.open_clip_model_name, output_dict=True)\n                 ~~~~~~~~~~~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^\n  File "F:\\Projects\\Dolabi\\dolabi_app\\ml\\experiments\\fashionclip_benchmark\\.venv\\Lib\\site-packages\\open_clip\\factory.py", line 376, in create_model\n    model.to(device=device)\n    ~~~~~~~~^^^^^^^^^^^^^^^\n  File "F:\\Projects\\Dolabi\\dolabi_app\\ml\\experiments\\fashionclip_benchmark\\.venv\\Lib\\site-packages\\torch\\nn\\modules\\module.py", line 1355, in to\n    return self._apply(convert)\n           ~~~~~~~~~~~^^^^^^^^^\n  File "F:\\Projects\\Dolabi\\dolabi_app\\ml\\experiments\\fashionclip_benchmark\\.venv\\Lib\\site-packages\\torch\\nn\\modules\\module.py", line 915, in _apply\n    module._apply(fn)\n    ~~~~~~~~~~~~~^^^^\n  File "F:\\Projects\\Dolabi\\dolabi_app\\ml\\experiments\\fashionclip_benchmark\\.venv\\Lib\\site-packages\\torch\\nn\\modules\\module.py", line 915, in _apply\n    module._apply(fn)\n    ~~~~~~~~~~~~~^^^^\n  File "F:\\Projects\\Dolabi\\dolabi_app\\ml\\experiments\\fashionclip_benchmark\\.venv\\Lib\\site-packages\\torch\\nn\\modules\\module.py", line 942, in _apply\n    param_applied = fn(param)\n  File "F:\\Projects\\Dolabi\\dolabi_app\\ml\\experiments\\fashionclip_benchmark\\.venv\\Lib\\site-packages\\torch\\nn\\modules\\module.py", line 1348, in convert\n    raise NotImplementedError(\n    ...<2 lines>...\n    ) from None\nNotImplementedError: Cannot copy out of meta tensor; no data! Please use torch.nn.Module.to_empty() instead of torch.nn.Module.to() when moving module from meta to a different device.\n'}

All model weights and generated report files remain under `ml/experiments/fashionclip_benchmark/`.
