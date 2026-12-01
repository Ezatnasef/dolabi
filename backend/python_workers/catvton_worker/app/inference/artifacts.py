from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path

from app.errors import ErrorCode, WorkerError

SPACE_REVISION = "24a6952918a8c6168b89ae32ad61e7e447e3987b"
MODEL_REVISION = "2969fcf85fe62f2036605716f0b56f0b81d01d79"
BASE_REVISION = "8a4288a76071f7280aedbdb3253bdb9e9d5d84bb"
VAE_REVISION = "c01e0282cf0708e7fdecf07fb5f9089f5bc61c79"
DETECTRON2_REVISION = "247691a1c292654867deb35cabb27f18d75a1363"


class ModelArtifacts:
    def __init__(self, cache_dir: Path) -> None:
        self.cache_dir = cache_dir
        self.cache_dir.mkdir(parents=True, exist_ok=True)

    def download_and_verify(self) -> dict[str, Path]:
        os.environ["USE_TF"] = "0"
        os.environ["USE_FLAX"] = "0"
        from huggingface_hub import snapshot_download

        cache = str(self.cache_dir / "hub")
        try:
            space = Path(snapshot_download(
                repo_id="zhengchong/CatVTON",
                repo_type="space",
                revision=SPACE_REVISION,
                allow_patterns=["utils.py", "model/**", "densepose/**", "resource/img/NSFW.jpg"],
                cache_dir=cache,
            ))
            model = Path(snapshot_download(
                repo_id="zhengchong/CatVTON",
                revision=MODEL_REVISION,
                allow_patterns=["mix-48k-1024/attention/**", "DensePose/**", "SCHP/**"],
                cache_dir=cache,
            ))
            base = Path(snapshot_download(
                repo_id="stable-diffusion-v1-5/stable-diffusion-inpainting",
                revision=BASE_REVISION,
                allow_patterns=[
                    "scheduler/scheduler_config.json",
                    "unet/config.json",
                    "unet/diffusion_pytorch_model.bin",
                    "safety_checker/config.json",
                    "safety_checker/pytorch_model.bin",
                    "feature_extractor/preprocessor_config.json",
                ],
                cache_dir=cache,
            ))
            vae = Path(snapshot_download(
                repo_id="stabilityai/sd-vae-ft-mse",
                revision=VAE_REVISION,
                allow_patterns=["config.json", "diffusion_pytorch_model.safetensors"],
                cache_dir=cache,
            ))
        except Exception as error:
            raise WorkerError(ErrorCode.MODEL_LOAD_FAILED, "The CatVTON model artifacts could not be loaded.") from error

        artifacts = {"space": space, "model": model, "base": base, "vae": vae}
        required = (
            space / "model/pipeline.py",
            space / "model/cloth_masker.py",
            space / "utils.py",
            model / "mix-48k-1024/attention/model.safetensors",
            model / "DensePose",
            model / "SCHP",
            base / "unet/diffusion_pytorch_model.bin",
            base / "safety_checker/pytorch_model.bin",
            vae / "diffusion_pytorch_model.safetensors",
        )
        if any(not item.exists() for item in required):
            raise WorkerError(ErrorCode.MODEL_LOAD_FAILED, "A pinned CatVTON artifact is missing.")
        self._verify_hash_manifest(artifacts)
        return artifacts

    def _verify_hash_manifest(self, artifacts: dict[str, Path]) -> None:
        manifest_path = self.cache_dir / "artifact-sha256.json"
        hashes = {
            f"{name}/{path.relative_to(root).as_posix()}": _sha256(path)
            for name, root in artifacts.items()
            for path in root.rglob("*")
            if path.is_file()
        }
        pins = {
            "space": SPACE_REVISION,
            "model": MODEL_REVISION,
            "base": BASE_REVISION,
            "vae": VAE_REVISION,
            "detectron2": DETECTRON2_REVISION,
        }
        current = {"revisions": pins, "sha256": hashes}
        if manifest_path.exists():
            try:
                previous = json.loads(manifest_path.read_text(encoding="utf-8"))
            except (OSError, json.JSONDecodeError) as error:
                raise WorkerError(ErrorCode.MODEL_LOAD_FAILED, "The cached artifact manifest is invalid.") from error
            if previous != current:
                raise WorkerError(ErrorCode.MODEL_LOAD_FAILED, "A cached model artifact failed revision or hash verification.")
            return
        temporary = manifest_path.with_suffix(".tmp")
        temporary.write_text(json.dumps(current, sort_keys=True, indent=2), encoding="utf-8")
        temporary.replace(manifest_path)


def _sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()
