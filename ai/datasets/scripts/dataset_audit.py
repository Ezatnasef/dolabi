from __future__ import annotations

import argparse
import hashlib
import json
from collections import Counter, defaultdict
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


def audit(root: Path) -> dict:
    files = sorted(
        path
        for path in root.rglob("*")
        if path.is_file() and path.suffix.lower() in {".jpg", ".jpeg", ".png", ".webp"}
    )
    hashes: dict[str, list[str]] = defaultdict(list)
    dimensions: Counter[str] = Counter()
    labels: Counter[str] = Counter()
    corrupt: list[str] = []
    unsupported: list[str] = []
    for path in files:
        relative = path.as_posix()
        try:
            with Image.open(path) as image:
                image.verify()
            with Image.open(path) as image:
                dimensions[f"{image.width}x{image.height}"] += 1
                if image.mode not in {"RGB", "RGBA", "L"}:
                    unsupported.append(relative)
        except Exception:
            corrupt.append(relative)
            continue
        label = path.parent.name
        if label in APP_LABELS:
            labels[label] += 1
        hashes[sha256(path)].append(relative)

    duplicates = {
        digest: paths for digest, paths in hashes.items() if len(paths) > 1
    }
    return {
        "root": str(root),
        "total_image_files": len(files),
        "valid_images": len(files) - len(corrupt),
        "corrupt_images": corrupt,
        "unsupported_modes": unsupported,
        "class_counts": dict(sorted(labels.items())),
        "dimension_counts": dict(dimensions),
        "exact_duplicate_groups": len(duplicates),
        "exact_duplicate_files": sum(len(paths) for paths in duplicates.values()),
        "duplicates": duplicates,
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("root", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    report = audit(args.root)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
