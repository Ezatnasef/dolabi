from __future__ import annotations

import gc
import io
import shutil
import sys
import time
from pathlib import Path
from typing import Any

from PIL import Image

from app.errors import ErrorCode, WorkerError
from app.inference.artifacts import ModelArtifacts
from app.inference.output import validate_png
from app.inference.preprocessing import (
    TARGET_SIZE,
    decode_image,
    prepare_garment,
    prepare_mask,
    prepare_person,
)


class CatVtonRuntime:
    def __init__(self, cache_dir: Path, *, max_image_bytes: int, max_image_pixels: int) -> None:
        self.artifacts_manager = ModelArtifacts(cache_dir)
        self.max_image_bytes = max_image_bytes
        self.max_image_pixels = max_image_pixels
        self.artifacts: dict[str, Path] | None = None
        self.source_dir: Path | None = None
        self.pipeline: Any | None = None
        self.torch: Any | None = None
        self.device: Any | None = None
        self.ready = False

    def initialize(self) -> None:
        try:
            import torch

            if not torch.cuda.is_available():
                raise WorkerError(ErrorCode.GPU_UNAVAILABLE, "The GPU inference service is not available.")
            if torch.cuda.get_device_capability(0) != (7, 5):
                raise WorkerError(ErrorCode.GPU_UNAVAILABLE, "The configured worker requires a Tesla T4-class GPU.")
            self.torch = torch
            self.device = torch.device("cuda:0")
            self.artifacts = self.artifacts_manager.download_and_verify()
            self.source_dir = self._prepare_source(self.artifacts["space"])
            from model.cloth_masker import AutoMasker

            masker = AutoMasker(
                densepose_ckpt=str(self.artifacts["model"] / "DensePose"),
                schp_ckpt=str(self.artifacts["model"] / "SCHP"),
                device=str(self.device),
            )
            del masker
            gc.collect()
            torch.cuda.empty_cache()
            self._load_pipeline()
            self.ready = True
        except WorkerError:
            raise
        except Exception as error:
            raise WorkerError(ErrorCode.MODEL_LOAD_FAILED, "The CatVTON runtime could not be initialized.") from error

    def infer(self, person_bytes: bytes, person_mime: str, garment_bytes: bytes, garment_mime: str) -> tuple[bytes, dict[str, float]]:
        if not self.ready or self.artifacts is None or self.torch is None or self.device is None:
            raise WorkerError(ErrorCode.MODEL_LOAD_FAILED, "The CatVTON runtime is not ready.")
        torch = self.torch
        person = prepare_person(decode_image(
            person_bytes, person_mime, max_bytes=self.max_image_bytes, max_pixels=self.max_image_pixels
        ).image)
        garment = prepare_garment(decode_image(
            garment_bytes, garment_mime, max_bytes=self.max_image_bytes, max_pixels=self.max_image_pixels
        ).image)

        timings: dict[str, float] = {}
        mask_started = time.perf_counter()
        if self.pipeline is not None:
            self.pipeline.to("cpu")
            gc.collect()
            torch.cuda.empty_cache()
        try:
            from model.cloth_masker import AutoMasker

            masker = AutoMasker(
                densepose_ckpt=str(self.artifacts["model"] / "DensePose"),
                schp_ckpt=str(self.artifacts["model"] / "SCHP"),
                device=str(self.device),
            )
            mask = prepare_mask(masker(person, mask_type="upper")["mask"])
        except WorkerError:
            raise
        except Exception as error:
            raise WorkerError(ErrorCode.MODEL_LOAD_FAILED, "Automatic upper-body mask generation failed.") from error
        finally:
            if "masker" in locals():
                del masker
            gc.collect()
            torch.cuda.empty_cache()
        timings["mask_seconds"] = time.perf_counter() - mask_started

        if self.pipeline is None:
            self._load_pipeline()
        else:
            self.pipeline.to(device=self.device, dtype=torch.float16)

        torch.manual_seed(2026)
        generator = torch.Generator(device=self.device).manual_seed(2026)
        torch.cuda.reset_peak_memory_stats(self.device)
        inference_started = time.perf_counter()
        try:
            with torch.inference_mode():
                result = self.pipeline(
                    image=person,
                    condition_image=garment,
                    mask=mask,
                    num_inference_steps=50,
                    guidance_scale=2.5,
                    height=TARGET_SIZE[1],
                    width=TARGET_SIZE[0],
                    generator=generator,
                )[0]
            torch.cuda.synchronize(self.device)
        except torch.cuda.OutOfMemoryError as error:
            gc.collect()
            torch.cuda.empty_cache()
            raise WorkerError(ErrorCode.CUDA_OUT_OF_MEMORY, "The GPU could not process this image.") from error
        except Exception as error:
            raise WorkerError(ErrorCode.MODEL_LOAD_FAILED, "CatVTON inference failed.") from error
        timings["inference_seconds"] = time.perf_counter() - inference_started
        timings["gpu_allocated_gib"] = torch.cuda.max_memory_allocated(self.device) / 1024**3
        timings["gpu_reserved_gib"] = torch.cuda.max_memory_reserved(self.device) / 1024**3

        if not isinstance(result, Image.Image) or result.size != TARGET_SIZE:
            raise WorkerError(ErrorCode.INVALID_IMAGE, "CatVTON returned an invalid image.")
        output = io.BytesIO()
        result.save(output, format="PNG")
        png = output.getvalue()
        validate_png(png)
        return png, timings

    def _prepare_source(self, space_dir: Path) -> Path:
        source_dir = self.artifacts_manager.cache_dir / "source"
        source_dir.mkdir(parents=True, exist_ok=True)
        for child in ("model", "densepose"):
            source = space_dir / child
            destination = source_dir / child
            if destination.exists():
                shutil.rmtree(destination)
            shutil.copytree(source, destination, ignore=shutil.ignore_patterns("__pycache__", "*.pyc"))
        shutil.copy2(space_dir / "utils.py", source_dir / "utils.py")
        pipeline_file = source_dir / "model/pipeline.py"
        source = pipeline_file.read_text(encoding="utf-8")
        old = 'AutoencoderKL.from_pretrained("stabilityai/sd-vae-ft-mse").to(device, dtype=weight_dtype)'
        new = f'AutoencoderKL.from_pretrained(r"{self.artifacts["vae"]}").to(device, dtype=weight_dtype)'
        if source.count(old) != 1:
            raise WorkerError(ErrorCode.MODEL_LOAD_FAILED, "The pinned CatVTON source no longer matches the expected VAE loader.")
        pipeline_file.write_text(source.replace(old, new, 1), encoding="utf-8")
        if str(source_dir) not in sys.path:
            sys.path.insert(0, str(source_dir))
        return source_dir

    def _load_pipeline(self) -> None:
        assert self.artifacts is not None
        try:
            from model.pipeline import CatVTONPipeline

            self.pipeline = CatVTONPipeline(
                base_ckpt=str(self.artifacts["base"]),
                attn_ckpt=str(self.artifacts["model"]),
                attn_ckpt_version="mix",
                weight_dtype=self.torch.float16,
                use_tf32=False,
                device=str(self.device),
            )
        except Exception as error:
            raise WorkerError(ErrorCode.MODEL_LOAD_FAILED, "The CatVTON pipeline could not be loaded.") from error
