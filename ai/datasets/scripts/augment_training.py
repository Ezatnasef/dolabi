from __future__ import annotations

import argparse
import json
import random
from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter


def augment(path: Path, output: Path, seed: int) -> dict:
    random.seed(seed)
    rng = random.Random(seed)
    with Image.open(path) as source:
        image = source.convert("RGB")
        if rng.random() < 0.5:
            image = image.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        angle = rng.uniform(-10, 10)
        image = image.rotate(angle, resample=Image.Resampling.BICUBIC)
        image = ImageEnhance.Brightness(image).enhance(rng.uniform(0.85, 1.15))
        image = ImageEnhance.Contrast(image).enhance(rng.uniform(0.85, 1.15))
        image = ImageEnhance.Color(image).enhance(rng.uniform(0.90, 1.10))
        if rng.random() < 0.15:
            image = image.filter(ImageFilter.GaussianBlur(radius=rng.uniform(0.1, 0.8)))
        output.parent.mkdir(parents=True, exist_ok=True)
        image.save(output, quality=95)
    return {"source": path.as_posix(), "output": output.as_posix(), "seed": seed}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("source_train", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()
    rows = []
    for path in sorted(args.source_train.rglob("*")):
        if path.is_file() and path.suffix.lower() in {".jpg", ".jpeg", ".png", ".webp"}:
            relative = path.relative_to(args.source_train)
            output = args.output / relative
            rows.append(augment(path, output, args.seed))
    manifest = {
        "seed": args.seed,
        "source": str(args.source_train),
        "output": str(args.output),
        "count": len(rows),
        "rows": rows,
        "scope": "training data only",
    }
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / "augmentation_manifest.json").write_text(
        json.dumps(manifest, indent=2),
        encoding="utf-8",
    )
    print(json.dumps({"count": len(rows), "scope": "training data only"}, indent=2))


if __name__ == "__main__":
    main()
