"""Evaluate ranked outfit candidates against independent human annotations."""

from __future__ import annotations

import argparse
import csv
import json
import math
import statistics
import time
import xml.sax.saxutils as xml_escape
from collections import defaultdict
from pathlib import Path
from typing import Any


SEED = 20261106
K = 3


def ranking_metrics(ranked_relevance: list[int], k: int = K) -> dict[str, float | None]:
    if k <= 0:
        raise ValueError("k must be positive")
    if not ranked_relevance:
        return {
            f"precision_at_{k}": None,
            f"recall_at_{k}": None,
            f"ndcg_at_{k}": None,
            f"hit_rate_at_{k}": None,
            "mrr": None,
        }
    relevant = [max(0, int(value)) for value in ranked_relevance]
    top = relevant[:k]
    hits = sum(value > 0 for value in top)
    total_relevant = sum(value > 0 for value in relevant)
    precision = hits / k
    recall = hits / total_relevant if total_relevant else None
    dcg = sum((2**value - 1) / math.log2(index + 2) for index, value in enumerate(top))
    ideal = sorted(relevant, reverse=True)[:k]
    idcg = sum((2**value - 1) / math.log2(index + 2) for index, value in enumerate(ideal))
    first_relevant = next((index + 1 for index, value in enumerate(relevant) if value > 0), None)
    return {
        f"precision_at_{k}": precision,
        f"recall_at_{k}": recall,
        f"ndcg_at_{k}": dcg / idcg if idcg else None,
        f"hit_rate_at_{k}": float(hits > 0),
        "mrr": 1 / first_relevant if first_relevant else 0.0,
    }


def binary_metrics(predicted: list[bool], actual: list[bool]) -> dict[str, float | int | None]:
    if len(predicted) != len(actual):
        raise ValueError("predicted and actual lengths differ")
    if not actual:
        return {"count": 0, "accuracy": None}
    return {
        "count": len(actual),
        "accuracy": sum(p == a for p, a in zip(predicted, actual)) / len(actual),
    }


def _mean(values: list[float | None]) -> float | None:
    usable = [value for value in values if value is not None]
    return statistics.fmean(usable) if usable else None


def evaluate_rows(rows: list[dict[str, Any]], *, split: str = "test", k: int = K) -> dict[str, Any]:
    evaluated = [
        row for row in rows
        if row.get("split") == split
        and row.get("human_relevance") not in (None, "")
        and row.get("score") not in (None, "")
    ]
    query_rows: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for row in evaluated:
        query_rows[str(row["query_id"])].append(row)

    per_query: dict[str, dict[str, Any]] = {}
    for query_id, candidates in query_rows.items():
        ranked = sorted(candidates, key=lambda row: (-float(row["score"]), str(row["candidate_id"])))
        metrics = ranking_metrics([int(row["human_relevance"]) for row in ranked], k)
        metrics["occasion"] = candidates[0].get("occasion", "unknown")
        metrics["weather"] = candidates[0].get("weather", "unknown")
        per_query[query_id] = metrics

    rankings = list(per_query.values())
    metric_names = [f"precision_at_{k}", f"recall_at_{k}", f"ndcg_at_{k}", f"hit_rate_at_{k}", "mrr"]
    aggregate = {name: _mean([row[name] for row in rankings]) for name in metric_names}
    relevance = [int(row["human_relevance"]) for row in evaluated]
    compatibility_rows = [
        row for row in evaluated
        if row.get("human_compatible") not in (None, "")
        and row.get("compatibility_score") not in (None, "")
    ]
    threshold = None
    compatibility = {"count": 0, "accuracy": None}
    if compatibility_rows:
        calibration = [
            float(row["compatibility_score"]) for row in rows
            if row.get("split") == "validation"
            and row.get("human_compatible") not in (None, "")
            and row.get("compatibility_score") not in (None, "")
        ]
        if not calibration:
            compatibility = {
                "count": len(compatibility_rows),
                "accuracy": None,
                "reason": "validation annotations required to calibrate threshold",
            }
        else:
            calibration_rows = [
                row for row in rows
                if row.get("split") == "validation"
                and row.get("human_compatible") not in (None, "")
                and row.get("compatibility_score") not in (None, "")
            ]
            threshold = _best_threshold(
                [float(row["compatibility_score"]) for row in calibration_rows],
                [str(row["human_compatible"]).lower() == "true" for row in calibration_rows],
            )
            compatibility = binary_metrics(
                [float(row["compatibility_score"]) >= threshold for row in compatibility_rows],
                [str(row["human_compatible"]).lower() == "true" for row in compatibility_rows],
            )

    per_occasion = _group_metrics(rankings, "occasion", metric_names)
    per_weather = _group_metrics(rankings, "weather", metric_names)
    accepted = [value for value in relevance if value >= 2]
    acceptance = sum(value >= 2 for value in relevance) / len(relevance) if relevance else None
    repeated = [
        row for row in evaluated
        if row.get("repeated") not in (None, "")
    ]
    repetition_rate = (
        sum(str(row["repeated"]).lower() == "true" for row in repeated) / len(repeated)
        if repeated else None
    )
    latencies = [
        float(row["latency_ms"]) for row in evaluated
        if row.get("latency_ms") not in (None, "")
    ]
    return {
        "status": "complete" if evaluated else "blocked_missing_human_labels_or_scores",
        "split": split,
        "seed": SEED,
        "k": k,
        "evaluated_candidates": len(evaluated),
        "evaluated_queries": len(query_rows),
        "ranking": aggregate,
        "outfit_compatibility": {**compatibility, "validation_calibrated_threshold": threshold},
        "top3_acceptance_rate": acceptance,
        "repetition_rate": repetition_rate,
        "latency_ms_mean": statistics.fmean(latencies) if latencies else None,
        "latency_ms_p95": _percentile(latencies, 0.95),
        "per_occasion": per_occasion,
        "per_weather": per_weather,
        "limitations": [
            "No metrics are reported as zero when labels or predictions are missing.",
            "Compatibility threshold is selected on validation data only.",
            "Top-3 acceptance uses human relevance >= 2 on a 0..3 rubric.",
        ],
    }


def _best_threshold(scores: list[float], labels: list[bool]) -> float:
    if len(scores) != len(labels) or not scores:
        raise ValueError("threshold calibration requires validation scores and labels")
    candidates = sorted(set(scores))
    return max(
        candidates,
        key=lambda threshold: (
            sum((score >= threshold) == label for score, label in zip(scores, labels)) / len(labels),
            -threshold,
        ),
    )


def _group_metrics(
    rankings: list[dict[str, Any]], field: str, metrics: list[str]
) -> dict[str, dict[str, float | int | None]]:
    groups: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for row in rankings:
        groups[str(row[field])].append(row)
    return {
        group: {
            "queries": len(group_rows),
            **{metric: _mean([row[metric] for row in group_rows]) for metric in metrics},
        }
        for group, group_rows in sorted(groups.items())
    }


def _percentile(values: list[float], percentile: float) -> float | None:
    if not values:
        return None
    ordered = sorted(values)
    index = min(len(ordered) - 1, math.ceil(percentile * len(ordered)) - 1)
    return ordered[index]


def write_reports(
    report: dict[str, Any],
    output_json: Path,
    comparison_csv: Path,
    chart_svg: Path,
    model_name: str,
) -> None:
    output_json.parent.mkdir(parents=True, exist_ok=True)
    output_json.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    ranking = report["ranking"]
    metrics = {
        **ranking,
        "outfit_compatibility_accuracy": report["outfit_compatibility"].get("accuracy"),
        "top3_acceptance_rate": report["top3_acceptance_rate"],
        "repetition_rate": report["repetition_rate"],
        "latency_ms_mean": report["latency_ms_mean"],
        "latency_ms_p95": report["latency_ms_p95"],
    }
    with comparison_csv.open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(
            file,
            fieldnames=["metric", "current_recommender", "candidate_model", "delta", "status"],
        )
        writer.writeheader()
        for metric, value in metrics.items():
            writer.writerow(
                {
                    "metric": metric,
                    "current_recommender": value if model_name == "current_recommender" else "",
                    "candidate_model": value if model_name != "current_recommender" else "",
                    "delta": "",
                    "status": "pending" if value is None else report["status"],
                }
            )
    bars = []
    selected = ("precision_at_3", "recall_at_3", "ndcg_at_3", "hit_rate_at_3")
    for index, metric in enumerate(selected):
        value = ranking.get(metric)
        label = xml_escape.escape(metric.replace("_", " "))
        if value is None:
            bars.append(f'<text x="20" y="{70 + index * 42}" font-size="14">{label}: pending annotations</text>')
        else:
            width = max(0, min(1, float(value))) * 380
            bars.append(
                f'<text x="20" y="{70 + index * 42}" font-size="14">{label}</text>'
                f'<rect x="220" y="{53 + index * 42}" width="{width:.1f}" height="22" fill="#4f46e5"/>'
                f'<text x="{225 + width:.1f}" y="{70 + index * 42}" font-size="12">{float(value):.3f}</text>'
            )
    chart_svg.parent.mkdir(parents=True, exist_ok=True)
    chart_svg.write_text(
        '<svg xmlns="http://www.w3.org/2000/svg" width="680" height="250">'
        '<text x="20" y="28" font-size="18">Dolabi recommendation evaluation</text>'
        f'<text x="20" y="48" font-size="12">{xml_escape.escape(model_name)} · {xml_escape.escape(report["status"])}</text>'
        f'{"".join(bars)}</svg>\n',
        encoding="utf-8",
    )


def _read_csv(path: Path) -> list[dict[str, Any]]:
    with path.open(newline="", encoding="utf-8-sig") as file:
        return list(csv.DictReader(file))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--annotations", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=Path("reports/recommendation-evaluation.json"))
    parser.add_argument("--model-name", default="current_recommender")
    parser.add_argument("--split", default="test", choices=("train", "validation", "test"))
    parser.add_argument("--predictions", type=Path)
    args = parser.parse_args()
    rows = _read_csv(args.annotations)
    if args.predictions:
        prediction_rows = _read_csv(args.predictions)
        predictions = {
            (row["candidate_id"], row.get("model", args.model_name)): row
            for row in prediction_rows
        }
        merged = []
        for row in rows:
            prediction = predictions.get((row["pair_id"], args.model_name))
            if prediction:
                row = {**row, **prediction}
            merged.append(row)
        rows = merged
    report = evaluate_rows(rows, split=args.split)
    report["model"] = args.model_name
    report["generated_at_unix"] = time.time()
    write_reports(
        report,
        args.output,
        args.output.with_name("comparison.csv"),
        args.output.with_name("comparison.svg"),
        args.model_name,
    )
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
