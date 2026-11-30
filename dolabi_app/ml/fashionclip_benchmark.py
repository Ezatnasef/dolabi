"""Standalone FashionCLIP evaluation for Dolabi.

This script is intentionally separate from the Flutter runtime. It evaluates
image/text retrieval and human-labelled compatibility pairs. It does not claim
that CLIP similarity is an outfit-compatibility score.

Optional runtime dependencies:
    pip install -r fashionclip-requirements.txt

The benchmark can validate a manifest without downloading a model:
    python fashionclip_benchmark.py --manifest dataset.json --validate-only
"""

from __future__ import annotations

import argparse
import csv
import json
import math
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Iterable

import numpy as np


MODEL_ID = "Marqo/marqo-fashionCLIP"
TOP_K = 3
REQUIRED_IMAGE_FIELDS = {"id", "path"}


@dataclass(frozen=True)
class ImageRecord:
    id: str
    path: Path
    labels: dict[str, list[str]]


@dataclass(frozen=True)
class QueryRecord:
    text: str
    positive_ids: frozenset[str]
    task: str


@dataclass(frozen=True)
class PairRecord:
    left_id: str
    right_id: str
    compatible: bool
    kind: str
    source: str
    split: str


def _strings(value: Any) -> list[str]:
    if value is None:
        return []
    if isinstance(value, str):
        return [value]
    if isinstance(value, list) and all(isinstance(item, str) for item in value):
        return value
    raise ValueError("annotation values must be a string or list of strings")


def load_manifest(path: Path) -> tuple[list[ImageRecord], list[QueryRecord], list[PairRecord]]:
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError("manifest root must be an object")

    image_rows = data.get("images", [])
    query_rows = data.get("queries", [])
    pair_rows = data.get("pairs", [])
    if not isinstance(image_rows, list) or not isinstance(query_rows, list) or not isinstance(pair_rows, list):
        raise ValueError("images, queries, and pairs must be arrays")

    root = path.parent
    images: list[ImageRecord] = []
    ids: set[str] = set()
    for row in image_rows:
        if not isinstance(row, dict) or not REQUIRED_IMAGE_FIELDS <= row.keys():
            raise ValueError(f"each image requires {sorted(REQUIRED_IMAGE_FIELDS)}")
        image_id = row["id"]
        if not isinstance(image_id, str) or image_id in ids:
            raise ValueError(f"image ids must be unique strings: {image_id!r}")
        ids.add(image_id)
        labels = {
            key: _strings(row.get(key))
            for key in ("category", "style", "season", "colors", "patterns", "occasion", "garment_type")
        }
        image_path = Path(row["path"])
        images.append(
            ImageRecord(
                id=image_id,
                path=image_path if image_path.is_absolute() else root / image_path,
                labels=labels,
            )
        )

    queries: list[QueryRecord] = []
    for row in query_rows:
        if not isinstance(row, dict) or not isinstance(row.get("text"), str):
            raise ValueError("each query requires text")
        positives = row.get("positive_ids", [])
        if not isinstance(positives, list) or not all(item in ids for item in positives):
            raise ValueError(f"query has unknown positive_ids: {positives!r}")
        queries.append(
            QueryRecord(
                text=row["text"],
                positive_ids=frozenset(positives),
                task=str(row.get("task", "semantic_search")),
            )
        )

    pairs: list[PairRecord] = []
    for row in pair_rows:
        required = {"left_id", "right_id", "compatible"}
        if not isinstance(row, dict) or not required <= row.keys():
            raise ValueError(f"each pair requires {sorted(required)}")
        if row["left_id"] not in ids or row["right_id"] not in ids:
            raise ValueError(f"pair references an unknown image: {row}")
        pairs.append(
            PairRecord(
                left_id=row["left_id"],
                right_id=row["right_id"],
                compatible=bool(row["compatible"]),
                kind=str(row.get("kind", "unspecified")),
                source=str(row.get("source", "unknown")),
                split=str(row.get("split", "test")),
            )
        )
    return images, queries, pairs


def precision_recall_ndcg(ranked_ids: list[str], positives: frozenset[str], k: int = TOP_K) -> dict[str, float]:
    selected = ranked_ids[:k]
    hits = [1 if item in positives else 0 for item in selected]
    relevant = min(len(positives), k)
    precision = sum(hits) / k if k else 0.0
    recall = sum(hits) / relevant if relevant else 0.0
    dcg = sum(hit / math.log2(index + 2) for index, hit in enumerate(hits))
    ideal = sum(1 / math.log2(index + 2) for index in range(relevant))
    return {
        "precision_at_3": precision,
        "recall_at_3": recall,
        "ndcg_at_3": dcg / ideal if ideal else 0.0,
    }


def aggregate_retrieval(ranked: dict[str, list[str]], queries: Iterable[QueryRecord]) -> dict[str, float | int]:
    rows = [precision_recall_ndcg(ranked[query.text], query.positive_ids) for query in queries if query.text in ranked]
    if not rows:
        return {"queries": 0, "precision_at_3": None, "recall_at_3": None, "ndcg_at_3": None}
    return {
        "queries": len(rows),
        **{key: float(np.mean([row[key] for row in rows])) for key in rows[0]},
    }


def compatibility_accuracy(scores: list[float], labels: list[bool]) -> dict[str, float | int | None]:
    if len(scores) != len(labels) or not scores:
        return {"pairs": 0, "accuracy": None, "threshold": None}
    threshold = float(np.median(scores))
    predicted = [score >= threshold for score in scores]
    accuracy = sum(a == b for a, b in zip(predicted, labels)) / len(labels)
    return {"pairs": len(labels), "accuracy": accuracy, "threshold": threshold}


def _require_model_dependencies() -> tuple[Any, Any, Any]:
    try:
        import torch
        from PIL import Image
        from transformers import AutoModel, AutoProcessor
    except ImportError as error:
        raise RuntimeError(
            "FashionCLIP dependencies are missing; install ml/fashionclip-requirements.txt"
        ) from error
    return torch, Image, (AutoModel, AutoProcessor)


class FashionClipEncoder:
    def __init__(self, model_id: str = MODEL_ID) -> None:
        torch, image_module, loaders = _require_model_dependencies()
        self.torch = torch
        self.Image = image_module
        auto_model, auto_processor = loaders
        self.processor = auto_processor.from_pretrained(model_id)
        self.model = auto_model.from_pretrained(model_id)
        self.model.eval()
        self.model_id = model_id

    def _normalize(self, value: Any) -> Any:
        if hasattr(value, "pooler_output") and value.pooler_output is not None:
            value = value.pooler_output
        elif hasattr(value, "last_hidden_state"):
            value = value.last_hidden_state.mean(dim=1)
        if isinstance(value, tuple):
            value = value[0]
        return self.torch.nn.functional.normalize(value, dim=-1)

    def image_embeddings(self, records: list[ImageRecord]) -> np.ndarray:
        with self.torch.inference_mode():
            inputs = self.processor(
                images=[self.Image.open(record.path).convert("RGB") for record in records],
                return_tensors="pt",
            )
            if hasattr(self.model, "get_image_features"):
                features = self.model.get_image_features(**inputs)
            else:
                features = self.model.vision_model(
                    pixel_values=inputs["pixel_values"]
                )
            return self._normalize(features).cpu().numpy()

    def text_embeddings(self, texts: list[str]) -> np.ndarray:
        with self.torch.inference_mode():
            inputs = self.processor(text=texts, return_tensors="pt", padding=True)
            if hasattr(self.model, "get_text_features"):
                features = self.model.get_text_features(**inputs)
            else:
                features = self.model.text_model(
                    input_ids=inputs["input_ids"],
                    attention_mask=inputs.get("attention_mask"),
                )
            return self._normalize(features).cpu().numpy()


def _ranked(query_vectors: np.ndarray, image_vectors: np.ndarray, ids: list[str]) -> list[list[str]]:
    return [[ids[index] for index in np.argsort(-(query @ image_vectors.T))] for query in query_vectors]


def _compatibility_pairs(
    pairs: list[PairRecord],
    records: dict[str, ImageRecord],
    embeddings: dict[str, np.ndarray],
) -> dict[str, Any]:
    evaluated = [pair for pair in pairs if pair.source == "human" and pair.split == "test"]
    scores = [
        float(np.dot(embeddings[pair.left_id], embeddings[pair.right_id]))
        for pair in evaluated
    ]
    return {
        "by_kind": {
            kind: compatibility_accuracy(
                [score for score, pair in zip(scores, evaluated) if pair.kind == kind],
                [pair.compatible for pair in evaluated if pair.kind == kind],
            )
            for kind in sorted({pair.kind for pair in evaluated})
        },
        "overall": compatibility_accuracy(scores, [pair.compatible for pair in evaluated]),
        "warning": "Similarity is not compatibility; labels are human-rated test pairs.",
    }


def run_benchmark(
    manifest_path: Path,
    output_path: Path,
    model_id: str = MODEL_ID,
    baseline_path: Path | None = None,
) -> dict[str, Any]:
    records, queries, pairs = load_manifest(manifest_path)
    for record in records:
        if not record.path.is_file():
            raise FileNotFoundError(record.path)
    encoder = FashionClipEncoder(model_id)
    start = time.perf_counter()
    image_vectors = encoder.image_embeddings(records)
    image_latency = (time.perf_counter() - start) / max(len(records), 1)
    text_vectors = encoder.text_embeddings([query.text for query in queries])
    ids = [record.id for record in records]
    ranked_lists = _ranked(text_vectors, image_vectors, ids)
    ranked = {query.text: ranked_list for query, ranked_list in zip(queries, ranked_lists)}
    by_id = dict(zip(ids, image_vectors))
    retrieval = aggregate_retrieval(ranked, queries)
    report: dict[str, Any] = {
        "model": {"id": model_id, "backend": "PyTorch/Transformers"},
        "dataset": {"manifest": str(manifest_path), "images": len(records), "queries": len(queries), "pairs": len(pairs)},
        "metrics": {
            "text_to_image": retrieval,
            "wardrobe_image_similarity": {"images_embedded": len(records)},
            "outfit_compatibility": _compatibility_pairs(pairs, dict(zip(ids, records)), by_id),
            "inference": {"image_seconds_per_item": image_latency},
        },
        "capabilities": {
            "demonstrated_by_embedding": [
                "image similarity",
                "text-to-image retrieval",
                "semantic style/occasion matching when annotated queries are supplied",
            ],
            "requires_labels_or_rules": [
                "outfit compatibility",
                "color harmony",
                "season/weather suitability",
                "personalized recommendation acceptance",
            ],
        },
    }
    if baseline_path:
        report["baseline_comparison"] = json.loads(baseline_path.read_text(encoding="utf-8"))
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    _write_metrics_csv(report, output_path.with_suffix(".csv"))
    _write_svg(report, output_path.with_suffix(".svg"))
    return report


def _write_metrics_csv(report: dict[str, Any], path: Path) -> None:
    retrieval = report["metrics"]["text_to_image"]
    rows = [{"metric": key, "value": value} for key, value in retrieval.items() if isinstance(value, (int, float))]
    with path.open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(file, fieldnames=["metric", "value"])
        writer.writeheader()
        writer.writerows(rows)


def _write_svg(report: dict[str, Any], path: Path) -> None:
    retrieval = report["metrics"]["text_to_image"]
    values = [(key, value) for key, value in retrieval.items() if key != "queries" and isinstance(value, (int, float))]
    width, height = 720, 260
    bars = []
    for index, (label, value) in enumerate(values):
        x = 30 + index * 220
        bar_height = max(0.0, min(1.0, value)) * 170
        bars.append(
            f'<rect x="{x}" y="{190 - bar_height:.1f}" width="120" height="{bar_height:.1f}" fill="#4f46e5"/>'
            f'<text x="{x}" y="215" font-size="12">{label.replace("_", " ")}</text>'
            f'<text x="{x + 45}" y="{180 - bar_height:.1f}" font-size="12">{value:.3f}</text>'
        )
    path.write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}">'
        f'<text x="30" y="25" font-size="18">FashionCLIP retrieval metrics</text>{"".join(bars)}</svg>\n',
        encoding="utf-8",
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=Path("fashionclip-report.json"))
    parser.add_argument("--model-id", default=MODEL_ID)
    parser.add_argument("--baseline-report", type=Path)
    parser.add_argument("--validate-only", action="store_true")
    args = parser.parse_args()
    records, queries, pairs = load_manifest(args.manifest)
    print(f"Manifest valid: {len(records)} images, {len(queries)} queries, {len(pairs)} pairs")
    if not args.validate_only:
        run_benchmark(args.manifest, args.output, args.model_id, args.baseline_report)
        print(f"Report written to {args.output}")


if __name__ == "__main__":
    main()
