import argparse
import shutil
from pathlib import Path


MAPPING = {
    "t-shirt": "tops",
    "shirt": "tops",
    "longsleeve": "tops",
    "pants": "bottoms",
    "shorts": "bottoms",
    "skirt": "bottoms",
    "dress": "dresses",
    "outwear": "outerwear",
    "shoes": "shoes",
    "hat": "accessories",
}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    for split in ("train", "validation"):
        for source_label, target_label in MAPPING.items():
            source_dir = args.source / split / source_label
            target_dir = args.output / split / target_label
            if not source_dir.is_dir():
                raise FileNotFoundError(source_dir)
            target_dir.mkdir(parents=True, exist_ok=True)
            for image in source_dir.iterdir():
                if image.is_file():
                    destination = target_dir / f"{source_label}_{image.name}"
                    if not destination.exists():
                        shutil.copy2(image, destination)


if __name__ == "__main__":
    main()
