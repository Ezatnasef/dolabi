from __future__ import annotations

import hashlib
import json
import os
import tempfile
import time
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image


def cache_key(records: list[dict[str, Any]], model_id: str, revision: str) -> str:
    payload = {
        "model_id": model_id,
        "revision": revision,
        "records": [(r["id"], r["sha256"], r["label"], r["partition"]) for r in records],
        "preprocessing": "pinned_huggingface_processor_rgb_224",
    }
    return hashlib.sha256(json.dumps(payload, sort_keys=True).encode("utf-8")).hexdigest()


def _read_cache(path: Path, expected_key: str) -> tuple[np.ndarray, list[str], dict[str, Any]]:
    metadata_path = path.with_suffix(".json")
    if not metadata_path.is_file():
        raise ValueError(f"Embedding cache has no metadata file: {metadata_path}")
    metadata = json.loads(metadata_path.read_text(encoding="utf-8"))
    if metadata.get("cache_key") != expected_key:
        raise ValueError(f"Embedding cache key mismatch: {path}")
    with np.load(path, allow_pickle=False) as archive:
        embeddings = np.asarray(archive["embeddings"], dtype=np.float32)
        record_ids = archive["record_ids"].astype(str).tolist()
    if len(record_ids) != len(embeddings) or embeddings.ndim != 2:
        raise ValueError(f"Invalid embedding cache shape: {path}")
    return embeddings, record_ids, metadata


def _write_cache(
    path: Path,
    expected_key: str,
    record_ids: list[str],
    embeddings: np.ndarray,
    metadata: dict[str, Any],
) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists() or path.with_suffix(".json").exists():
        raise FileExistsError(f"Refusing to overwrite an existing embedding cache: {path}")
    file_descriptor, temporary_name = tempfile.mkstemp(prefix="fashionclip-", suffix=".npz", dir=path.parent)
    os.close(file_descriptor)
    temporary_path = Path(temporary_name)
    metadata_path = path.with_suffix(".json")
    try:
        with temporary_path.open("wb") as stream:
            np.savez_compressed(
                stream,
                record_ids=np.asarray(record_ids, dtype=str),
                embeddings=np.asarray(embeddings, dtype=np.float32),
            )
        temporary_metadata = temporary_path.with_suffix(".json")
        temporary_metadata.write_text(
            json.dumps({**metadata, "cache_key": expected_key}, indent=2) + "\n",
            encoding="utf-8",
        )
        os.link(temporary_path, path)
        os.link(temporary_metadata, metadata_path)
        temporary_path.unlink()
        temporary_metadata.unlink()
    except Exception:
        temporary_path.unlink(missing_ok=True)
        temporary_path.with_suffix(".json").unlink(missing_ok=True)
        raise


def generate_or_load_embeddings(
    encoder: Any,
    records: list[dict[str, Any]],
    cache_dir: Path,
    *,
    model_id: str,
    revision: str,
    batch_size: int,
) -> tuple[list[dict[str, Any]], np.ndarray, dict[str, Any]]:
    if batch_size < 1:
        raise ValueError("batch_size must be positive")
    key = cache_key(records, model_id, revision)
    cache_path = cache_dir / f"embeddings-{key}.npz"
    if cache_path.exists():
        embeddings, record_ids, metadata = _read_cache(cache_path, key)
        expected_ids = [record["id"] for record in records]
        if record_ids != expected_ids:
            raise ValueError("Embedding cache record order does not match the current dataset")
        return records, embeddings, {**metadata, "cache_hit": True, "cache_path": str(cache_path)}
    if cache_path.with_suffix(".json").exists():
        raise ValueError(f"Cache metadata exists without embeddings: {cache_path}")

    started = time.perf_counter()
    successful_records: list[dict[str, Any]] = []
    vectors: list[np.ndarray] = []
    invalid_images: list[dict[str, str]] = []
    per_image_batch_latency_ms: list[float] = []
    for start in range(0, len(records), batch_size):
        batch_records = records[start:start + batch_size]
        images: list[Any] = []
        valid_records: list[dict[str, Any]] = []
        for record in batch_records:
            try:
                with Image.open(record["path"]) as source:
                    images.append(source.convert("RGB").copy())
                valid_records.append(record)
            except (OSError, ValueError, Image.DecompressionBombError) as error:
                invalid_images.append({"id": record["id"], "error": str(error)})
        if not images:
            continue
        batch_started = time.perf_counter()
        batch_vectors = np.asarray(encoder.encode_images(images), dtype=np.float32)
        elapsed_ms_per_image = (time.perf_counter() - batch_started) * 1000 / len(images)
        per_image_batch_latency_ms.extend([elapsed_ms_per_image] * len(images))
        if batch_vectors.ndim != 2 or batch_vectors.shape[0] != len(valid_records):
            raise ValueError(
                f"Model returned invalid image embedding shape {batch_vectors.shape} "
                f"for batch size {len(valid_records)}"
            )
        norms = np.linalg.norm(batch_vectors, axis=1)
        if np.any(~np.isfinite(batch_vectors)) or np.any(norms == 0):
            raise ValueError("Model produced non-finite or zero-length image embeddings")
        batch_vectors = batch_vectors / norms[:, None]
        successful_records.extend(valid_records)
        vectors.append(batch_vectors)

    if not vectors:
        raise ValueError("No valid images could be embedded")
    embeddings = np.concatenate(vectors, axis=0).astype(np.float32, copy=False)
    generated_seconds = time.perf_counter() - started
    metadata = {
        "model_id": model_id,
        "revision": revision,
        "embedding_dimension": int(embeddings.shape[1]),
        "image_count": len(successful_records),
        "generated_seconds": generated_seconds,
        "throughput_images_per_second": len(successful_records) / generated_seconds if generated_seconds else None,
        "latency_ms_mean": float(np.mean(per_image_batch_latency_ms)),
        "latency_ms_median": float(np.median(per_image_batch_latency_ms)),
        "latency_ms_p95": float(np.percentile(per_image_batch_latency_ms, 95)),
        "embedding_storage_bytes": int(embeddings.nbytes),
        "invalid_images": invalid_images,
        "cache_hit": False,
        "cache_path": str(cache_path),
    }
    _write_cache(
        cache_path,
        key,
        [record["id"] for record in successful_records],
        embeddings,
        metadata,
    )
    return successful_records, embeddings, metadata

