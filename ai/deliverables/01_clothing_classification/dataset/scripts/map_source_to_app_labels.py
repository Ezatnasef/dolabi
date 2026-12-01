from __future__ import annotations

import argparse
import csv
import json
from collections import Counter
from pathlib import Path


SOURCE_TO_APP_LABEL = {
    "dress": "dresses",
    "hat": "accessories",
    "longsleeve": "tops",
    "outwear": "outerwear",
    "pants": "bottoms",
    "shirt": "tops",
    "shoes": "shoes",
    "shorts": "bottoms",
    "skirt": "bottoms",
    "t-shirt": "tops",
}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("source_splits", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    counts = {split: Counter() for split in ("train", "validation", "test")}
    rows = []
    for split in counts:
        split_dir = args.source_splits / split
        for source_dir in sorted(split_dir.iterdir()) if split_dir.is_dir() else []:
            if not source_dir.is_dir():
                continue
            app_label = SOURCE_TO_APP_LABEL.get(source_dir.name)
            if app_label is None:
                continue
            for path in sorted(source_dir.rglob("*")):
                if path.is_file() and path.suffix.lower() in {".jpg", ".jpeg", ".png", ".webp"}:
                    counts[split][app_label] += 1
                    rows.append({
                        "path": path.as_posix(),
                        "source_label": source_dir.name,
                        "app_label": app_label,
                        "split": split,
                    })

    report = {
        "mapping": SOURCE_TO_APP_LABEL,
        "counts": {split: dict(counter) for split, counter in counts.items()},
        "total_rows": len(rows),
        "rows": rows,
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report["counts"], indent=2))


if __name__ == "__main__":
    main()
