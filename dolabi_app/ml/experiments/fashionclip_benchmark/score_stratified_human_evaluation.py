from __future__ import annotations

import argparse
import csv
import json
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import numpy as np

from config import LABELS
from prepare_stratified_human_evaluation import (
    JUDGMENT_LABELS,
    METHODS,
    REVIEW_FIELDS,
    _inside_package,
    _write_json,
)

GAINS = {
    "Highly relevant": 3,
    "Relevant": 2,
    "Partially relevant": 1,
    "Not relevant": 0,
}
BINARY_RELEVANT = {"Highly relevant", "Relevant"}
SCORING_FIELDS = {
    "reviewer_id",
    "judgment",
    "reviewer_comment",
    "relevant_gallery_total",
}


def _read_submission(path: Path) -> tuple[list[dict[str, str]], list[str]]:
    if not path.is_file():
        raise FileNotFoundError(f"Missing reviewer submission: {path}")
    with path.open(newline="", encoding="utf-8-sig") as stream:
        reader = csv.DictReader(stream)
        if reader.fieldnames is None:
            return [], ["CSV has no header"]
        errors: list[str] = []
        if len(reader.fieldnames) != len(set(reader.fieldnames)):
            errors.append("CSV has duplicate column names")
        if set(reader.fieldnames) != set(REVIEW_FIELDS):
            errors.append(
                "CSV columns differ from the expected review schema "
                f"(missing={sorted(set(REVIEW_FIELDS) - set(reader.fieldnames))}, "
                f"extra={sorted(set(reader.fieldnames) - set(REVIEW_FIELDS))})"
            )
        rows: list[dict[str, str]] = []
        for line_number, row in enumerate(reader, start=2):
            if row.get(None):
                errors.append(f"Unexpected extra cells at row {line_number}")
            rows.append({field: (row.get(field) or "").strip() for field in REVIEW_FIELDS})
    return rows, errors


def validate_submission(
    expected_rows: list[dict[str, Any]],
    actual_rows: list[dict[str, str]],
    expected_reviewer: str,
) -> dict[str, Any]:
    expected_by_key = {
        (str(row["task"]), str(row["query_id"]), str(row["result_id"])): row
        for row in expected_rows
    }
    if len(expected_by_key) != len(expected_rows):
        raise ValueError("Review manifest contains duplicate query/result pairs")
    seen: set[tuple[str, str, str]] = set()
    errors = {
        "duplicate_rows": [],
        "unknown_or_misassociated_rows": [],
        "immutable_metadata_mismatches": [],
        "wrong_reviewer_ids": [],
        "missing_judgments": [],
        "invalid_labels": [],
        "missing_rows": [],
        "unexpected_relevant_gallery_totals": [],
    }
    completed = 0
    immutable = tuple(field for field in REVIEW_FIELDS if field not in SCORING_FIELDS)
    for line, row in enumerate(actual_rows, start=2):
        key = (row["task"], row["query_id"], row["result_id"])
        if key in seen:
            errors["duplicate_rows"].append({"line": line, "key": key})
            continue
        seen.add(key)
        expected = expected_by_key.get(key)
        if expected is None:
            errors["unknown_or_misassociated_rows"].append({"line": line, "key": key})
            continue
        if row["reviewer_id"] != expected_reviewer:
            errors["wrong_reviewer_ids"].append({
                "line": line, "expected": expected_reviewer, "actual": row["reviewer_id"]
            })
        mismatches = {
            field: {
                "expected": str(expected.get(field, "")),
                "actual": row.get(field, ""),
            }
            for field in immutable
            if str(expected.get(field, "")) != row.get(field, "")
        }
        if mismatches:
            errors["immutable_metadata_mismatches"].append({
                "line": line, "key": key, "fields": mismatches
            })
        if not row["judgment"]:
            errors["missing_judgments"].append({"line": line, "key": key})
        elif row["judgment"] not in JUDGMENT_LABELS:
            errors["invalid_labels"].append({
                "line": line, "key": key, "label": row["judgment"]
            })
        else:
            completed += 1
        if row["relevant_gallery_total"]:
            errors["unexpected_relevant_gallery_totals"].append({
                "line": line,
                "key": key,
                "value": row["relevant_gallery_total"],
                "reason": "The sampled review cannot establish complete gallery relevance.",
            })
    for key in sorted(expected_by_key.keys() - seen):
        errors["missing_rows"].append({"key": key})
    error_count = sum(len(items) for items in errors.values())
    return {
        "reviewer_id": expected_reviewer,
        "expected_rows": len(expected_rows),
        "actual_rows": len(actual_rows),
        "completed_judgments": completed,
        "error_count": error_count,
        "valid": error_count == 0 and completed == len(expected_rows),
        "errors": errors,
    }


def _dcg(gains: list[int]) -> float:
    return sum(
        gain / np.log2(rank + 1)
        for rank, gain in enumerate(gains, start=1)
    )


def query_metrics(
    rows: list[dict[str, str]],
) -> dict[str, dict[str, float]]:
    if not rows:
        raise ValueError("Query has no reviewed results")
    grades = [GAINS[row["judgment"]] for row in rows]
    metrics: dict[str, dict[str, float]] = {}
    for method in METHODS:
        ranked: list[tuple[int, dict[str, str]]] = []
        for row in rows:
            positions = json.loads(row["ranking_positions"])
            if method in positions:
                ranked.append((int(positions[method]), row))
        ranked.sort(key=lambda item: item[0])
        if [rank for rank, _ in ranked] != list(range(1, 6)):
            raise ValueError(f"{method} must have exactly judged ranks 1 through 5")
        ordered = [row for _, row in ranked]
        binary = [row["judgment"] in BINARY_RELEVANT for row in ordered]
        gains = [GAINS[row["judgment"]] for row in ordered]
        relevant_ranks = [
            rank for rank, is_relevant in enumerate(binary, start=1) if is_relevant
        ]
        ideal_dcg = _dcg(sorted(grades, reverse=True)[:5])
        metrics[method] = {
            "precision_at_5": sum(binary) / 5,
            "ndcg_at_5": _dcg(gains) / ideal_dcg if ideal_dcg else 0.0,
            "mrr_at_5": 1 / relevant_ranks[0] if relevant_ranks else 0.0,
        }
    return metrics


def _weighted_kappa(first: list[int], second: list[int], maximum: int) -> float | None:
    if len(first) != len(second) or not first:
        return None
    categories = list(range(maximum + 1))
    confusion = np.zeros((len(categories), len(categories)), dtype=np.float64)
    for left, right in zip(first, second):
        confusion[left, right] += 1
    total = confusion.sum()
    expected = np.outer(confusion.sum(axis=1), confusion.sum(axis=0)) / total**2
    observed = confusion / total
    weights = np.array([
        [((left - right) / maximum) ** 2 for right in categories]
        for left in categories
    ])
    observed_loss = float(np.sum(observed * weights))
    expected_loss = float(np.sum(expected * weights))
    if expected_loss == 0:
        return None
    return 1 - observed_loss / expected_loss


def _agreement(
    expected_rows: list[dict[str, Any]],
    reviewer_rows: dict[str, list[dict[str, str]]],
) -> tuple[dict[str, Any], list[dict[str, str]]]:
    lookups = {
        reviewer: {
            (row["task"], row["query_id"], row["result_id"]): row
            for row in rows
        }
        for reviewer, rows in reviewer_rows.items()
    }
    keys = [
        (str(row["task"]), str(row["query_id"]), str(row["result_id"]))
        for row in expected_rows
    ]
    left = [lookups["reviewer_1"][key]["judgment"] for key in keys]
    right = [lookups["reviewer_2"][key]["judgment"] for key in keys]
    binary_left = [int(label in BINARY_RELEVANT) for label in left]
    binary_right = [int(label in BINARY_RELEVANT) for label in right]
    ordinal_left = [GAINS[label] for label in left]
    ordinal_right = [GAINS[label] for label in right]
    disagreements = []
    for key, first, second in zip(keys, left, right):
        if first != second:
            disagreements.append({
                "task": key[0],
                "query_id": key[1],
                "result_id": key[2],
                "ranking_positions": lookups["reviewer_1"][key]["ranking_positions"],
                "reviewer_1_judgment": first,
                "reviewer_2_judgment": second,
                "reviewer_1_comment": lookups["reviewer_1"][key]["reviewer_comment"],
                "reviewer_2_comment": lookups["reviewer_2"][key]["reviewer_comment"],
            })
    return {
        "judged_pairs": len(keys),
        "raw_agreement": sum(a == b for a, b in zip(left, right)) / len(keys),
        "binary_agreement": sum(a == b for a, b in zip(binary_left, binary_right)) / len(keys),
        "cohen_kappa_binary": _weighted_kappa(binary_left, binary_right, 1),
        "quadratic_weighted_kappa_ordinal": _weighted_kappa(ordinal_left, ordinal_right, 3),
        "disagreement_count": len(disagreements),
    }, disagreements


def _bootstrap_indices(
    queries_by_category: dict[str, list[str]],
    categories: tuple[str, ...],
    replicates: int,
    seed: int,
) -> list[list[str]]:
    rng = np.random.default_rng(seed)
    samples: list[list[str]] = []
    for _ in range(replicates):
        sample: list[str] = []
        for category in categories:
            query_ids = queries_by_category[category]
            picks = rng.choice(query_ids, size=len(query_ids), replace=True)
            sample.extend(str(query_id) for query_id in picks)
        samples.append(sample)
    return samples


def _ci(values: list[float]) -> dict[str, float]:
    low, high = np.percentile(np.asarray(values, dtype=np.float64), [2.5, 97.5])
    return {"low": float(low), "high": float(high)}


def calculate_metrics(
    manifest: dict[str, Any],
    reviewer_rows: dict[str, list[dict[str, str]]],
    *,
    seed: int = 42,
    replicates: int = 2000,
) -> tuple[dict[str, Any], dict[str, Any]]:
    if replicates < 1:
        raise ValueError("Bootstrap replicates must be positive")
    rows_by_reviewer_query: dict[str, dict[str, list[dict[str, str]]]] = {}
    for reviewer, rows in reviewer_rows.items():
        grouped: dict[str, list[dict[str, str]]] = {}
        for row in rows:
            grouped.setdefault(row["query_id"], []).append(row)
        rows_by_reviewer_query[reviewer] = grouped
    queries = manifest["selected_queries"]
    query_ids = [str(query["query_id"]) for query in queries]
    categories = tuple(LABELS)
    queries_by_category = {
        category: [
            str(query["query_id"])
            for query in queries
            if query["query_category"] == category
        ]
        for category in categories
    }
    if any(len(queries_by_category[category]) != 10 for category in categories):
        raise ValueError("Manifest is not balanced at 10 queries per category")
    per_query: dict[str, dict[str, dict[str, dict[str, float]]]] = {}
    for query_id in query_ids:
        per_query[query_id] = {}
        for reviewer in ("reviewer_1", "reviewer_2"):
            per_query[query_id][reviewer] = query_metrics(
                rows_by_reviewer_query[reviewer][query_id]
            )
    bootstrap_samples = _bootstrap_indices(
        queries_by_category, categories, replicates, seed
    )
    metric_names = ("precision_at_5", "ndcg_at_5", "mrr_at_5")
    method_results: dict[str, Any] = {}
    comparison_results: dict[str, Any] = {}
    for method in METHODS:
        method_results[method] = {}
        for metric in metric_names:
            query_values = {
                query_id: float(np.mean([
                    per_query[query_id][reviewer][method][metric]
                    for reviewer in ("reviewer_1", "reviewer_2")
                ]))
                for query_id in query_ids
            }
            estimate = float(np.mean(list(query_values.values())))
            bootstrapped = [
                float(np.mean([query_values[query_id] for query_id in sample]))
                for sample in bootstrap_samples
            ]
            method_results[method][metric] = {
                "estimate": estimate,
                "ci95_query_stratified_bootstrap": _ci(bootstrapped),
            }
        method_results[method]["recall_at_5"] = {
            "estimate": None,
            "ci95_query_stratified_bootstrap": None,
            "reason": (
                "No complete full-gallery relevance set or defensible denominator "
                "was collected; the judged Top-5 union is not the full relevant set."
            ),
        }
    for method in METHODS:
        if method == "cosine":
            continue
        comparison_results[method] = {}
        for metric in metric_names:
            differences = {
                query_id: float(np.mean([
                    per_query[query_id][reviewer][method][metric]
                    - per_query[query_id][reviewer]["cosine"][metric]
                    for reviewer in ("reviewer_1", "reviewer_2")
                ]))
                for query_id in query_ids
            }
            estimate = float(np.mean(list(differences.values())))
            bootstrap_differences = [
                float(np.mean([differences[query_id] for query_id in sample]))
                for sample in bootstrap_samples
            ]
            comparison_results[method][metric] = {
                "paired_difference_vs_cosine": estimate,
                "ci95_query_stratified_bootstrap": _ci(bootstrap_differences),
                "seed": seed,
                "replicates": replicates,
            }
    output = {
        "query_count": len(query_ids),
        "judgments_per_reviewer": len(reviewer_rows["reviewer_1"]),
        "judgments_total": sum(len(rows) for rows in reviewer_rows.values()),
        "aggregation": (
            "Average the two reviewer-level metric values per query, then macro-average "
            "the 60 query values. Query-stratified bootstrap resamples 10 queries "
            "within each of the six categories."
        ),
        "methods": method_results,
    }
    return output, comparison_results


def _render_reports(
    output_dir: Path,
    manifest: dict[str, Any],
    validations: dict[str, Any],
    metrics: dict[str, Any],
    comparisons: dict[str, Any],
    agreement: dict[str, Any],
    disagreements: list[dict[str, str]],
    seed: int,
    replicates: int,
) -> None:
    payload = {
        "status": "completed_human_evaluation",
        "metrics_source": "two validated independent human review CSVs",
        "category_proxy_metrics_included": False,
        "validation": validations,
        "human_metrics": metrics,
        "method_comparisons_vs_cosine": comparisons,
        "reviewer_agreement": agreement,
        "limitations": [
            "The 60-query sample has 10 queries per category and does not replace a larger evaluation.",
            "NDCG@5 ideal DCG uses the judged union of the three methods' Top-5 result pools.",
            "Recall@5 is unavailable because the full gallery relevance set was not reviewed.",
            "Category-proxy metrics are in the parent evaluation directory and are not human metrics.",
            "Disagreements are reported, not adjudicated or silently resolved.",
        ],
    }
    _write_json(output_dir / "human_evaluation_results.json", payload)
    _write_json(output_dir / "reviewer_agreement.json", agreement)
    summary = [
        "# Stratified FashionCLIP human evaluation",
        "",
        "**Status: completed_human_evaluation**",
        "",
        f"- Evaluation: `{manifest['evaluation_id']}`",
        f"- Benchmark: `{manifest['benchmark_run_id']}`",
        f"- Model revision: `{manifest['model_revision']}`",
        f"- Queries: {metrics['query_count']} (10 per category)",
        f"- Judgments: {metrics['judgments_total']} total; "
        f"{metrics['judgments_per_reviewer']} per reviewer",
        f"- Bootstrap: query-stratified, seed {seed}, {replicates} replicates",
        "- Human metrics and category-proxy metrics are separate.",
        "",
        "| Method | Precision@5 (95% CI) | NDCG@5 (95% CI) | MRR@5 (95% CI) | Recall@5 |",
        "|---|---:|---:|---:|---|",
    ]
    for method in METHODS:
        cells = []
        for metric in ("precision_at_5", "ndcg_at_5", "mrr_at_5"):
            entry = metrics["methods"][method][metric]
            ci = entry["ci95_query_stratified_bootstrap"]
            cells.append(f"{entry['estimate']:.4f} [{ci['low']:.4f}, {ci['high']:.4f}]")
        summary.append(f"| {method} | " + " | ".join(cells) + " | Unavailable |")
    summary.extend([
        "",
        "Recall@5 is unavailable because the complete gallery relevance set was not collected.",
        "",
        f"Reviewer raw agreement: {agreement['raw_agreement']:.1%}; "
        f"binary Cohen's kappa: {agreement['cohen_kappa_binary']}; "
        f"quadratic-weighted ordinal kappa: {agreement['quadratic_weighted_kappa_ordinal']}.",
        f"Unresolved disagreement pairs: {agreement['disagreement_count']}.",
        "",
        "Category-proxy results are reported separately in the parent directory. "
        "No final method-selection recommendation is generated automatically.",
    ])
    (output_dir / "human_evaluation_summary.md").write_text(
        "\n".join(summary) + "\n", encoding="utf-8"
    )
    comparison_lines = [
        "# Paired retrieval-method comparison",
        "",
        "Positive values favor the named alternative over cosine; intervals are "
        "paired and query-stratified. Treat results as exploratory for this sample.",
        "",
        "| Method | Metric | Difference vs cosine | 95% CI |",
        "|---|---|---:|---:|",
    ]
    for method, method_data in comparisons.items():
        for metric, values in method_data.items():
            ci = values["ci95_query_stratified_bootstrap"]
            comparison_lines.append(
                f"| {method} | {metric} | {values['paired_difference_vs_cosine']:.4f} "
                f"| [{ci['low']:.4f}, {ci['high']:.4f}] |"
            )
    (output_dir / "method_comparison.md").write_text(
        "\n".join(comparison_lines) + "\n", encoding="utf-8"
    )
    agreement_lines = [
        "# Inter-reviewer agreement",
        "",
        f"- Judged unique query/result pairs: {agreement['judged_pairs']}",
        f"- Raw four-level agreement: {agreement['raw_agreement']:.4f}",
        f"- Binary agreement: {agreement['binary_agreement']:.4f}",
        f"- Cohen's kappa (binary): {agreement['cohen_kappa_binary']}",
        f"- Quadratic-weighted kappa (ordinal): "
        f"{agreement['quadratic_weighted_kappa_ordinal']}",
        f"- Disagreement cases: {agreement['disagreement_count']}",
        "",
        "Disagreements remain unadjudicated in `disagreement_cases.csv`.",
    ]
    (output_dir / "reviewer_agreement.md").write_text(
        "\n".join(agreement_lines) + "\n", encoding="utf-8"
    )
    with (output_dir / "disagreement_cases.csv").open(
        "x", newline="", encoding="utf-8"
    ) as stream:
        fields: list[str] = [
            "task", "query_id", "result_id", "ranking_positions",
            "reviewer_1_judgment", "reviewer_2_judgment",
            "reviewer_1_comment", "reviewer_2_comment",
        ]
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader()
        writer.writerows(disagreements)
    _write_json(output_dir / "evaluation_metadata.json", {
        "evaluation_id": manifest["evaluation_id"],
        "benchmark_run_id": manifest["benchmark_run_id"],
        "model_revision": manifest["model_revision"],
        "scored_utc": datetime.now(timezone.utc).isoformat(),
        "bootstrap_seed": seed,
        "bootstrap_replicates": replicates,
        "review_validation": validations,
        "recall_at_5": "unavailable_without complete full-gallery relevance set",
        "human_metrics_are_separate_from_category_proxies": True,
    })


def score(
    evaluation_dir: Path,
    *,
    seed: int = 42,
    replicates: int = 2000,
) -> dict[str, Any]:
    evaluation_dir = _inside_package(evaluation_dir, "Evaluation directory")
    manifest_path = evaluation_dir / "review_manifest.json"
    if not manifest_path.is_file():
        raise FileNotFoundError(f"Missing review manifest: {manifest_path}")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if manifest.get("status") != "awaiting_human_judgments":
        raise ValueError("Review manifest is not an awaiting-human-judgments package")
    expected_rows = manifest.get("records")
    if not isinstance(expected_rows, list) or not expected_rows:
        raise ValueError("Review manifest has no expected judgment records")
    reviewer_rows: dict[str, list[dict[str, str]]] = {}
    validations: dict[str, Any] = {}
    schema_errors: dict[str, list[str]] = {}
    for reviewer_id in ("reviewer_1", "reviewer_2"):
        path = evaluation_dir / reviewer_id / f"{reviewer_id}.csv"
        rows, errors = _read_submission(path)
        reviewer_rows[reviewer_id] = rows
        validation = validate_submission(expected_rows, rows, reviewer_id)
        validation["schema_errors"] = errors
        validation["valid"] = validation["valid"] and not errors
        validations[reviewer_id] = validation
        if errors:
            schema_errors[reviewer_id] = errors
    if not all(validation["valid"] for validation in validations.values()):
        raise ValueError(json.dumps({
            "status": "awaiting_human_judgments",
            "validation": validations,
        }, ensure_ascii=False))
    agreement, disagreements = _agreement(expected_rows, reviewer_rows)
    metrics, comparisons = calculate_metrics(
        manifest, reviewer_rows, seed=seed, replicates=replicates
    )
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    output_dir = evaluation_dir / f"scored_{stamp}"
    output_dir.mkdir(exist_ok=False)
    _render_reports(
        output_dir, manifest, validations, metrics, comparisons, agreement,
        disagreements, seed, replicates,
    )
    return {
        "status": "completed_human_evaluation",
        "output_directory": str(output_dir),
        "query_count": metrics["query_count"],
        "judgments_per_reviewer": metrics["judgments_per_reviewer"],
        "disagreement_count": agreement["disagreement_count"],
        "recall_at_5": "unavailable",
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Validate complete independent human reviews and score the stratified sample"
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
