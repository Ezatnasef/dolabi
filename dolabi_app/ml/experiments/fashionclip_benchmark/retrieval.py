from __future__ import annotations

from typing import Any

import numpy as np


def normalize_embeddings(embeddings: np.ndarray) -> np.ndarray:
    values = np.asarray(embeddings, dtype=np.float32)
    if values.ndim != 2:
        raise ValueError("embeddings must be a two-dimensional array")
    if not np.all(np.isfinite(values)):
        raise ValueError("embeddings contain non-finite values")
    norms = np.linalg.norm(values, axis=1, keepdims=True)
    if np.any(norms == 0):
        raise ValueError("embeddings contain zero-length vectors")
    return values / norms


def cosine_similarity(left: np.ndarray, right: np.ndarray) -> np.ndarray:
    left_values = normalize_embeddings(left)
    right_values = normalize_embeddings(right)
    if left_values.shape[1] != right_values.shape[1]:
        raise ValueError("embedding dimensions do not match")
    return left_values @ right_values.T


def rank_gallery(
    query: np.ndarray,
    gallery_embeddings: np.ndarray,
    gallery_ids: list[str],
    *,
    query_id: str | None = None,
    top_k: int | None = None,
) -> list[dict[str, Any]]:
    query_vector = normalize_embeddings(np.asarray(query, dtype=np.float32).reshape(1, -1))[0]
    gallery = normalize_embeddings(gallery_embeddings)
    if gallery.shape[1] != query_vector.shape[0] or len(gallery_ids) != len(gallery):
        raise ValueError("gallery ids/embeddings do not align with query dimensions")
    scores = gallery @ query_vector
    ordering = np.argsort(-scores, kind="stable")
    results = []
    for index in ordering:
        if query_id is not None and gallery_ids[int(index)] == query_id:
            continue
        results.append({"id": gallery_ids[int(index)], "score": float(scores[int(index)])})
        if top_k is not None and len(results) >= top_k:
            break
    return results


def rank_gallery_variants(
    query: np.ndarray,
    gallery_embeddings: np.ndarray,
    gallery_records: list[dict[str, Any]],
    *,
    query_record: dict[str, Any] | None = None,
    top_k: int = 10,
    diversity_lambda: float = 0.75,
) -> dict[str, list[dict[str, Any]]]:
    if top_k < 1:
        raise ValueError("top_k must be positive")
    if not 0.0 <= diversity_lambda <= 1.0:
        raise ValueError("diversity_lambda must be between 0 and 1")
    if len(gallery_records) != len(gallery_embeddings):
        raise ValueError("gallery records and embeddings must have the same length")

    query_vector = normalize_embeddings(
        np.asarray(query, dtype=np.float32).reshape(1, -1)
    )[0]
    vectors = normalize_embeddings(gallery_embeddings)
    if vectors.shape[1] != query_vector.shape[0]:
        raise ValueError("gallery and query embedding dimensions do not match")
    query_id = query_record.get("id") if query_record else None
    available = [
        index for index, record in enumerate(gallery_records)
        if record.get("id") != query_id
    ]
    scores = vectors @ query_vector
    cosine_order = sorted(available, key=lambda index: (-float(scores[index]), index))

    def item(index: int, *, ranking_score: float | None = None) -> dict[str, Any]:
        record = gallery_records[index]
        result = {
            "id": record["id"],
            "label": record["label"],
            "score": float(scores[index]),
            "sha256": record.get("sha256"),
            "duplicate_group": record.get("duplicate_group"),
        }
        if ranking_score is not None:
            result["ranking_score"] = ranking_score
        return result

    cosine = [item(index) for index in cosine_order[:top_k]]

    query_sha = query_record.get("sha256") if query_record else None
    query_group = query_record.get("duplicate_group") if query_record else None
    deduplicated_indices: list[int] = []
    seen_hashes: set[str] = set()
    seen_groups: set[str] = set()
    for index in cosine_order:
        record = gallery_records[index]
        sha = record.get("sha256")
        group = record.get("duplicate_group")
        if (
            (query_sha and sha == query_sha)
            or (query_group and group == query_group)
            or (sha and sha in seen_hashes)
            or (group and group in seen_groups)
        ):
            continue
        deduplicated_indices.append(index)
        if sha:
            seen_hashes.add(sha)
        if group:
            seen_groups.add(group)
    deduplicated = [item(index) for index in deduplicated_indices[:top_k]]

    remaining = deduplicated_indices.copy()
    selected: list[int] = []
    diversified: list[dict[str, Any]] = []
    while remaining and len(selected) < top_k:
        remaining_scores = scores[remaining]
        if selected:
            redundancy = np.max(
                vectors[remaining] @ vectors[selected].T,
                axis=1,
            )
        else:
            redundancy = np.zeros(len(remaining), dtype=np.float32)
        mmr_scores = (
            diversity_lambda * remaining_scores
            - (1.0 - diversity_lambda) * redundancy
        )
        best_position = int(np.argmax(mmr_scores))
        best_index = remaining[best_position]
        best_score = float(mmr_scores[best_position])
        selected.append(best_index)
        remaining.pop(best_position)
        diversified.append(item(best_index, ranking_score=best_score))

    return {
        "cosine": cosine,
        "deduplicated_cosine": deduplicated,
        "diversity_mmr": diversified,
    }
