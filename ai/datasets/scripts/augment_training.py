from __future__ import annotations

import argparse
import hashlib
import json
import random
from pathlib import Path
from typing import TypedDict

import numpy as np
import PIL
from PIL import Image, ImageEnhance, ImageFilter

from map_source_to_app_labels import SOURCE_TO_APP_LABEL


class AugmentationConfig(TypedDict):
    horizontal_flip_probability: float
    rotation_degrees: list[float]
    translation_fraction: float
    brightness_factor: list[float]
    contrast_factor: list[float]
    saturation_factor: list[float]
    blur_probability: float
    blur_radius: list[float]
    noise_probability: float
    noise_standard_deviation: int
    noise_blend: float
    random_crop: bool
    jpeg_quality: int


class AugmentationRow(TypedDict):
    source: str
    output: str
    app_label: str
    seed: int
    source_sha256: str
    output_sha256: str


AUGMENTATION_CONFIG: AugmentationConfig = {
    "horizontal_flip_probability": 0.5,
    "rotation_degrees": [-10, 10],
    "translation_fraction": 0.05,
    "brightness_factor": [0.85, 1.15],
    "contrast_factor": [0.85, 1.15],
    "saturation_factor": [0.90, 1.10],
    "blur_probability": 0.15,
    "blur_radius": [0.1, 0.8],
    "noise_probability": 0.15,
    "noise_standard_deviation": 8,
    "noise_blend": 0.04,
    "random_crop": False,
    "jpeg_quality": 95,
}


def _sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as file:
        for chunk in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _background_color(image: Image.Image) -> tuple[int, int, int]:
    points = [
        (0, 0),
        (image.width - 1, 0),
        (0, image.height - 1),
        (image.width - 1, image.height - 1),
    ]
    corners: list[tuple[int, int, int]] = []
    for point in points:
        pixel = image.getpixel(point)
        if not isinstance(pixel, tuple) or len(pixel) != 3:
            raise ValueError("Expected RGB pixels when estimating the background")
        corners.append((int(pixel[0]), int(pixel[1]), int(pixel[2])))
    return (
        sum(pixel[0] for pixel in corners) // len(corners),
        sum(pixel[1] for pixel in corners) // len(corners),
        sum(pixel[2] for pixel in corners) // len(corners),
    )


def augment(
    path: Path,
    output: Path,
    source_relative: Path,
    output_relative: Path,
    app_label: str,
    seed: int,
) -> AugmentationRow:
    rng = random.Random(seed)
    with Image.open(path) as source:
        image = source.convert("RGB")
        background = _background_color(image)
        if rng.random() < AUGMENTATION_CONFIG["horizontal_flip_probability"]:
            image = image.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        max_x = round(image.width * AUGMENTATION_CONFIG["translation_fraction"])
        max_y = round(image.height * AUGMENTATION_CONFIG["translation_fraction"])
        translate_x = rng.randint(-max_x, max_x)
        translate_y = rng.randint(-max_y, max_y)
        image = image.transform(
            image.size,
            Image.Transform.AFFINE,
            (1, 0, -translate_x, 0, 1, -translate_y),
            resample=Image.Resampling.BICUBIC,
            fillcolor=background,
        )
        angle = rng.uniform(*AUGMENTATION_CONFIG["rotation_degrees"])
        image = image.rotate(
            angle,
            resample=Image.Resampling.BICUBIC,
            fillcolor=background,
        )
        image = ImageEnhance.Brightness(image).enhance(
            rng.uniform(*AUGMENTATION_CONFIG["brightness_factor"])
        )
        image = ImageEnhance.Contrast(image).enhance(
            rng.uniform(*AUGMENTATION_CONFIG["contrast_factor"])
        )
        image = ImageEnhance.Color(image).enhance(
            rng.uniform(*AUGMENTATION_CONFIG["saturation_factor"])
        )
        if rng.random() < AUGMENTATION_CONFIG["blur_probability"]:
            image = image.filter(
                ImageFilter.GaussianBlur(
                    radius=rng.uniform(*AUGMENTATION_CONFIG["blur_radius"])
                )
            )
        if rng.random() < AUGMENTATION_CONFIG["noise_probability"]:
            noise = np.random.default_rng(seed).normal(
                0,
                AUGMENTATION_CONFIG["noise_standard_deviation"],
                size=(image.height, image.width, 3),
            )
            pixels = np.asarray(image, dtype=np.float32)
            noisy_pixels = np.clip(pixels + noise, 0, 255).astype(np.uint8)
            noise_image = Image.fromarray(noisy_pixels)
            image = Image.blend(
                image, noise_image, AUGMENTATION_CONFIG["noise_blend"]
            )
        output.parent.mkdir(parents=True, exist_ok=True)
        image.save(output, quality=AUGMENTATION_CONFIG["jpeg_quality"])
    return {
        "source": source_relative.as_posix(),
        "output": output_relative.as_posix(),
        "app_label": app_label,
        "seed": seed,
        "source_sha256": _sha256(path),
        "output_sha256": _sha256(output),
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("source_train", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()
    source_root = args.source_train.resolve()
    output_root = args.output.resolve()
    if not source_root.is_dir():
        parser.error("source_train must be an existing directory")
    if source_root.name.lower() != "train":
        parser.error("source_train must be the training split directory")
    if source_root == output_root or source_root in output_root.parents:
        parser.error("output must not be inside the source training split")
    if output_root.exists() and any(output_root.iterdir()):
        parser.error("output must be empty to avoid mixing augmentation runs")

    source_files = [
        path
        for path in sorted(source_root.rglob("*"))
        if path.is_file() and path.suffix.lower() in {".jpg", ".jpeg", ".png", ".webp"}
    ]
    if not source_files:
        parser.error("source_train contains no supported image files")

    planned: list[tuple[Path, Path, Path, str, int]] = []
    seen_outputs: set[Path] = set()
    for path in source_files:
        source_relative = path.relative_to(source_root)
        source_label = source_relative.parts[0]
        app_label = SOURCE_TO_APP_LABEL.get(source_label)
        if app_label is None:
            parser.error(f"no app-label mapping for source class {source_label!r}")
        output_relative = Path(app_label, *source_relative.parts[1:])
        if output_relative in seen_outputs:
            parser.error(f"multiple source images map to {output_relative.as_posix()}")
        seen_outputs.add(output_relative)
        sample_seed = (
            args.seed
            + int.from_bytes(
                hashlib.sha256(source_relative.as_posix().encode("utf-8")).digest()[:8],
                "big",
            )
        ) % (2**32)
        planned.append((path, source_relative, output_relative, app_label, sample_seed))

    rows = [
        augment(
            path,
            output_root / output_relative,
            source_relative,
            output_relative,
            app_label,
            sample_seed,
        )
        for path, source_relative, output_relative, app_label, sample_seed in planned
    ]

    class_counts: dict[str, int] = {}
    source_class_counts: dict[str, int] = {}
    for row in rows:
        app_label = row["app_label"]
        source_label = Path(row["source"]).parts[0]
        class_counts[app_label] = class_counts.get(app_label, 0) + 1
        source_class_counts[source_label] = source_class_counts.get(source_label, 0) + 1
    manifest = {
        "seed": args.seed,
        "seed_method": "base seed plus first 64 bits of SHA-256(relative path), modulo 2^32",
        "source": args.source_train.as_posix(),
        "output": args.output.as_posix(),
        "original_count": len(rows),
        "count": len(rows),
        "class_counts": dict(sorted(class_counts.items())),
        "source_class_counts": dict(sorted(source_class_counts.items())),
        "augmentation_config": AUGMENTATION_CONFIG,
        "library_versions": {"pillow": PIL.__version__, "numpy": np.__version__},
        "rows": rows,
        "scope": "training data only",
    }
    output_root.mkdir(parents=True, exist_ok=True)
    (output_root / "augmentation_manifest.json").write_text(
        json.dumps(manifest, indent=2),
        encoding="utf-8",
    )
    print(
        json.dumps(
            {
                "count": len(rows),
                "class_counts": manifest["class_counts"],
                "scope": "training data only",
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
