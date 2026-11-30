from __future__ import annotations

import math
from collections import Counter
from typing import Any

import numpy as np

from config import LABELS


def ranking_metrics(ranked_labels: list[str], relevant_label: str, relevant_count: int) -> dict[str, float | None]:
    if relevant_count <= 0:
        return {
            "precision_at_1": None, "precision_at_3": None, "precision_at_5": None,
            "recall_at_1": None, "recall_at_3": None, "recall_at_5": None,
            "mrr": None, "average_precision": None,
        }
    hits = [label == relevant_label for label in ranked_labels]
    first_relevant = next((index for index, hit in enumerate(hits) if hit), None)

    def precision_at(k: int) -> float:
        return sum(hits[:k]) / k

    def recall_at(k: int) -> float:
        return sum(hits[:k]) / relevant_count

    cumulative = 0
    precision_sum = 0.0
    for index, hit in enumerate(hits, start=1):
        if hit:
            cumulative += 1
            precision_sum += cumulative / index
    return {
        "precision_at_1": precision_at(1),
        "precision_at_3": precision_at(3),
        "precision_at_5": precision_at(5),
        "recall_at_1": recall_at(1),
        "recall_at_3": recall_at(3),
        "recall_at_5": recall_at(5),
        "mrr": (1 / (first_relevant + 1)) if first_relevant is not None else 0.0,
        "average_precision": precision_sum / relevant_count,
    }


def evaluate_image_retrieval(
    records: list[dict[str, Any]],
    embeddings: np.ndarray,
) -> dict[str, Any]:
    if len(records) != len(embeddings):
        raise ValueError("records and embeddings must have the same length")
    vectors = np.asarray(embeddings, dtype=np.float32)
    norms = np.linalg.norm(vectors, axis=1)
    if vectors.ndim != 2 or np.any(norms == 0) or not np.all(np.isfinite(vectors)):
        raise ValueError("embeddings must be finite, non-zero two-dimensional vectors")
    vectors = vectors / norms[:, None]
    query_indices = [i for i, record in enumerate(records) if record["partition"] == "query"]
    gallery_indices = [i for i, record in enumerate(records) if record["partition"] == "gallery"]
    if not query_indices or not gallery_indices:
        raise ValueError("both query and gallery partitions are required")
    query_groups = {records[i]["duplicate_group"] for i in query_indices}
    gallery_groups = {records[i]["duplicate_group"] for i in gallery_indices}
    if query_groups & gallery_groups:
        raise ValueError("duplicate groups overlap between query and gallery")

    gallery_vectors = vectors[gallery_indices]
    gallery_records = [records[i] for i in gallery_indices]
    per_class: dict[str, list[dict[str, float]]] = {label: [] for label in LABELS}
    confusion = {actual: Counter({label: 0 for label in LABELS}) for actual in LABELS}
    neighbor_distribution = {label: Counter({candidate: 0 for candidate in LABELS}) for label in LABELS}
    relevant_similarities: list[float] = []
    irrelevant_similarities: list[float] = []
    examples: list[dict[str, Any]] = []

    for query_index in query_indices:
        query = records[query_index]
        scores = gallery_vectors @ vectors[query_index]
        order = np.argsort(-scores, kind="stable")
        ranked_records = [gallery_records[int(index)] for index in order]
        ranked_scores = [float(scores[int(index)]) for index in order]
        if any(candidate["id"] == query["id"] for candidate in ranked_records):
            raise RuntimeError("query image leaked into gallery results")
        if any(candidate["duplicate_group"] == query["duplicate_group"] for candidate in ranked_records):
            raise RuntimeError("near duplicate leaked into gallery results")

        relevant_count = sum(candidate["label"] == query["label"] for candidate in gallery_records)
        metrics = ranking_metrics(
            [candidate["label"] for candidate in ranked_records],
            query["label"],
            relevant_count,
        )
        per_class[query["label"]].append({key: float(value) for key, value in metrics.items() if value is not None})
        confusion[query["label"]][ranked_records[0]["label"]] += 1
        for candidate in ranked_records[:5]:
            neighbor_distribution[query["label"]][candidate["label"]] += 1
        for candidate, score in zip(gallery_records, scores):
            if candidate["label"] == query["label"]:
                relevant_similarities.append(float(score))
            else:
                irrelevant_similarities.append(float(score))
        examples.append({
            "query_id": query["id"],
            "query_label": query["label"],
            "top5": [
                {
                    "id": candidate["id"],
                    "label": candidate["label"],
                    "score": ranked_scores[rank],
                    "category_relevant": candidate["label"] == query["label"],
                }
                for rank, candidate in enumerate(ranked_records[:5])
            ],
            "metrics": metrics,
        })

    def average(rows: list[dict[str, float]]) -> dict[str, float | int]:
        metric_names = list(rows[0]) if rows else []
        return {
            "queries": len(rows),
            **{
                key: float(np.mean([row[key] for row in rows]))
                for key in metric_names
            },
        }

    class_results = {label: average(rows) for label, rows in per_class.items()}
    nonempty_class_results = [row for row in class_results.values() if row["queries"] > 0]
    macro = {
        key: float(np.mean([row[key] for row in nonempty_class_results]))
        for key in (
            "precision_at_1", "precision_at_3", "precision_at_5",
            "recall_at_1", "recall_at_3", "recall_at_5",
            "mrr", "average_precision",
        )
        if nonempty_class_results
    }
    return {
        "relevance_definition": (
            "same existing six-way category label; this is a category-retrieval proxy, "
            "not human-rated visual similarity"
        ),
        "query_count": len(query_indices),
        "gallery_count": len(gallery_indices),
        "class_macro": macro,
        "per_class": class_results,
        "nearest_neighbor_confusion": {
            actual: {candidate: confusion[actual][candidate] for candidate in LABELS}
            for actual in LABELS
        },
        "top5_neighbor_label_distribution": {
            actual: {candidate: neighbor_distribution[actual][candidate] for candidate in LABELS}
            for actual in LABELS
        },
        "mean_cosine_similarity": {
            "relevant_category_pairs": float(np.mean(relevant_similarities)) if relevant_similarities else None,
            "irrelevant_category_pairs": float(np.mean(irrelevant_similarities)) if irrelevant_similarities else None,
        },
        "examples": examples,
    }


def evaluate_text_retrieval(
    texts: list[str],
    text_embeddings: np.ndarray,
    records: list[dict[str, Any]],
    image_embeddings: np.ndarray,
    top_k: int = 5,
) -> list[dict[str, Any]]:
    if len(texts) != len(text_embeddings):
        raise ValueError("texts and text embeddings must have the same length")
    if len(records) != len(image_embeddings):
        raise ValueError("records and image embeddings must have the same length")
    image_vectors = image_embeddings / np.linalg.norm(image_embeddings, axis=1, keepdims=True)
    text_vectors = text_embeddings / np.linalg.norm(text_embeddings, axis=1, keepdims=True)
    scores = text_vectors @ image_vectors.T
    results = []
    for row_index, text in enumerate(texts):
        order = np.argsort(-scores[row_index], kind="stable")[:top_k]
        results.append({
            "query": text,
            "ground_truth_available": False,
            "top_results": [
                {
                    "id": records[int(index)]["id"],
                    "label": records[int(index)]["label"],
                    "score": float(scores[row_index, int(index)]),
                }
                for index in order
            ],
        })
    return results
