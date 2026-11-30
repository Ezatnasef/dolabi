import argparse
import json
from pathlib import Path

import numpy as np
import tensorflow as tf


LABELS = (
    "tops",
    "bottoms",
    "dresses",
    "outerwear",
    "shoes",
    "accessories",
)
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}


def image_files(dataset: Path):
    for label_index, label in enumerate(LABELS):
        class_dir = dataset / label
        if not class_dir.is_dir():
            raise FileNotFoundError(class_dir)
        for path in sorted(class_dir.iterdir()):
            if path.is_file() and path.suffix.lower() in IMAGE_EXTENSIONS:
                yield path, label_index


def preprocess(
    path: Path, input_dtype: np.dtype, image_size: tuple[int, int]
) -> np.ndarray:
    encoded = tf.io.read_file(str(path))
    image = tf.io.decode_image(encoded, channels=3, expand_animations=False)
    image = tf.image.resize(image, image_size)
    # MobileNetV3 includes its preprocessing layer in this exported model and
    # therefore expects RGB pixels in the original 0..255 range.
    values = image.numpy().astype(np.float32)
    values = np.expand_dims(values, axis=0)
    return values.astype(input_dtype)


def evaluate(model_path: Path, dataset: Path) -> dict:
    interpreter = tf.lite.Interpreter(model_path=str(model_path))
    interpreter.allocate_tensors()
    input_details = interpreter.get_input_details()[0]
    output_details = interpreter.get_output_details()[0]
    input_shape = tuple(input_details["shape"])
    if len(input_shape) != 4 or input_shape[0] != 1 or input_shape[3] != 3:
        raise ValueError(f"Unexpected model input shape: {input_shape}")
    image_size = (input_shape[1], input_shape[2])

    confusion = np.zeros((len(LABELS), len(LABELS)), dtype=np.int64)
    for path, expected in image_files(dataset):
        input_data = preprocess(path, input_details["dtype"], image_size)
        interpreter.set_tensor(input_details["index"], input_data)
        interpreter.invoke()
        output = interpreter.get_tensor(output_details["index"])[0]
        predicted = int(np.argmax(output))
        confusion[expected, predicted] += 1

    total = int(confusion.sum())
    correct = int(np.trace(confusion))
    per_class = {}
    for index, label in enumerate(LABELS):
        true_positive = int(confusion[index, index])
        actual = int(confusion[index, :].sum())
        predicted = int(confusion[:, index].sum())
        precision = true_positive / predicted if predicted else 0.0
        recall = true_positive / actual if actual else 0.0
        f1 = (
            2 * precision * recall / (precision + recall)
            if precision + recall
            else 0.0
        )
        per_class[label] = {
            "images": actual,
            "correct": true_positive,
            "accuracy": true_positive / actual if actual else 0.0,
            "precision": precision,
            "recall": recall,
            "f1": f1,
        }

    return {
        "model": str(model_path),
        "dataset": str(dataset),
        "labels": list(LABELS),
        "images": total,
        "correct": correct,
        "accuracy": correct / total if total else 0.0,
        "error_rate": 1 - correct / total if total else 0.0,
        "per_class": per_class,
        "confusion_matrix": confusion.tolist(),
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", type=Path, required=True)
    parser.add_argument("--dataset", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()

    result = evaluate(args.model, args.dataset)
    serialized = json.dumps(result, indent=2)
    print(serialized)
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(serialized + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
