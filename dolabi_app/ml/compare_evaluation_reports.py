"""Compare two recommendation evaluation JSON reports without filling missing metrics."""

from __future__ import annotations

import argparse
import csv
import json
from pathlib import Path


def _metrics(report: dict) -> dict[str, float | int | None]:
    result = dict(report.get("ranking", {}))
    result["outfit_compatibility_accuracy"] = report.get("outfit_compatibility", {}).get("accuracy")
    for key in ("top3_acceptance_rate", "repetition_rate", "latency_ms_mean", "latency_ms_p95"):
        result[key] = report.get(key)
    return result


def compare(baseline: dict, candidate: dict) -> list[dict[str, object]]:
    left = _metrics(baseline)
    right = _metrics(candidate)
    rows = []
    for metric in sorted(set(left) | set(right)):
        base = left.get(metric)
        new = right.get(metric)
        delta = float(new) - float(base) if base is not None and new is not None else None
        rows.append(
            {
                "metric": metric,
                "baseline": base,
                "candidate": new,
                "delta": delta,
                "status": "compared" if delta is not None else "pending",
            }
        )
    return rows


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, required=True)
    parser.add_argument("--candidate", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=Path("comparison.csv"))
    args = parser.parse_args()
    baseline = json.loads(args.baseline.read_text(encoding="utf-8"))
    candidate = json.loads(args.candidate.read_text(encoding="utf-8"))
    rows = compare(baseline, candidate)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(file, fieldnames=["metric", "baseline", "candidate", "delta", "status"])
        writer.writeheader()
        writer.writerows(rows)
    print(f"Wrote {len(rows)} metric comparisons to {args.output}")


if __name__ == "__main__":
    main()
