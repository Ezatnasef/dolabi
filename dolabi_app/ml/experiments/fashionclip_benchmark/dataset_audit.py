from __future__ import annotations

import hashlib
import json
import random
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageOps

from config import DEFAULT_QUERY_FRACTION, DEFAULT_SEED, IMAGE_EXTENSIONS, LABELS


def _sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _difference_hash(path: Path) -> int:
    with Image.open(path) as source:
        image = ImageOps.grayscale(source).resize((9, 8), Image.Resampling.LANCZOS)
        pixels = np.asarray(image, dtype=np.int16)
    bits = pixels[:, 1:] > pixels[:, :-1]
    value = 0
    for bit in bits.flat:
        value = (value << 1) | int(bit)
    return value


class _UnionFind:
    def __init__(self, size: int) -> None:
        self.parent = list(range(size))
        self.rank = [0] * size

    def find(self, value: int) -> int:
        while self.parent[value] != value:
            self.parent[value] = self.parent[self.parent[value]]
            value = self.parent[value]
        return value

    def union(self, left: int, right: int) -> None:
        root_left = self.find(left)
        root_right = self.find(right)
        if root_left == root_right:
            return
        if self.rank[root_left] < self.rank[root_right]:
            root_left, root_right = root_right, root_left
        self.parent[root_right] = root_left
        if self.rank[root_left] == self.rank[root_right]:
            self.rank[root_left] += 1


def audit_dataset(
    dataset_root: Path,
    *,
    seed: int = DEFAULT_SEED,
    query_fraction: float = DEFAULT_QUERY_FRACTION,
    phash_distance: int = 4,
) -> dict[str, Any]:
    """Audit the training partition and create duplicate-safe query/gallery groups."""
    root = dataset_root.resolve()
    if not root.is_dir():
        raise FileNotFoundError(f"Dataset directory does not exist: {root}")
    if not 0.0 < query_fraction < 1.0:
        raise ValueError("query_fraction must be between 0 and 1")
    if phash_distance < 0:
        raise ValueError("phash_distance must be non-negative")

    valid: list[dict[str, Any]] = []
    invalid: list[dict[str, str]] = []
    observed_counts: dict[str, int] = {}
    for label in LABELS:
        class_dir = root / label
        if not class_dir.is_dir():
            raise FileNotFoundError(f"Missing class directory: {class_dir}")
        files = sorted(
            path for path in class_dir.iterdir()
            if path.is_file() and path.suffix.lower() in IMAGE_EXTENSIONS
        )
        observed_counts[label] = len(files)
        for path in files:
            try:
                with Image.open(path) as image:
                    image.verify()
                sha = _sha256(path)
                dhash = _difference_hash(path)
            except (OSError, ValueError, Image.DecompressionBombError) as error:
                invalid.append({"path": path.relative_to(root).as_posix(), "error": str(error)})
                continue
            valid.append({
                "id": path.relative_to(root).as_posix(),
                "path": str(path),
                "label": label,
                "sha256": sha,
                "dhash": dhash,
            })

    if len(valid) < len(LABELS) * 2:
        raise ValueError("Too few valid images to create a query/gallery evaluation split")

    groups = _UnionFind(len(valid))
    exact_first: dict[str, int] = {}
    for index, record in enumerate(valid):
        previous = exact_first.get(record["sha256"])
        if previous is None:
            exact_first[record["sha256"]] = index
        else:
            groups.union(index, previous)

    exact_group_roots = {groups.find(index) for index in range(len(valid))}
    representatives: dict[int, int] = {}
    for index in range(len(valid)):
        representatives.setdefault(groups.find(index), index)
    exact_representative_indices = sorted(representatives.values())

    near_duplicate_links = 0
    for offset, left in enumerate(exact_representative_indices):
        left_hash = valid[left]["dhash"]
        for right in exact_representative_indices[offset + 1:]:
            if (left_hash ^ valid[right]["dhash"]).bit_count() <= phash_distance:
                if groups.find(left) != groups.find(right):
                    near_duplicate_links += 1
                    groups.union(left, right)

    components: dict[int, list[int]] = {}
    for index in range(len(valid)):
        components.setdefault(groups.find(index), []).append(index)

    excluded_cross_label_groups = 0
    excluded_cross_label_images = 0
    exact_duplicate_count = 0
    near_duplicate_count = 0
    representatives_by_label: dict[str, list[dict[str, Any]]] = {label: [] for label in LABELS}
    for indices in components.values():
        labels_in_group = {valid[index]["label"] for index in indices}
        if len(labels_in_group) != 1:
            excluded_cross_label_groups += 1
            excluded_cross_label_images += len(indices)
            continue
        indices = sorted(indices, key=lambda index: valid[index]["id"])
        exact_hashes = {valid[index]["sha256"] for index in indices}
        if len(indices) > 1:
            if len(exact_hashes) == 1:
                exact_duplicate_count += len(indices) - 1
            else:
                near_duplicate_count += len(indices) - 1
        representative = dict(valid[indices[0]])
        representative["duplicate_group"] = hashlib.sha256(
            "|".join(valid[index]["id"] for index in indices).encode("utf-8")
        ).hexdigest()[:16]
        representatives_by_label[representative["label"]].append(representative)

    records: list[dict[str, Any]] = []
    for label_index, label in enumerate(LABELS):
        candidates = sorted(representatives_by_label[label], key=lambda record: record["id"])
        if len(candidates) < 2:
            raise ValueError(f"Not enough distinct, non-ambiguous images for {label}")
        rng = random.Random(seed + label_index)
        shuffled = candidates.copy()
        rng.shuffle(shuffled)
        query_count = min(
            len(shuffled) - 1,
            max(1, round(len(shuffled) * query_fraction)),
        )
        query_groups = {record["duplicate_group"] for record in shuffled[:query_count]}
        for record in candidates:
            record["partition"] = (
                "query" if record["duplicate_group"] in query_groups else "gallery"
            )
            records.append(record)

    query_groups = {
        record["duplicate_group"] for record in records if record["partition"] == "query"
    }
    gallery_groups = {
        record["duplicate_group"] for record in records if record["partition"] == "gallery"
    }
    if query_groups & gallery_groups:
        raise RuntimeError("Duplicate group leakage detected across query and gallery")

    return {
        "root": str(root),
        "labels": list(LABELS),
        "seed": seed,
        "query_fraction": query_fraction,
        "phash_distance_threshold": phash_distance,
        "source_partition": "classifier_candidates/dataset_split/train only",
        "observed_counts": observed_counts,
        "valid_images": len(valid),
        "invalid_images": invalid,
        "exact_duplicates_removed": exact_duplicate_count,
        "near_duplicates_removed": near_duplicate_count,
        "cross_label_duplicate_groups_excluded": excluded_cross_label_groups,
        "cross_label_images_excluded": excluded_cross_label_images,
        "unique_images_after_duplicate_audit": len(records),
        "class_counts": {
            label: {
                "total": len(representatives_by_label[label]),
                "query": sum(
                    record["partition"] == "query" for record in records if record["label"] == label
                ),
                "gallery": sum(
                    record["partition"] == "gallery" for record in records if record["label"] == label
                ),
            }
            for label in LABELS
        },
        "query_group_count": len(query_groups),
        "gallery_group_count": len(gallery_groups),
        "duplicate_group_leakage": False,
        "records": records,
        "dataset_fingerprint": hashlib.sha256(
            json.dumps(
                [(record["id"], record["sha256"], record["partition"]) for record in records],
                sort_keys=True,
            ).encode("utf-8")
        ).hexdigest(),
    }
