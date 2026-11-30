"""Build a leakage-safe, human-annotation candidate set from licensed images.

No compatibility labels are inferred here. Every generated judgment field is
blank and must be completed by independent human reviewers.
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import random
from pathlib import Path
from typing import Any


SEED = 20261106
SPLIT_BUCKETS = (("train", 70), ("validation", 15), ("test", 15))
OCCASIONS = ("casual", "university", "work", "business", "wedding", "party", "sports", "travel")
WEATHER = ("hot", "mild", "cold", "rainy")
EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}


def _digest(path: Path) -> str:
    hasher = hashlib.sha256()
    with path.open("rb") as file:
        for chunk in iter(lambda: file.read(1024 * 1024), b""):
            hasher.update(chunk)
    return hasher.hexdigest()


def _split(digest: str, seed: int) -> str:
    number = int(hashlib.sha256(f"{seed}:{digest}".encode()).hexdigest()[:8], 16) % 100
    for name, upper in SPLIT_BUCKETS:
        if number < upper:
            return name
        number -= upper
    return "test"


def _scan_images(dataset_root: Path, seed: int) -> list[dict[str, Any]]:
    by_digest: dict[str, dict[str, Any]] = {}
    for path in sorted(dataset_root.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in EXTENSIONS:
            continue
        category = path.parent.name.lower()
        if category not in {"tops", "bottoms", "dresses", "outerwear", "shoes", "accessories"}:
            continue
        digest = _digest(path)
        item = by_digest.setdefault(
            digest,
            {
                "id": digest[:16],
                "sha256": digest,
                "path": path.relative_to(dataset_root.parent).as_posix(),
                "category": category,
                "split": _split(digest, seed),
                "source_split": path.parent.parent.name,
            },
        )
        if item["category"] != category:
            raise ValueError(f"Exact duplicate has conflicting class folders: {path}")
    return sorted(by_digest.values(), key=lambda item: item["id"])


def _sample_pairs(items: list[dict[str, Any]], seed: int, per_type: int) -> list[dict[str, Any]]:
    randomizer = random.Random(seed)
    results: list[dict[str, Any]] = []
    for split_name, _ in SPLIT_BUCKETS:
        split_items = [item for item in items if item["split"] == split_name]
        tops = [item for item in split_items if item["category"] == "tops"]
        bottoms = [item for item in split_items if item["category"] == "bottoms"]
        shoes = [item for item in split_items if item["category"] == "shoes"]
        base_outfits: list[tuple[dict[str, Any], ...]] = [
            (top, bottom) for top in tops for bottom in bottoms
        ] + [(dress,) for dress in split_items if dress["category"] == "dresses"]
        candidates: list[tuple[str, tuple[dict[str, Any], ...], tuple[dict[str, Any], ...]]] = []
        candidates.extend(
            ("top_bottom", (top,), (bottom,))
            for top in tops
            for bottom in bottoms
        )
        candidates.extend(
            ("shoes_outfit", (shoe,), outfit)
            for shoe in shoes
            for outfit in base_outfits
            if shoe["id"] not in {piece["id"] for piece in outfit}
        )
        for kind in ("top_bottom", "shoes_outfit"):
            bucket = [candidate for candidate in candidates if candidate[0] == kind]
            randomizer.shuffle(bucket)
            if len(bucket) < per_type:
                raise ValueError(
                    f"Not enough {kind} pairs in {split_name}: "
                    f"{len(bucket)} available, {per_type} requested"
                )
            for index, (candidate_kind, left, right) in enumerate(bucket[:per_type]):
                pair_id = f"{split_name}-{candidate_kind}-{index:04d}"
                context_index = (index + (0 if candidate_kind == "top_bottom" else 7)) % (
                    len(OCCASIONS) * len(WEATHER)
                )
                occasion = OCCASIONS[context_index % len(OCCASIONS)]
                weather = WEATHER[(context_index // len(OCCASIONS)) % len(WEATHER)]
                results.append(
                    {
                        "pair_id": pair_id,
                        "query_id": f"{split_name}:{candidate_kind}:{occasion}:{weather}",
                        "split": split_name,
                        "kind": candidate_kind,
                        "left_ids": [piece["id"] for piece in left],
                        "right_ids": [piece["id"] for piece in right],
                        "left_paths": [piece["path"] for piece in left],
                        "right_paths": [piece["path"] for piece in right],
                        "left_categories": [piece["category"] for piece in left],
                        "right_categories": [piece["category"] for piece in right],
                        "occasion_context": occasion,
                        "weather_context": weather,
                        "relevance_0_to_3": None,
                        "compatible": None,
                        "color_harmony_1_to_5": None,
                        "style_consistency_1_to_5": None,
                        "occasion_suitability_1_to_5": None,
                        "seasonal_suitability_1_to_5": None,
                        "review_status": "unreviewed",
                    }
                )
    return results


def build_dataset(dataset_root: Path, output_dir: Path, seed: int = SEED, per_type: int = 100) -> dict[str, Any]:
    items = _scan_images(dataset_root, seed)
    if not items:
        raise ValueError(f"No supported class images found under {dataset_root}")
    splits = {name: {item["id"] for item in items if item["split"] == name} for name, _ in SPLIT_BUCKETS}
    for pair_split in ("train", "validation", "test"):
        if not splits[pair_split]:
            raise ValueError(f"Image-level split {pair_split} is empty")
    pairs = _sample_pairs(items, seed, per_type)
    output_dir.mkdir(parents=True, exist_ok=True)
    (output_dir / "items.json").write_text(json.dumps(items, indent=2) + "\n", encoding="utf-8")
    (output_dir / "compatibility-candidates.json").write_text(
        json.dumps(
            {
                "schema_version": 1,
                "seed": seed,
                "dataset_root": str(dataset_root),
                "license": "clothing-dataset-small; CC0 per ml/DATASET.md; confirm source file provenance before distribution",
                "labels_are_human_review_required": True,
                "images": items,
                "pairs": pairs,
            },
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    annotation_fields = [
        "pair_id", "query_id", "candidate_id", "split", "kind", "left_ids", "right_ids", "left_paths",
        "right_paths", "occasion_context", "weather_context",
        "reviewer_1_id", "reviewer_1_compatible", "reviewer_1_relevance_0_to_3",
        "reviewer_1_color_harmony_1_to_5", "reviewer_1_style_consistency_1_to_5",
        "reviewer_1_occasion_suitability_1_to_5", "reviewer_1_seasonal_suitability_1_to_5",
        "reviewer_1_rationale", "reviewer_2_id", "reviewer_2_compatible",
        "reviewer_2_relevance_0_to_3", "reviewer_2_color_harmony_1_to_5",
        "reviewer_2_style_consistency_1_to_5", "reviewer_2_occasion_suitability_1_to_5",
        "reviewer_2_seasonal_suitability_1_to_5", "reviewer_2_rationale",
        "adjudicated_compatible", "adjudicated_relevance_0_to_3",
        "adjudicated_color_harmony_1_to_5", "adjudicated_style_consistency_1_to_5",
        "adjudicated_occasion_suitability_1_to_5", "adjudicated_seasonal_suitability_1_to_5",
        "adjudicator_id", "adjudication_notes", "human_relevance", "human_compatible",
    ]
    with (output_dir / "human-annotations.csv").open("w", newline="", encoding="utf-8-sig") as file:
        writer = csv.DictWriter(file, fieldnames=annotation_fields)
        writer.writeheader()
        for pair in pairs:
            writer.writerow(
                {
                    field: json.dumps(pair[field]) if field in {
                        "left_ids", "right_ids", "left_paths", "right_paths"
                    } else pair["pair_id"] if field == "candidate_id"
                    else pair.get(field, "")
                    for field in annotation_fields
                }
            )
    return {
        "seed": seed,
        "images": len(items),
        "image_splits": {name: len(values) for name, values in splits.items()},
        "pairs": len(pairs),
        "pair_splits": {
            name: sum(pair["split"] == name for pair in pairs)
            for name, _ in SPLIT_BUCKETS
        },
        "pair_types": {
            kind: sum(pair["kind"] == kind for pair in pairs)
            for kind in ("top_bottom", "shoes_outfit")
        },
        "human_labels_present": False,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dataset-root", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, default=Path("benchmark-data"))
    parser.add_argument("--seed", type=int, default=SEED)
    parser.add_argument("--pairs-per-type-split", type=int, default=100)
    args = parser.parse_args()
    result = build_dataset(args.dataset_root, args.output_dir, args.seed, args.pairs_per_type_split)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
