from __future__ import annotations

import os
import time
import json
from pathlib import Path
from typing import Any

from config import HF_HOME, MODEL_ID, MODEL_REVISION, MODEL_SNAPSHOT_DIR


REQUIRED_SNAPSHOT_FILES = (
    "model.safetensors",
    "config.json",
    "marqo_fashionCLIP.py",
    "preprocessor_config.json",
    "tokenizer_config.json",
    "tokenizer.json",
    "vocab.json",
    "merges.txt",
    "special_tokens_map.json",
)


def load_encoder(
    device: str = "auto",
    snapshot_dir: Path = MODEL_SNAPSHOT_DIR,
) -> tuple["FashionClipEncoder", dict[str, Any]]:
    os.environ["HF_HOME"] = str(HF_HOME)
    os.environ["HF_MODULES_CACHE"] = str(HF_HOME / "modules")
    os.environ["HF_HUB_OFFLINE"] = "1"
    os.environ["TRANSFORMERS_OFFLINE"] = "1"
    started = time.perf_counter()
    snapshot = Path(snapshot_dir).resolve()
    missing = [
        filename for filename in REQUIRED_SNAPSHOT_FILES
        if not (snapshot / filename).is_file()
    ]
    if missing:
        raise FileNotFoundError(
            f"Incomplete local FashionCLIP snapshot at {snapshot}; missing: {', '.join(missing)}"
        )
    weight_file = snapshot / "model.safetensors"
    if weight_file.stat().st_size == 0:
        raise ValueError(f"FashionCLIP checkpoint is empty: {weight_file}")

    try:
        import torch
        from safetensors.torch import load_file
        from transformers import CLIPProcessor
        from transformers.dynamic_module_utils import get_class_from_dynamic_module
    except ImportError as error:
        raise RuntimeError(
            "FashionCLIP dependencies are not installed. Activate this benchmark's "
            "virtual environment and install requirements.txt."
        ) from error

    if device == "auto":
        resolved_device = "cuda" if torch.cuda.is_available() else "cpu"
    elif device == "cuda" and not torch.cuda.is_available():
        raise RuntimeError("CUDA was requested but is not available in this environment")
    elif device in {"cpu", "cuda"}:
        resolved_device = device
    else:
        raise ValueError("device must be one of: auto, cpu, cuda")

    snapshot_config = json.loads((snapshot / "config.json").read_text(encoding="utf-8"))
    auto_map = snapshot_config.get("auto_map", {})
    config_reference = auto_map.get("AutoConfig")
    model_reference = auto_map.get("AutoModel")
    if not isinstance(config_reference, str) or not isinstance(model_reference, str):
        raise ValueError("Snapshot config must declare custom AutoConfig and AutoModel classes")

    config_class_name = config_reference.rsplit(".", 1)[-1]
    model_class_name = model_reference.rsplit(".", 1)[-1]
    config_class = get_class_from_dynamic_module(
        config_reference,
        str(snapshot),
        local_files_only=True,
    )
    model_class = get_class_from_dynamic_module(
        model_reference,
        str(snapshot),
        local_files_only=True,
    )
    # The upstream custom config omits model_type, although config.json declares
    # "clip". Aligning the class metadata prevents Transformers' architecture
    # mismatch warning while retaining the pinned custom implementation.
    config_class.model_type = snapshot_config.get("model_type", "clip")
    config = config_class.from_pretrained(
        str(snapshot),
        local_files_only=True,
    )
    upstream_open_clip_name = config.open_clip_model_name
    if upstream_open_clip_name != f"hf-hub:{MODEL_ID}":
        raise ValueError(
            f"Unexpected FashionCLIP architecture identifier: {upstream_open_clip_name}"
        )
    # The safetensors checkpoint contains the fine-tuned ViT-B/16 weights.
    # Build the same architecture from OpenCLIP's installed config registry,
    # then load the checkpoint locally; this avoids fetching duplicate hub
    # weights from inside the custom model constructor.
    config.open_clip_model_name = "ViT-B-16"
    processor = CLIPProcessor.from_pretrained(
        str(snapshot),
        local_files_only=True,
        use_fast=False,
    )
    model = model_class(config)
    state_dict = load_file(str(weight_file), device="cpu")
    model.load_state_dict(state_dict, strict=True)
    del state_dict

    model.eval()
    model.to(resolved_device)
    encoder = FashionClipEncoder(model, processor, torch, resolved_device)
    cached_weight_bytes = sum(
        path.stat().st_size for path in snapshot.rglob("*") if path.is_file()
    )
    details = {
        "model_id": MODEL_ID,
        "revision": MODEL_REVISION,
        "snapshot_dir": str(snapshot),
        "device": resolved_device,
        "load_seconds": time.perf_counter() - started,
        "weights_downloaded_this_run": False,
        "pinned_snapshot_bytes": cached_weight_bytes,
        "checkpoint_bytes": weight_file.stat().st_size,
        "checkpoint_sha256": _sha256_file(weight_file),
        "custom_code_enabled": True,
        "config_class": config_class_name,
        "model_class": model_class_name,
        "open_clip_architecture": "ViT-B-16",
        "original_open_clip_model_name": upstream_open_clip_name,
        "model_config_type": config.model_type,
        "remote_code_note": (
            "The pinned snapshot's custom configuration/model classes were loaded "
            "with local_files_only=True. The source was reviewed."
        ),
    }
    return encoder, details


def _sha256_file(path: Path) -> str:
    import hashlib

    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


class FashionClipEncoder:
    def __init__(self, model: Any, processor: Any, torch_module: Any, device: str) -> None:
        self.model = model
        self.processor = processor
        self.torch = torch_module
        self.device = device

    def encode_images(self, images: list[Any]) -> Any:
        if not images:
            raise ValueError("encode_images requires at least one image")
        inputs = self.processor(images=images, return_tensors="pt")
        pixel_values = inputs["pixel_values"].to(self.device)
        with self.torch.inference_mode():
            features = self.model.get_image_features(pixel_values=pixel_values, normalize=True)
        return self.torch.nn.functional.normalize(features.float(), dim=-1).cpu().numpy()

    def encode_texts(self, texts: list[str]) -> Any:
        if not texts:
            raise ValueError("encode_texts requires at least one text")
        inputs = self.processor(
            text=texts,
            padding="max_length",
            truncation=True,
            return_tensors="pt",
        )
        inputs = {key: value.to(self.device) for key, value in inputs.items()}
        with self.torch.inference_mode():
            features = self.model.get_text_features(
                input_ids=inputs["input_ids"],
                normalize=True,
            )
        return self.torch.nn.functional.normalize(features.float(), dim=-1).cpu().numpy()
