import argparse
import random
import shutil
from pathlib import Path

from PIL import Image, ImageEnhance, ImageOps


SEED = 42
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}


def augment(source: Path, destination: Path, index: int, rng: random.Random) -> None:
    with Image.open(source) as image:
        image = image.convert("RGB")
        if rng.random() < 0.5:
            image = ImageOps.mirror(image)
        if rng.random() < 0.7:
            image = ImageEnhance.Brightness(image).enhance(
                rng.uniform(0.85, 1.15)
            )
        if rng.random() < 0.7:
            image = ImageEnhance.Contrast(image).enhance(rng.uniform(0.85, 1.15))
        image.save(destination / f"aug_{index:05d}.jpg", quality=92)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--target-per-class", type=int, default=600)
    args = parser.parse_args()

    rng = random.Random(SEED)
    for split in ("train", "validation"):
        for class_dir in (args.source / split).iterdir():
            if not class_dir.is_dir():
                continue
            images = [
                image
                for image in class_dir.iterdir()
                if image.suffix.lower() in IMAGE_EXTENSIONS
            ]
            destination = args.output / split / class_dir.name
            destination.mkdir(parents=True, exist_ok=True)
            if split == "validation":
                for image in images:
                    shutil.copy2(image, destination / image.name)
                continue

            selected = list(images)
            for image in selected:
                shutil.copy2(image, destination / image.name)
            while len(selected) < args.target_per_class:
                source = rng.choice(images)
                augment(source, destination, len(selected), rng)
                selected.append(source)


if __name__ == "__main__":
    main()
