from __future__ import annotations

import argparse
import hashlib
import json
import random
from pathlib import Path

from PIL import Image


APP_LABELS = {
    "tops",
    "bottoms",
    "dresses",
    "outerwear",
    "shoes",
    "accessories",
}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as file:
        for chunk in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--train", type=float, default=0.70)
    parser.add_argument("--validation", type=float, default=0.15)
    args = parser.parse_args()
    if args.train + args.validation >= 1:
        raise ValueError("train + validation must be less than 1")

    random.seed(args.seed)
    rows = []
    for label in sorted(APP_LABELS):
        candidates = [
            path
            for path in sorted(args.source.rglob("*"))
            if path.is_file()
            and path.suffix.lower() in {".jpg", ".jpeg", ".png", ".webp"}
            and path.parent.name == label
            and "test" not in path.parts
        ]
        random.shuffle(candidates)
        train_end = int(len(candidates) * args.train)
        validation_end = train_end + int(len(candidates) * args.validation)
        for index, path in enumerate(candidates):
            split = "train" if index < train_end else "validation" if index < validation_end else "test"
            try:
                with Image.open(path) as image:
                    width, height = image.size
                    image.verify()
            except Exception:
                continue
            rows.append({
                "path": path.as_posix(),
                "label": label,
                "split": split,
                "sha256": sha256(path),
                "width": width,
                "height": height,
            })

    counts: dict[str, dict[str, int]] = {}
    for row in rows:
        counts.setdefault(row["split"], {}).setdefault(row["label"], 0)
        counts[row["split"]][row["label"]] += 1

    report = {
        "seed": args.seed,
        "source": str(args.source),
        "split_ratios": {
            "train": args.train,
            "validation": args.validation,
            "test": 1 - args.train - args.validation,
        },
        "counts": counts,
        "rows": rows,
        "note": "This script is not the production holdout and must be run only on the explicit source tree.",
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps({"rows": len(rows), "counts": counts}, indent=2))


if __name__ == "__main__":
    main()
