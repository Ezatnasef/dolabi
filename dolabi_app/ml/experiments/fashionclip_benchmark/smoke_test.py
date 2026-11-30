from __future__ import annotations

import argparse
import json
import logging
import math
import platform
import sys
import time
import traceback
import warnings
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

from config import DEFAULT_DATASET_ROOT, MODEL_ID, MODEL_REVISION, MODEL_SNAPSHOT_DIR, REPORTS_DIR
from model_loader import REQUIRED_SNAPSHOT_FILES, load_encoder


class _WarningCollector(logging.Handler):
    def __init__(self) -> None:
        super().__init__(logging.WARNING)
        self.messages: list[str] = []

    def emit(self, record: logging.LogRecord) -> None:
        self.messages.append(f"{record.name}: {record.getMessage()}")


def _write_report(report: dict[str, Any], json_path: Path, markdown_path: Path) -> None:
    json_path.parent.mkdir(parents=True, exist_ok=True)
    with json_path.open("x", encoding="utf-8") as stream:
        json.dump(report, stream, indent=2, ensure_ascii=False)
        stream.write("\n")
    markdown_path.parent.mkdir(parents=True, exist_ok=True)
    with markdown_path.open("x", encoding="utf-8") as stream:
        stream.write(_markdown(report))


def _markdown(report: dict[str, Any]) -> str:
    result = report["result"]
    model = report["model"]
    return f"""# FashionCLIP Local Smoke Test

## Result

- Status: **{report['status']}**
- Checkpoint loaded locally: {model.get('loaded', False)}
- Full benchmark run: **No** (smoke test only)
- Network download attempted: **No** (`local_files_only=True`, Hugging Face offline mode)

## Snapshot verification

- Model: `{model.get('id', MODEL_ID)}`
- Revision: `{model.get('revision', MODEL_REVISION)}`
- Snapshot directory: `{model.get('snapshot_dir', MODEL_SNAPSHOT_DIR)}`
- Required files: {len(model.get('required_files', []))} checked; missing: {model.get('missing_files', [])}
- Checkpoint size: {model.get('checkpoint_bytes', 'Not available')} bytes
- Checkpoint SHA-256: `{model.get('checkpoint_sha256', 'Not available')}`
- No checkpoint copy was made.

## Loading and architecture

- Custom config class: `{model.get('config_class', 'Not loaded')}`
- Custom model class: `{model.get('model_class', 'Not loaded')}`
- OpenCLIP architecture used to initialize the weight-compatible model: `{model.get('open_clip_architecture', 'Not loaded')}`
- Loaded config model type: `{model.get('model_config_type', 'Not loaded')}`
- Device: `{model.get('device', 'Not loaded')}`
- Model load time: {model.get('load_seconds', 'Not measured')} seconds
- Warnings: {report.get('warnings', [])}

## Single-image and single-text embedding checks

- Image: `{result.get('image_path', 'Not available')}`
- Prompt: `{result.get('text', 'Not available')}`
- Image embedding shape: `{result.get('image_embedding_shape', 'Not available')}`
- Text embedding shape: `{result.get('text_embedding_shape', 'Not available')}`
- Finite values: image `{result.get('image_finite', False)}, text {result.get('text_finite', False)}`
- L2 norms: image `{result.get('image_l2_norm', 'Not available')}`, text `{result.get('text_l2_norm', 'Not available')}`
- Image inference: {result.get('image_inference_ms', 'Not measured')} ms
- Text inference: {result.get('text_inference_ms', 'Not measured')} ms
- Cosine similarity: {result.get('cosine_similarity', 'Not available')}
- Similarity finite and within [-1, 1]: {result.get('cosine_valid', False)}

## Failure details

{report.get('failure', 'None')}

All model weights and generated report files remain under `ml/experiments/fashionclip_benchmark/`.
"""


def run(
    *,
    snapshot_dir: Path = MODEL_SNAPSHOT_DIR,
    dataset_root: Path = DEFAULT_DATASET_ROOT,
    device: str = "cpu",
    text: str = "A black casual shirt",
    json_report: Path | None = None,
    markdown_report: Path | None = None,
) -> dict[str, Any]:
    run_stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    json_path = json_report or REPORTS_DIR / f"FASHIONCLIP_SMOKE_TEST_{run_stamp}.json"
    markdown_path = markdown_report or REPORTS_DIR / f"FASHIONCLIP_SMOKE_TEST_{run_stamp}.md"
    required_paths = [snapshot_dir / name for name in REQUIRED_SNAPSHOT_FILES]
    missing = [path.name for path in required_paths if not path.is_file() or path.stat().st_size == 0]
    report: dict[str, Any] = {
        "status": "failed",
        "created_utc": datetime.now(timezone.utc).isoformat(),
        "model": {
            "id": MODEL_ID,
            "revision": MODEL_REVISION,
            "snapshot_dir": str(snapshot_dir.resolve()),
            "required_files": [path.name for path in required_paths],
            "missing_files": missing,
            "loaded": False,
            "checkpoint_bytes": None,
            "checkpoint_sha256": None,
            "weights_downloaded_this_run": False,
            "local_files_only": True,
            "offline_mode": True,
        },
        "environment": {
            "python": sys.version,
            "platform": platform.platform(),
            "numpy": np.__version__,
        },
        "result": {
            "text": text,
            "image_embedding_shape": None,
            "text_embedding_shape": None,
            "image_finite": False,
            "text_finite": False,
            "cosine_valid": False,
        },
        "warnings": [],
        "failure": None,
    }

    warning_collector = _WarningCollector()
    warning_loggers = [
        logging.getLogger("transformers"),
        logging.getLogger("transformers_modules"),
        logging.getLogger("open_clip"),
    ]
    for logger in warning_loggers:
        logger.addHandler(warning_collector)
    try:
        if missing:
            raise FileNotFoundError(
                f"Local snapshot is incomplete: missing or empty files: {', '.join(missing)}"
            )
        if not dataset_root.is_dir():
            raise FileNotFoundError(f"Dataset directory does not exist: {dataset_root}")
        image_paths = sorted(
            path for path in (dataset_root / "tops").iterdir()
            if path.is_file() and path.suffix.lower() in {".jpg", ".jpeg", ".png", ".webp"}
        )
        if not image_paths:
            raise FileNotFoundError(f"No supported smoke-test image in {dataset_root / 'tops'}")
        image_path = image_paths[0]
        with Image.open(image_path) as source:
            image = source.convert("RGB").copy()

        model, model_info = load_encoder(device=device, snapshot_dir=snapshot_dir)
        report["model"].update(model_info)
        report["model"]["loaded"] = True
        image_started = time.perf_counter()
        image_embedding = np.asarray(model.encode_images([image]), dtype=np.float32)
        image_elapsed = (time.perf_counter() - image_started) * 1000
        text_started = time.perf_counter()
        text_embedding = np.asarray(model.encode_texts([text]), dtype=np.float32)
        text_elapsed = (time.perf_counter() - text_started) * 1000

        if image_embedding.ndim != 2 or image_embedding.shape[0] != 1:
            raise ValueError(f"Unexpected image embedding shape: {image_embedding.shape}")
        if text_embedding.ndim != 2 or text_embedding.shape[0] != 1:
            raise ValueError(f"Unexpected text embedding shape: {text_embedding.shape}")
        if image_embedding.shape[1] != text_embedding.shape[1]:
            raise ValueError(
                f"Image/text embedding dimensions differ: {image_embedding.shape[1]} vs "
                f"{text_embedding.shape[1]}"
            )
        image_finite = bool(np.isfinite(image_embedding).all())
        text_finite = bool(np.isfinite(text_embedding).all())
        if not image_finite or not text_finite:
            raise ValueError("An embedding contains non-finite values")
        image_norm = float(np.linalg.norm(image_embedding[0]))
        text_norm = float(np.linalg.norm(text_embedding[0]))
        if not math.isclose(image_norm, 1.0, rel_tol=1e-4, abs_tol=1e-4):
            raise ValueError(f"Image embedding is not normalized: L2 norm={image_norm}")
        if not math.isclose(text_norm, 1.0, rel_tol=1e-4, abs_tol=1e-4):
            raise ValueError(f"Text embedding is not normalized: L2 norm={text_norm}")
        cosine = float(image_embedding[0] @ text_embedding[0])
        cosine_valid = math.isfinite(cosine) and -1.0001 <= cosine <= 1.0001
        if not cosine_valid:
            raise ValueError(f"Cosine similarity is invalid: {cosine}")

        report["status"] = "passed"
        report["result"].update({
            "image_path": str(image_path.resolve()),
            "image_embedding_shape": list(image_embedding.shape),
            "text_embedding_shape": list(text_embedding.shape),
            "image_finite": image_finite,
            "text_finite": text_finite,
            "image_l2_norm": image_norm,
            "text_l2_norm": text_norm,
            "image_inference_ms": image_elapsed,
            "text_inference_ms": text_elapsed,
            "cosine_similarity": cosine,
            "cosine_valid": cosine_valid,
        })
    except Exception as error:
        report["failure"] = {
            "type": type(error).__name__,
            "message": str(error),
            "traceback": traceback.format_exc(),
        }
    finally:
        report["warnings"] = warning_collector.messages
        for logger in warning_loggers:
            logger.removeHandler(warning_collector)
        _write_report(report, json_path, markdown_path)
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description="Offline FashionCLIP checkpoint and embedding smoke test")
    parser.add_argument("--snapshot-dir", type=Path, default=MODEL_SNAPSHOT_DIR)
    parser.add_argument("--dataset-root", type=Path, default=DEFAULT_DATASET_ROOT)
    parser.add_argument("--device", choices=("cpu", "cuda"), default="cpu")
    parser.add_argument("--text", default="A black casual shirt")
    parser.add_argument("--json-report", type=Path)
    parser.add_argument("--markdown-report", type=Path)
    args = parser.parse_args()
    report = run(
        snapshot_dir=args.snapshot_dir,
        dataset_root=args.dataset_root,
        device=args.device,
        text=args.text,
        json_report=args.json_report,
        markdown_report=args.markdown_report,
    )
    print(json.dumps({
        "status": report["status"],
        "model_loaded": report["model"]["loaded"],
        "image_shape": report["result"]["image_embedding_shape"],
        "text_shape": report["result"]["text_embedding_shape"],
        "cosine_similarity": report["result"].get("cosine_similarity"),
        "failure": report["failure"],
    }, indent=2))
    if report["status"] != "passed":
        raise SystemExit(1)


if __name__ == "__main__":
    main()
