from __future__ import annotations

import argparse
import json
from collections import defaultdict
from pathlib import Path

from PIL import Image


def average_hash(path: Path, size: int = 8) -> str:
    with Image.open(path) as image:
        grayscale = image.convert("L").resize((size, size), Image.Resampling.LANCZOS)
        pixels = list(grayscale.getdata())
    average = sum(pixels) / len(pixels)
    return "".join("1" if value >= average else "0" for value in pixels)


def hamming(left: str, right: str) -> int:
    return sum(a != b for a, b in zip(left, right))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("root", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--threshold", type=int, default=5)
    args = parser.parse_args()

    hashes: dict[str, list[str]] = defaultdict(list)
    failed: list[str] = []
    for path in sorted(args.root.rglob("*")):
        if path.is_file() and path.suffix.lower() in {".jpg", ".jpeg", ".png", ".webp"}:
            try:
                hashes[average_hash(path)].append(path.as_posix())
            except Exception:
                failed.append(path.as_posix())

    near_duplicates = []
    entries = [(digest, paths) for digest, paths in hashes.items()]
    for index, (left_hash, left_paths) in enumerate(entries):
        for right_hash, right_paths in entries[index + 1 :]:
            if hamming(left_hash, right_hash) <= args.threshold:
                near_duplicates.append({
                    "left": left_paths,
                    "right": right_paths,
                    "hamming_distance": hamming(left_hash, right_hash),
                })

    report = {
        "root": str(args.root),
        "threshold": args.threshold,
        "unreadable": failed,
        "near_duplicate_groups": len(near_duplicates),
        "near_duplicates": near_duplicates,
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps({
        "unreadable": len(failed),
        "near_duplicate_groups": len(near_duplicates),
    }, indent=2))


if __name__ == "__main__":
    main()
