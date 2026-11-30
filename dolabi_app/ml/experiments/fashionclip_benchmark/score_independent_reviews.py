from __future__ import annotations

import argparse
import csv
import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import numpy as np

from config import PACKAGE_DIR
from independent_review import METHODS, REVIEW_FIELDS

GAINS = {
    "Highly relevant": 3,
    "Relevant": 2,
    "Partially relevant": 1,
    "Not relevant": 0,
}
BINARY_RELEVANT = {"Highly relevant", "Relevant"}
IMMUTABLE_FIELDS = tuple(
    field for field in REVIEW_FIELDS
    if field not in {
        "reviewer_id", "judgment", "reviewer_comment", "relevant_gallery_total"
    }
)
DISAGREEMENT_FIELDS = (
    "task",
    "query_id",
    "result_id",
    "ranking_positions",
    "reviewer_1_judgment",
    "reviewer_2_judgment",
    "reviewer_1_comment",
    "reviewer_2_comment",
)


def _isolated(path: Path, label: str) -> Path:
    resolved = path.resolve()
    try:
        resolved.relative_to(PACKAGE_DIR.resolve())
    except ValueError as error:
        raise ValueError(f"{label} must remain inside {PACKAGE_DIR}") from error
    return resolved


def _read_csv(path: Path) -> tuple[list[dict[str, str]], list[str]]:
    with path.open(newline="", encoding="utf-8-sig") as stream:
        reader = csv.DictReader(stream)
        if reader.fieldnames is None:
            return [], ["CSV has no header"]
        if len(reader.fieldnames) != len(set(reader.fieldnames)):
            errors = ["CSV has duplicate column names"]
        else:
            errors = []
        missing_fields = sorted(set(REVIEW_FIELDS) - set(reader.fieldnames))
        extra_fields = sorted(set(reader.fieldnames) - set(REVIEW_FIELDS))
        if missing_fields:
            errors.append(f"Missing columns: {', '.join(missing_fields)}")
        if extra_fields:
            errors.append(f"Unexpected columns: {', '.join(extra_fields)}")
        rows: list[dict[str, str]] = []
        for line_number, row in enumerate(reader, start=2):
            if row.get(None):
                errors.append(f"Unexpected extra cells at row {line_number}")
            rows.append({
                field: (row.get(field) or "").strip()
                for field in REVIEW_FIELDS
            })
    return rows, errors


def validate_reviewer_rows(
    expected_rows: list[dict[str, Any]],
    actual_rows: list[dict[str, str]],
    expected_reviewer: str,
) -> dict[str, Any]:
    expected = {
        (str(row["task"]), str(row["query_id"]), str(row["result_id"])): row
        for row in expected_rows
    }
    if len(expected) != len(expected_rows):
        raise ValueError("Review manifest contains duplicate query/result keys")
    known_queries = {(task, query_id) for task, query_id, _ in expected}
    known_result_ids = {result_id for _, _, result_id in expected}
    seen: set[tuple[str, str, str]] = set()
    errors = {
        "duplicate_judgments": [],
        "unknown_result_ids": [],
        "unknown_queries": [],
        "incorrect_query_result_associations": [],
        "immutable_field_mismatches": [],
        "wrong_reviewer_ids": [],
        "invalid_labels": [],
        "missing_judgments": [],
        "missing_rows": [],
        "invalid_relevant_gallery_totals": [],
        "inconsistent_relevant_gallery_totals": [],
    }
    completed = 0
    for row_number, row in enumerate(actual_rows, start=2):
        key = (row["task"], row["query_id"], row["result_id"])
        if key in seen:
            errors["duplicate_judgments"].append({
                "row": row_number,
                "task": key[0],
                "query_id": key[1],
                "result_id": key[2],
            })
            continue
        seen.add(key)
        if key not in expected:
            if (key[0], key[1]) not in known_queries:
                errors["unknown_queries"].append({
                    "row": row_number,
                    "task": key[0],
                    "query_id": key[1],
                })
            elif key[2] not in known_result_ids:
                errors["unknown_result_ids"].append({
                    "row": row_number,
                    "result_id": key[2],
                })
            else:
                errors["incorrect_query_result_associations"].append({
                    "row": row_number,
                    "task": key[0],
                    "query_id": key[1],
                    "result_id": key[2],
                })
            continue
        reference = expected[key]
        if row["reviewer_id"] != expected_reviewer:
            errors["wrong_reviewer_ids"].append({
                "row": row_number,
                "expected": expected_reviewer,
                "actual": row["reviewer_id"],
            })
        mismatches = {
            field: {
                "expected": str(reference.get(field, "")),
                "actual": row.get(field, ""),
            }
            for field in IMMUTABLE_FIELDS
            if str(reference.get(field, "")) != row.get(field, "")
        }
        if mismatches:
            errors["immutable_field_mismatches"].append({
                "row": row_number,
                "key": key,
                "fields": mismatches,
            })
        judgment = row["judgment"]
        if not judgment:
            errors["missing_judgments"].append({
                "row": row_number,
                "task": key[0],
                "query_id": key[1],
                "result_id": key[2],
            })
        elif judgment not in GAINS:
            errors["invalid_labels"].append({
                "row": row_number,
                "judgment": judgment,
            })
        else:
            completed += 1
        total = row["relevant_gallery_total"]
        if total:
            try:
                if int(total) < 1:
                    raise ValueError
            except ValueError:
                errors["invalid_relevant_gallery_totals"].append({
                    "row": row_number,
                    "value": total,
                })
    for key in sorted(expected.keys() - seen):
        errors["missing_rows"].append({
            "task": key[0],
            "query_id": key[1],
            "result_id": key[2],
        })
    query_rows: dict[tuple[str, str], list[dict[str, str]]] = {}
    for row in actual_rows:
        query_rows.setdefault((row["task"], row["query_id"]), []).append(row)
    for (task, query_id), rows in query_rows.items():
        totals = {row["relevant_gallery_total"] for row in rows if row["relevant_gallery_total"]}
        if len(totals) > 1:
            errors["inconsistent_relevant_gallery_totals"].append({
                "task": task,
                "query_id": query_id,
                "values": sorted(totals),
            })
        if len(totals) == 1:
            try:
                total = int(next(iter(totals)))
            except ValueError:
                continue
            judged_relevant = sum(row["judgment"] in BINARY_RELEVANT for row in rows)
            if total < judged_relevant:
                errors["invalid_relevant_gallery_totals"].append({
                    "task": task,
                    "query_id": query_id,
                    "value": total,
                    "reason": "less than the number of relevant judged results in the pool",
                })
    error_count = sum(len(items) for items in errors.values())
    return {
        "reviewer_id": expected_reviewer,
        "expected_rows": len(expected_rows),
        "actual_rows": len(actual_rows),
        "completed_judgments": completed,
        "missing_judgment_count": len(errors["missing_judgments"]),
        "invalid_label_count": len(errors["invalid_labels"]),
        "duplicate_judgment_count": len(errors["duplicate_judgments"]),
        "error_count": error_count,
        "valid": error_count == 0 and completed == len(expected_rows),
        "errors": errors,
    }


def _dcg(values: list[int]) -> float:
    return sum(value / np.log2(rank + 1) for rank, value in enumerate(values, start=1))


def _query_method_metrics(
    query_rows: list[dict[str, str]],
    method: str,
    relevant_gallery_total: int | None,
) -> dict[str, float | None]:
    ranked: list[tuple[int, dict[str, str]]] = []
    pool_gains = [
        GAINS[row["judgment"]]
        for row in query_rows
        if row["judgment"] in GAINS
    ]
    for row in query_rows:
        positions = json.loads(row["ranking_positions"])
        if method in positions:
            ranked.append((int(positions[method]), row))
    ranked.sort(key=lambda pair: pair[0])
    ranks = [rank for rank, _ in ranked]
    if ranks != list(range(1, len(ranked) + 1)):
        raise ValueError(f"Incomplete or invalid ranks for method {method}")
    gains = [GAINS[row["judgment"]] for _, row in ranked]
    binary = [row["judgment"] in BINARY_RELEVANT for _, row in ranked]

    def precision_at(k: int) -> float:
        if len(ranked) < k:
            raise ValueError(f"Need at least {k} judged results for {method}")
        return sum(binary[:k]) / k

    def ndcg_at(k: int) -> float:
        actual = _dcg(gains[:k])
        ideal = _dcg(sorted(pool_gains, reverse=True)[:k])
        return actual / ideal if ideal > 0 else 0.0

    first_relevant = next(
        (rank for rank, is_relevant in enumerate(binary, start=1) if is_relevant),
        None,
    )
    recall = (
        sum(binary[:5]) / relevant_gallery_total
        if relevant_gallery_total is not None else None
    )
    return {
        "precision_at_1": precision_at(1),
        "precision_at_3": precision_at(3),
        "precision_at_5": precision_at(5),
        "mrr_at_10": 1 / first_relevant if first_relevant else 0.0,
        "ndcg_at_5": ndcg_at(5),
        "ndcg_at_10": ndcg_at(10),
        "recall_at_5": recall,
    }


def _weighted_kappa(first: list[int], second: list[int]) -> float | None:
    if len(first) != len(second) or not first:
        return None
    categories = sorted(set(first) | set(second) | {0, 1, 2, 3})
    confusion = np.zeros((len(categories), len(categories)), dtype=np.float64)
    positions = {label: index for index, label in enumerate(categories)}
    for left, right in zip(first, second):
        confusion[positions[left], positions[right]] += 1
    total = confusion.sum()
    expected = np.outer(confusion.sum(axis=1), confusion.sum(axis=0)) / (total * total)
    observed = confusion / total
    scale = max(categories) - min(categories)
    weights = np.array([
        [((left - right) / scale) ** 2 for right in categories]
        for left in categories
    ])
    observed_disagreement = float(np.sum(observed * weights))
    expected_disagreement = float(np.sum(expected * weights))
    if expected_disagreement == 0:
        return None
    return 1.0 - observed_disagreement / expected_disagreement


def reviewer_agreement(
    expected_rows: list[dict[str, Any]],
    reviewer_1: list[dict[str, str]],
    reviewer_2: list[dict[str, str]],
) -> dict[str, Any]:
    lookup_1 = {
        (row["task"], row["query_id"], row["result_id"]): row
        for row in reviewer_1
    }
    lookup_2 = {
        (row["task"], row["query_id"], row["result_id"]): row
        for row in reviewer_2
    }
    results: dict[str, Any] = {}
    for task in ("image_to_image", "text_to_image"):
        keys = [
            (row["task"], row["query_id"], row["result_id"])
            for row in expected_rows if row["task"] == task
        ]
        labels_1 = [lookup_1[key]["judgment"] for key in keys]
        labels_2 = [lookup_2[key]["judgment"] for key in keys]
        binary_1 = [int(label in BINARY_RELEVANT) for label in labels_1]
        binary_2 = [int(label in BINARY_RELEVANT) for label in labels_2]
        gains_1 = [GAINS[label] for label in labels_1]
        gains_2 = [GAINS[label] for label in labels_2]
        n = len(keys)
        raw = sum(left == right for left, right in zip(labels_1, labels_2)) / n if n else None
        binary_agreement = sum(
            left == right for left, right in zip(binary_1, binary_2)
        ) / n if n else None
        results[task] = {
            "judged_items": n,
            "raw_four_level_agreement": raw,
            "raw_four_level_agreement_percentage": raw * 100 if raw is not None else None,
            "binary_relevance_agreement": binary_agreement,
            "binary_relevance_agreement_percentage": (
                binary_agreement * 100 if binary_agreement is not None else None
            ),
            "cohen_kappa_binary": _weighted_kappa(binary_1, binary_2),
            "cohen_kappa_quadratic_weighted_ordinal": _weighted_kappa(gains_1, gains_2),
            "disagreement_count": sum(left != right for left, right in zip(labels_1, labels_2)),
        }
    return results


def _query_metrics_by_reviewer(
    expected_rows: list[dict[str, Any]],
    reviewer_rows: dict[str, list[dict[str, str]]],
) -> dict[str, Any]:
    all_results: dict[str, Any] = {}
    for task in ("image_to_image", "text_to_image"):
        task_queries = sorted({
            row["query_id"] for row in expected_rows if row["task"] == task
        })
        by_method: dict[str, Any] = {}
        for method in METHODS:
            per_reviewer: dict[str, dict[str, list[dict[str, float | None]]]] = {}
            for reviewer, rows in reviewer_rows.items():
                grouped: dict[str, list[dict[str, str]]] = {}
                for row in rows:
                    if row["task"] == task:
                        grouped.setdefault(row["query_id"], []).append(row)
                query_values: dict[str, list[dict[str, float | None]]] = {}
                for query_id in task_queries:
                    query_rows = grouped[query_id]
                    totals = {row["relevant_gallery_total"] for row in query_rows if row["relevant_gallery_total"]}
                    if len(totals) > 1:
                        raise ValueError(
                            f"Relevant-gallery total differs across items for {reviewer}, {query_id}"
                        )
                    total = int(next(iter(totals))) if totals else None
                    query_values[query_id] = [
                        _query_method_metrics(query_rows, method, total)
                    ]
                per_reviewer[reviewer] = query_values
            by_method[method] = per_reviewer
        all_results[task] = {
            "query_ids": task_queries,
            "methods": by_method,
        }
    return all_results


def _metric_values(
    query_ids: list[str],
    reviewers: dict[str, dict[str, list[dict[str, float | None]]]],
    metric: str,
) -> np.ndarray:
    values: list[float] = []
    for query_id in query_ids:
        query_reviewer_values: list[float] = []
        for reviewer in reviewers:
            metric_value = reviewers[reviewer][query_id][0][metric]
            if metric_value is not None:
                query_reviewer_values.append(float(metric_value))
        values.append(
            float(np.mean(query_reviewer_values))
            if query_reviewer_values else float("nan")
        )
    return np.asarray(values, dtype=np.float64)


def _bootstrap_ci(
    values: np.ndarray,
    rng: np.random.Generator,
    replicates: int,
) -> dict[str, float | None]:
    if not len(values) or not np.all(np.isfinite(values)):
        return {"low": None, "high": None}
    indices = rng.integers(0, len(values), size=(replicates, len(values)))
    means = values[indices].mean(axis=1)
    low, high = np.quantile(means, [0.025, 0.975])
    return {"low": float(low), "high": float(high)}


def calculate_method_metrics(
    expected_rows: list[dict[str, Any]],
    reviewer_rows: dict[str, list[dict[str, str]]],
    *,
    seed: int = 42,
    replicates: int = 2000,
) -> tuple[dict[str, Any], dict[str, Any]]:
    query_data = _query_metrics_by_reviewer(expected_rows, reviewer_rows)
    metrics: dict[str, Any] = {}
    comparisons: dict[str, Any] = {}
    rng = np.random.default_rng(seed)
    metric_names = (
        "precision_at_1",
        "precision_at_3",
        "precision_at_5",
        "mrr_at_10",
        "ndcg_at_5",
        "ndcg_at_10",
        "recall_at_5",
    )
    for task, task_data in query_data.items():
        query_ids = task_data["query_ids"]
        recall_all_known = True
        recall_query_count = 0
        for query_id in query_ids:
            query_totals = []
            for rows in reviewer_rows.values():
                totals = {
                    int(row["relevant_gallery_total"])
                    for row in rows
                    if row["task"] == task
                    and row["query_id"] == query_id
                    and row["relevant_gallery_total"]
                }
                query_totals.append(totals)
            if any(not totals for totals in query_totals) or (
                len(query_totals) == 2 and query_totals[0] != query_totals[1]
            ):
                recall_all_known = False
            else:
                recall_query_count += 1
        method_summary: dict[str, Any] = {}
        values_by_method: dict[str, dict[str, np.ndarray]] = {}
        for method in METHODS:
            reviewer_values = task_data["methods"][method]
            method_metrics: dict[str, Any] = {}
            method_values: dict[str, np.ndarray] = {}
            for metric in metric_names:
                values = _metric_values(query_ids, reviewer_values, metric)
                method_values[metric] = values
                method_metrics[metric] = (
                    float(np.mean(values))
                    if len(values) and np.all(np.isfinite(values)) else None
                )
                method_metrics[f"{metric}_ci95"] = _bootstrap_ci(
                    values, rng, replicates
                )
            method_metrics["queries"] = len(query_ids)
            method_metrics["reviewers"] = len(reviewer_rows)
            method_metrics["judgments"] = sum(
                row["task"] == task for rows in reviewer_rows.values() for row in rows
            )
            method_summary[method] = method_metrics
            values_by_method[method] = method_values

        if not recall_all_known:
            for method in METHODS:
                method_summary[method]["recall_at_5"] = None
                method_summary[method]["recall_at_5_ci95"] = {"low": None, "high": None}
                method_summary[method]["recall_at_5_unavailable_reason"] = (
                    "A positive full-gallery relevant-item total is not supplied "
                    "and agreed by both reviewers for every query in this task."
                )
        comparisons[task] = {
            "query_count": len(query_ids),
            "replicates": replicates,
            "seed": seed,
            "small_sample_warning": len(query_ids) < 30,
            "baseline": "cosine",
            "paired_bootstrap": {},
        }
        for method in ("deduplicated_cosine", "diversity_mmr"):
            method_comparisons: dict[str, Any] = {}
            for metric in metric_names:
                if metric == "recall_at_5" and not recall_all_known:
                    method_comparisons[metric] = None
                    continue
                baseline_values = values_by_method["cosine"][metric]
                candidate_values = values_by_method[method][metric]
                if len(baseline_values) != len(candidate_values):
                    raise ValueError("Paired comparison metrics have mismatched query counts")
                differences = candidate_values - baseline_values
                indices = rng.integers(
                    0, len(differences), size=(replicates, len(differences))
                )
                bootstrap_means = differences[indices].mean(axis=1)
                low, high = np.quantile(bootstrap_means, [0.025, 0.975])
                method_comparisons[metric] = {
                    "mean_paired_delta": float(np.mean(differences)),
                    "ci95": {"low": float(low), "high": float(high)},
                    "bootstrap_probability_delta_positive": float(
                        np.mean(bootstrap_means > 0)
                    ),
                    "query_count": len(differences),
                    "interpretation": (
                        "exploratory_only_small_query_count"
                        if len(differences) < 30
                        else "paired_query_level_bootstrap"
                    ),
                }
            comparisons[task]["paired_bootstrap"][method] = method_comparisons
        metrics[task] = {
            "query_count": len(query_ids),
            "judgment_count_per_reviewer": sum(
                row["task"] == task for row in reviewer_rows["reviewer_1"]
            ),
            "judgment_count_total": sum(
                row["task"] == task
                for reviewer in reviewer_rows.values()
                for row in reviewer
            ),
            "methods": method_summary,
            "recall_at_5_denominator_available_for_all_queries": recall_all_known,
            "recall_at_5_queries_with_denominator": recall_query_count,
            "metric_aggregation": (
                "For each query average the two reviewer-specific query metrics, "
                "then macro-average queries equally; CIs resample query IDs."
            ),
            "graded_ndcg_pool": (
                "Ideal DCG is computed from all independently judged unique results "
                "in the union of the methods' Top-10 pools for that query."
            ),
        }
    return metrics, comparisons


def _agreement_disagreements(
    expected_rows: list[dict[str, Any]],
    reviewer_1: list[dict[str, str]],
    reviewer_2: list[dict[str, str]],
) -> list[dict[str, str]]:
    rows_1 = {
        (row["task"], row["query_id"], row["result_id"]): row
        for row in reviewer_1
    }
    rows_2 = {
        (row["task"], row["query_id"], row["result_id"]): row
        for row in reviewer_2
    }
    disagreements: list[dict[str, str]] = []
    for expected in expected_rows:
        key = (expected["task"], expected["query_id"], expected["result_id"])
        left, right = rows_1[key], rows_2[key]
        if left["judgment"] == right["judgment"]:
            continue
        disagreements.append({
            "task": key[0],
            "query_id": key[1],
            "result_id": key[2],
            "ranking_positions": expected["ranking_positions"],
            "reviewer_1_judgment": left["judgment"],
            "reviewer_2_judgment": right["judgment"],
            "reviewer_1_comment": left["reviewer_comment"],
            "reviewer_2_comment": right["reviewer_comment"],
        })
    return disagreements


def _recommendation(
    comparisons: dict[str, Any],
    agreement: dict[str, Any],
) -> str:
    task_candidates: list[str] = []
    for task in ("image_to_image", "text_to_image"):
        if comparisons[task]["query_count"] < 30:
            return "conduct_additional_experiments: fewer than 30 independent queries for at least one retrieval task"
        task_agreement = agreement[task]
        if task_agreement["cohen_kappa_binary"] is None or (
            task_agreement["cohen_kappa_binary"] < 0.6
        ):
            return "conduct_additional_experiments: binary reviewer agreement is below 0.60 or undefined"
        supported: list[str] = []
        for method in ("deduplicated_cosine", "diversity_mmr"):
            ndcg = comparisons[task]["paired_bootstrap"][method]["ndcg_at_10"]
            precision = comparisons[task]["paired_bootstrap"][method]["precision_at_5"]
            if (
                ndcg is not None
                and precision is not None
                and ndcg["ci95"]["low"] > 0.02
                and precision["ci95"]["low"] >= 0
            ):
                supported.append(method)
        if not supported:
            task_candidates.append("cosine")
        else:
            task_candidates.append(supported[0])
    if task_candidates[0] == task_candidates[1]:
        if task_candidates[0] == "cosine":
            return "keep_cosine_baseline: no alternative showed a paired, practically consistent improvement in both tasks"
        return f"adopt_{task_candidates[0]}: passed predeclared paired evidence rule in both tasks"
    return "conduct_additional_experiments: retrieval tasks do not support the same ranking method"


def _write_json(path: Path, value: Any) -> None:
    with path.open("x", encoding="utf-8") as stream:
        json.dump(value, stream, indent=2, ensure_ascii=False)
        stream.write("\n")


def _format_metric(value: Any, ci: Any) -> str:
    if value is None:
        return "Unavailable"
    if ci and ci.get("low") is not None:
        return f"{value:.4f} [{ci['low']:.4f}, {ci['high']:.4f}]"
    return f"{value:.4f}"


def _summary_markdown(
    metadata: dict[str, Any],
    validation: dict[str, Any],
    metrics: dict[str, Any],
    recommendation: str,
) -> str:
    lines = [
        "# FashionCLIP human evaluation summary",
        "",
        "**Status: completed_human_evaluation**",
        "",
        f"- Evaluation ID: `{metadata['evaluation_id']}`",
        f"- Benchmark run: `{metadata['benchmark_run_id']}`",
        f"- Source run: `{metadata['source_benchmark_run_id']}`",
        f"- Model revision: `{metadata['model_revision']}`",
        f"- Image queries: {metadata['image_to_image_query_count']}",
        f"- Text queries: {metadata['text_to_image_query_count']}",
        f"- Unique results judged per reviewer: {metadata['total_judgment_rows']}",
        f"- Completed judgments: reviewer 1: {validation['reviewer_1']['completed_judgments']}; reviewer 2: {validation['reviewer_2']['completed_judgments']}",
        f"- Missing/invalid/duplicate judgments: {sum(validation[k]['missing_judgment_count'] for k in ('reviewer_1','reviewer_2'))} missing; {sum(validation[k]['invalid_label_count'] for k in ('reviewer_1','reviewer_2'))} invalid; {sum(validation[k]['duplicate_judgment_count'] for k in ('reviewer_1','reviewer_2'))} duplicate",
        "",
        "Metrics are based only on human relevance labels. No category proxy is used as a relevance label.",
    ]
    for task in ("image_to_image", "text_to_image"):
        lines.extend(["", f"## {task.replace('_', ' ').title()}", ""])
        task_metrics = metrics[task]
        lines.append(
            f"Queries: {task_metrics['query_count']}; judgments: "
            f"{task_metrics['judgment_count_total']} total "
            f"({task_metrics['judgment_count_per_reviewer']} per reviewer)."
        )
        lines.append("")
        lines.append(
            "| Method | P@1 (95% query bootstrap CI) | P@3 | P@5 | MRR@10 | NDCG@5 | NDCG@10 | Recall@5 |"
        )
        lines.append("|---|---:|---:|---:|---:|---:|---:|---:|")
        for method in METHODS:
            values = task_metrics["methods"][method]
            lines.append(
                f"| {method} | {_format_metric(values['precision_at_1'], values['precision_at_1_ci95'])} "
                f"| {_format_metric(values['precision_at_3'], values['precision_at_3_ci95'])} "
                f"| {_format_metric(values['precision_at_5'], values['precision_at_5_ci95'])} "
                f"| {_format_metric(values['mrr_at_10'], values['mrr_at_10_ci95'])} "
                f"| {_format_metric(values['ndcg_at_5'], values['ndcg_at_5_ci95'])} "
                f"| {_format_metric(values['ndcg_at_10'], values['ndcg_at_10_ci95'])} "
                f"| {_format_metric(values['recall_at_5'], values['recall_at_5_ci95'])} |"
            )
        if task_metrics["recall_at_5_denominator_available_for_all_queries"]:
            lines.append("\nRecall@5 denominator supplied and agreed for every query.")
        else:
            lines.append(
                "\nRecall@5 unavailable: both reviewers did not supply the same "
                "positive full-gallery relevant total for every query."
            )
        if task_metrics["query_count"] < 30:
            lines.append(
                "\n**Small-query-set caution:** bootstrap intervals are exploratory; "
                "do not interpret them as strong evidence of generalization."
            )
    lines.extend([
        "",
        "## Recommendation",
        "",
        f"`{recommendation}`",
        "",
        "See `reviewer_agreement.md`, `method_comparison.md`, and "
        "`disagreement_cases.csv` for agreement, paired comparisons, and unresolved disagreements.",
        "",
    ])
    return "\n".join(lines)


def _agreement_markdown(agreement: dict[str, Any], disagreements: list[dict[str, str]]) -> str:
    lines = [
        "# Reviewer agreement",
        "",
        "Binary relevance maps Highly relevant/Relevant to relevant and "
        "Partially relevant/Not relevant to not relevant. Weighted ordinal Kappa "
        "uses quadratic weights over the four ordered labels.",
        "",
        "| Task | Judged pairs | Raw four-level agreement (%) | Binary agreement (%) | Cohen's Kappa (binary) | Quadratic weighted Kappa | Disagreements |",
        "|---|---:|---:|---:|---:|---:|---:|",
    ]
    for task, values in agreement.items():
        def display(value: Any) -> str:
            return "Unavailable" if value is None else f"{value:.4f}"

        lines.append(
            f"| {task} | {values['judged_items']} "
            f"| {display(values['raw_four_level_agreement_percentage'])} "
            f"| {display(values['binary_relevance_agreement_percentage'])} "
            f"| {display(values['cohen_kappa_binary'])} "
            f"| {display(values['cohen_kappa_quadratic_weighted_ordinal'])} "
            f"| {values['disagreement_count']} |"
        )
    lines.extend([
        "",
        f"Unresolved disagreement rows: {len(disagreements)}. No rating was overwritten, adjudicated, or silently reconciled.",
        "",
    ])
    return "\n".join(lines)


def _comparison_markdown(
    comparisons: dict[str, Any],
    recommendation: str,
) -> str:
    lines = [
        "# Retrieval method comparison",
        "",
        "Paired query-level bootstrap compares each alternative to cosine. For each query, reviewer-specific metrics are averaged first; query IDs are resampled with replacement (seed 42, 2,000 replicates). A 95% percentile interval is reported. This is a query-level analysis, not a combination of image/text scores.",
    ]
    for task, task_results in comparisons.items():
        lines.extend([
            "",
            f"## {task.replace('_', ' ').title()}",
            "",
            f"Queries: {task_results['query_count']}. "
            + (
                "**Small sample: comparisons are exploratory only.**"
                if task_results["small_sample_warning"] else
                "Paired bootstrap intervals use query-level resampling."
            ),
            "",
            "| Method vs cosine | Metric | Mean paired delta | 95% paired bootstrap CI | Bootstrap P(delta > 0) |",
            "|---|---|---:|---:|---:|",
        ])
        for method, method_results in task_results["paired_bootstrap"].items():
            for metric, result in method_results.items():
                if result is None:
                    lines.append(f"| {method} | {metric} | Unavailable | Unavailable | Unavailable |")
                else:
                    lines.append(
                        f"| {method} | {metric} | {result['mean_paired_delta']:.4f} "
                        f"| [{result['ci95']['low']:.4f}, {result['ci95']['high']:.4f}] "
                        f"| {result['bootstrap_probability_delta_positive']:.4f} |"
                    )
    lines.extend([
        "",
        "## Predeclared selection rule",
        "",
        "An alternative is considered supported only if its paired 95% CI lower bound for NDCG@10 exceeds a predeclared +0.02 absolute practical-effect threshold, its paired Precision@5 CI lower bound is non-negative, and binary reviewer Kappa is at least 0.60 for each task. The same alternative must pass for both tasks; otherwise the result is to keep cosine or conduct additional experiments, not declare a winner from a small point-estimate difference.",
        "",
        f"Recommendation: `{recommendation}`",
        "",
        "Text-to-image has only seven prompts and remains exploratory regardless of bootstrap interval; this limits any combined model-selection conclusion.",
        "",
    ])
    return "\n".join(lines)


def score(
    evaluation_dir: Path,
    *,
    seed: int = 42,
    replicates: int = 2000,
) -> dict[str, Any]:
    if replicates < 1:
        raise ValueError("Bootstrap replicates must be positive")
    evaluation_dir = _isolated(evaluation_dir, "Evaluation directory")
    metadata_path = evaluation_dir / "evaluation_metadata.json"
    manifest_path = evaluation_dir / "review_manifest.json"
    if not metadata_path.is_file() or not manifest_path.is_file():
        raise FileNotFoundError("Evaluation directory is missing metadata or review manifest")
    metadata = json.loads(metadata_path.read_text(encoding="utf-8"))
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    expected_rows = manifest.get("records")
    if not isinstance(expected_rows, list) or not expected_rows:
        raise ValueError("Review manifest contains no expected judgments")
    input_rows: dict[str, list[dict[str, str]]] = {}
    validation: dict[str, Any] = {}
    for reviewer in ("reviewer_1", "reviewer_2"):
        csv_path = evaluation_dir / reviewer / f"{reviewer}.csv"
        if not csv_path.is_file():
            raise FileNotFoundError(f"Missing reviewer CSV: {csv_path}")
        rows, csv_errors = _read_csv(csv_path)
        validation_result = validate_reviewer_rows(expected_rows, rows, reviewer)
        if csv_errors:
            validation_result["valid"] = False
            validation_result["errors"]["csv_schema"] = csv_errors
            validation_result["error_count"] += len(csv_errors)
        input_rows[reviewer] = rows
        validation[reviewer] = validation_result
    validation_report = {
        reviewer: {
            key: value for key, value in result.items() if key != "errors"
        } | {"errors": result["errors"]}
        for reviewer, result in validation.items()
    }
    if not all(result["valid"] for result in validation.values()):
        raise ValueError(json.dumps({
            "status": "awaiting_human_judgments",
            "validation": validation_report,
        }, ensure_ascii=False))

    for reviewer, rows in input_rows.items():
        input_rows[reviewer] = sorted(
            rows, key=lambda row: (
                row["task"], row["query_id"], row["result_id"]
            )
        )
    agreement = reviewer_agreement(
        expected_rows,
        input_rows["reviewer_1"],
        input_rows["reviewer_2"],
    )
    disagreements = _agreement_disagreements(
        expected_rows,
        input_rows["reviewer_1"],
        input_rows["reviewer_2"],
    )
    metrics, comparisons = calculate_method_metrics(
        expected_rows,
        input_rows,
        seed=seed,
        replicates=replicates,
    )
    recommendation = _recommendation(comparisons, agreement)
    timestamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    output_dir = evaluation_dir / f"scored_{timestamp}"
    output_dir.mkdir()
    result_payload = {
        "status": "completed_human_evaluation",
        "metrics_calculated_from_human_labels_only": True,
        "method_selection_recommendation": recommendation,
        "validation": validation_report,
        "reviewer_agreement": agreement,
        "image_to_image": metrics["image_to_image"],
        "text_to_image": metrics["text_to_image"],
        "paired_method_comparisons": comparisons,
        "limitations": [
            "Image queries and text prompts are separate tasks and are not combined into a single score.",
            "Text-to-image includes seven prompts; bootstrap comparisons are exploratory.",
            "Recall@5 requires reviewer-supplied, agreed full-gallery relevant totals for every query; Top-10 judged items are never used as the denominator.",
            "NDCG ideal rankings use judged union pools, not unknown relevance judgments over the full gallery.",
            "Reviewer disagreements are reported without adjudication.",
            "No outfit compatibility is inferred from retrieval relevance.",
        ],
    }
    _write_json(output_dir / "human_evaluation_results.json", result_payload)
    _write_json(output_dir / "evaluation_metadata.json", {
        **metadata,
        "status": "completed_human_evaluation",
        "scored_utc": datetime.now(timezone.utc).isoformat(),
        "scoring_seed": seed,
        "bootstrap_replicates": replicates,
        "reviewer_csv_sha256": {
            reviewer: hashlib.sha256(
                (evaluation_dir / reviewer / f"{reviewer}.csv").read_bytes()
            ).hexdigest()
            for reviewer in input_rows
        },
        "validation": validation_report,
        "scored_output_directory": str(output_dir.resolve()),
    })
    (output_dir / "human_evaluation_summary.md").write_text(
        _summary_markdown(metadata, validation_report, metrics, recommendation),
        encoding="utf-8",
    )
    (output_dir / "reviewer_agreement.md").write_text(
        _agreement_markdown(agreement, disagreements),
        encoding="utf-8",
    )
    (output_dir / "method_comparison.md").write_text(
        _comparison_markdown(comparisons, recommendation),
        encoding="utf-8",
    )
    with (output_dir / "disagreement_cases.csv").open(
        "x", newline="", encoding="utf-8"
    ) as stream:
        fieldnames: list[str] = [str(field) for field in DISAGREEMENT_FIELDS]
        writer = csv.DictWriter(stream, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(disagreements)
    return {
        "status": "completed_human_evaluation",
        "output_dir": str(output_dir),
        "recommendation": recommendation,
        "disagreement_count": len(disagreements),
        "image_queries": metrics["image_to_image"]["query_count"],
        "text_queries": metrics["text_to_image"]["query_count"],
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Validate two independent FashionCLIP review files and score only complete human judgments"
    )
    parser.add_argument("--evaluation-dir", type=Path, required=True)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--bootstrap-replicates", type=int, default=2000)
    args = parser.parse_args()
    try:
        result = score(
            args.evaluation_dir,
            seed=args.seed,
            replicates=args.bootstrap_replicates,
        )
    except (ValueError, FileNotFoundError) as error:
        print(str(error))
        raise SystemExit(2) from error
    print(json.dumps(result, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
