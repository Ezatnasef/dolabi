from __future__ import annotations

import argparse
import csv
import json
import os
import random
import shutil
import time
from pathlib import Path

import numpy as np
import tensorflow as tf


LABELS = ["tops", "bottoms", "dresses", "outerwear", "shoes", "accessories"]
SEED = 42
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}


def copy_file(source: Path, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)


def build_fair_split(dataset_root: Path, output_root: Path, seed: int = SEED) -> None:
    output_root.mkdir(parents=True, exist_ok=True)
    for split_name in ("train", "val", "test"):
        split_dir = output_root / split_name
        if split_dir.exists():
            shutil.rmtree(split_dir)
        split_dir.mkdir(parents=True)

    train_src = dataset_root / "train"
    test_src = dataset_root / "validation"
    rng = random.Random(seed)

    for label in LABELS:
        source_train_dir = train_src / label
        if not source_train_dir.exists():
            raise FileNotFoundError(f"Missing training folder: {source_train_dir}")

        files = [path for path in sorted(source_train_dir.iterdir()) if path.is_file() and path.suffix.lower() in IMAGE_EXTENSIONS]
        if len(files) < 2:
            raise ValueError(f"Not enough training images for {label}: {len(files)}")
        rng.shuffle(files)
        val_count = max(1, int(round(len(files) * 0.2)))
        train_files = files[val_count:]
        val_files = files[:val_count]

        for file in train_files:
            copy_file(file, output_root / "train" / label / file.name)
        for file in val_files:
            copy_file(file, output_root / "val" / label / file.name)

        test_dir = test_src / label
        if not test_dir.exists():
            raise FileNotFoundError(f"Missing test folder: {test_dir}")
        for file in sorted(test_dir.iterdir()):
            if file.is_file() and file.suffix.lower() in IMAGE_EXTENSIONS:
                copy_file(file, output_root / "test" / label / file.name)

    metadata = {
        "labels": LABELS,
        "train_size": sum(len(list((output_root / "train" / label).iterdir())) for label in LABELS),
        "val_size": sum(len(list((output_root / "val" / label).iterdir())) for label in LABELS),
        "test_size": sum(len(list((output_root / "test" / label).iterdir())) for label in LABELS),
        "seed": seed,
    }
    (output_root / "split_summary.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")


def _preprocess_backend(name: str):
    if name == "mobilenetv3small":
        return tf.keras.applications.MobileNetV3Small, tf.keras.applications.mobilenet_v3.preprocess_input
    if name == "mobilenetv3large":
        return tf.keras.applications.MobileNetV3Large, tf.keras.applications.mobilenet_v3.preprocess_input
    if name == "efficientnetb0":
        return tf.keras.applications.EfficientNetB0, tf.keras.applications.efficientnet.preprocess_input
    raise ValueError(f"Unsupported backbone: {name}")


def build_model(model_name: str, input_size: tuple[int, int] = (224, 224)):
    backbone_cls, preprocess_fn = _preprocess_backend(model_name)
    base_model = backbone_cls(
        input_shape=(input_size[0], input_size[1], 3),
        include_top=False,
        weights="imagenet",
    )
    base_model.trainable = False
    inputs = tf.keras.Input(shape=(input_size[0], input_size[1], 3))
    x = inputs
    x = tf.keras.layers.RandomFlip("horizontal")(x)
    x = tf.keras.layers.RandomRotation(0.06)(x)
    x = tf.keras.layers.RandomZoom((-0.1, 0.1))(x)
    x = tf.keras.layers.RandomContrast(0.15)(x)
    x = preprocess_fn(x)
    x = base_model(x, training=False)
    x = tf.keras.layers.GlobalAveragePooling2D()(x)
    x = tf.keras.layers.Dropout(0.2)(x)
    outputs = tf.keras.layers.Dense(len(LABELS), activation="softmax")(x)
    model = tf.keras.Model(inputs, outputs)
    model.compile(
        optimizer=tf.keras.optimizers.Adam(1e-3),
        loss="sparse_categorical_crossentropy",
        metrics=["accuracy"],
    )
    return model


def make_dataset(directory: Path, batch_size: int = 32, image_size: tuple[int, int] = (224, 224), shuffle: bool = False):
    ds = tf.keras.utils.image_dataset_from_directory(
        directory,
        class_names=LABELS,
        label_mode="int",
        image_size=image_size,
        batch_size=batch_size,
        shuffle=shuffle,
        seed=SEED,
    )
    return ds.prefetch(tf.data.AUTOTUNE)


def compute_confusion_matrix(model, dataset):
    true_labels = []
    predicted_labels = []
    for images, labels in dataset:
        logits = model.predict(images, verbose=0)
        pred = np.argmax(logits, axis=1)
        true_labels.extend(labels.numpy().tolist())
        predicted_labels.extend(pred.tolist())
    confusion = np.zeros((len(LABELS), len(LABELS)), dtype=np.int64)
    for actual, predicted in zip(true_labels, predicted_labels):
        confusion[actual, predicted] += 1
    return confusion, true_labels, predicted_labels


def compute_per_class(confusion):
    per_class = {}
    for index, label in enumerate(LABELS):
        actual = int(confusion[index, :].sum())
        predicted = int(confusion[:, index].sum())
        true_positive = int(confusion[index, index])
        precision = true_positive / predicted if predicted else 0.0
        recall = true_positive / actual if actual else 0.0
        f1 = (2 * precision * recall / (precision + recall)) if (precision + recall) else 0.0
        per_class[label] = {
            "images": actual,
            "correct": true_positive,
            "accuracy": true_positive / actual if actual else 0.0,
            "precision": precision,
            "recall": recall,
            "f1": f1,
        }
    return per_class


def evaluate_tflite(model_path: Path, dataset_dir: Path):
    interpreter = tf.lite.Interpreter(model_path=str(model_path))
    interpreter.allocate_tensors()
    input_det = interpreter.get_input_details()[0]
    output_det = interpreter.get_output_details()[0]
    input_shape = tuple(input_det["shape"])
    if len(input_shape) != 4 or input_shape[0] != 1 or input_shape[3] != 3:
        raise ValueError(f"Unexpected TFLite input shape: {input_shape}")
    img_size = (input_shape[1], input_shape[2])
    confusion = np.zeros((len(LABELS), len(LABELS)), dtype=np.int64)
    total = 0
    for label_idx, label in enumerate(LABELS):
        class_dir = dataset_dir / label
        for path in sorted(class_dir.iterdir()):
            if not path.is_file() or path.suffix.lower() not in IMAGE_EXTENSIONS:
                continue
            image = tf.io.decode_image(tf.io.read_file(str(path)), channels=3, expand_animations=False)
            image = tf.image.resize(image, img_size)
            image = tf.cast(image, input_det["dtype"]).numpy()
            image = np.expand_dims(image, axis=0)
            interpreter.set_tensor(input_det["index"], image)
            interpreter.invoke()
            output = interpreter.get_tensor(output_det["index"])[0]
            predicted = int(np.argmax(output))
            confusion[label_idx, predicted] += 1
            total += 1
    correct = int(np.trace(confusion))
    return {
        "images": total,
        "correct": correct,
        "accuracy": correct / total if total else 0.0,
        "error_rate": 1 - (correct / total) if total else 0.0,
        "per_class": compute_per_class(confusion),
        "confusion_matrix": confusion.tolist(),
    }


def benchmark_tflite_latency(model_path: Path, dataset_dir: Path, sample_limit: int = 100):
    interpreter = tf.lite.Interpreter(model_path=str(model_path))
    interpreter.allocate_tensors()
    input_det = interpreter.get_input_details()[0]
    output_det = interpreter.get_output_details()[0]
    input_shape = tuple(input_det["shape"])
    image_size = (input_shape[1], input_shape[2])
    sample_paths = []
    for label in LABELS:
        files = sorted((dataset_dir / label).iterdir())
        sample_paths.extend(file for file in files if file.is_file() and file.suffix.lower() in IMAGE_EXTENSIONS)[: sample_limit // len(LABELS)]
    timings = []
    for path in sample_paths:
        image = tf.io.decode_image(tf.io.read_file(str(path)), channels=3, expand_animations=False)
        image = tf.image.resize(image, image_size)
        tensor = tf.cast(image, input_det["dtype"]).numpy()
        tensor = np.expand_dims(tensor, axis=0)
        interpreter.set_tensor(input_det["index"], tensor)
        start = time.perf_counter()
        interpreter.invoke()
        elapsed = (time.perf_counter() - start) * 1000.0
        timings.append(elapsed)
    return {
        "sample_count": len(timings),
        "latency_ms_mean": float(np.mean(timings)) if timings else 0.0,
        "latency_ms_p95": float(np.percentile(timings, 95)) if timings else 0.0,
        "model_size_mb": os.path.getsize(model_path) / (1024 * 1024),
    }


def run_candidate(model_name: str, data_root: Path, output_root: Path, epochs: int = 10, batch_size: int = 32):
    if model_name == "efficientnetb0":
        batch_size = min(batch_size, 16)
    train_dir = data_root / "train"
    val_dir = data_root / "val"
    test_dir = data_root / "test"
    train_ds = make_dataset(train_dir, batch_size=batch_size, shuffle=True)
    val_ds = make_dataset(val_dir, batch_size=batch_size, shuffle=False)
    test_ds = make_dataset(test_dir, batch_size=batch_size, shuffle=False)

    model = build_model(model_name)
    callbacks = [
        tf.keras.callbacks.EarlyStopping(
            monitor="val_accuracy",
            patience=2,
            mode="max",
            restore_best_weights=True,
            verbose=1,
        )
    ]
    history = model.fit(
        train_ds,
        validation_data=val_ds,
        epochs=epochs,
        callbacks=callbacks,
        verbose=1,
    )

    model_dir = output_root / "models" / model_name
    model_dir.mkdir(parents=True, exist_ok=True)
    model_path = model_dir / "model.keras"
    model.save(model_path)

    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    converter.optimizations = [tf.lite.Optimize.DEFAULT]
    tflite_bytes = converter.convert()
    tflite_path = model_dir / "model.tflite"
    tflite_path.write_bytes(tflite_bytes)

    confusion, _, _ = compute_confusion_matrix(model, test_ds)
    per_class = compute_per_class(confusion)
    total = int(confusion.sum())
    correct = int(np.trace(confusion))

    report = {
        "model_name": model_name,
        "dataset_root": str(data_root),
        "train_images": int(sum(len(list((data_root / 'train' / label).iterdir())) for label in LABELS)),
        "val_images": int(sum(len(list((data_root / 'val' / label).iterdir())) for label in LABELS)),
        "test_images": int(sum(len(list((data_root / 'test' / label).iterdir())) for label in LABELS)),
        "history": {key: [float(value) for value in values] for key, values in history.history.items()},
        "test_accuracy": correct / total if total else 0.0,
        "test_error_rate": 1 - (correct / total) if total else 0.0,
        "correct": correct,
        "images": total,
        "per_class": per_class,
        "confusion_matrix": confusion.tolist(),
        "tflite_size_mb": os.path.getsize(tflite_path) / (1024 * 1024),
    }
    report_path = model_dir / "metrics.json"
    report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    latency = benchmark_tflite_latency(tflite_path, test_dir)
    latency_path = model_dir / "latency.json"
    latency_path.write_text(json.dumps(latency, indent=2) + "\n", encoding="utf-8")

    return report, latency


def write_comparison_csv(results: list[dict], output_path: Path) -> None:
    fieldnames = [
        "model_name",
        "test_accuracy",
        "macro_f1",
        "dresses_accuracy",
        "dresses_f1",
        "model_size_mb",
        "latency_ms_mean",
        "notes",
    ]
    with output_path.open("w", newline="", encoding="utf-8") as csvfile:
        writer = csv.DictWriter(csvfile, fieldnames=fieldnames)
        writer.writeheader()
        for row in results:
            dresses = row["per_class"]["dresses"]
            macro_f1 = float(np.mean([class_stats["f1"] for class_stats in row["per_class"].values()]))
            writer.writerow({
                "model_name": row["model_name"],
                "test_accuracy": f"{row['test_accuracy']:.4f}",
                "macro_f1": f"{macro_f1:.4f}",
                "dresses_accuracy": f"{dresses['accuracy']:.4f}",
                "dresses_f1": f"{dresses['f1']:.4f}",
                "model_size_mb": f"{row.get('tflite_size_mb', 0.0):.2f}",
                "latency_ms_mean": f"{row.get('latency_ms_mean', 0.0):.2f}",
                "notes": row.get("notes", ""),
            })


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dataset-root", type=Path, required=True)
    parser.add_argument("--output-root", type=Path, required=True)
    parser.add_argument("--epochs", type=int, default=10)
    parser.add_argument("--batch-size", type=int, default=32)
    parser.add_argument("--candidate", choices=["mobilenetv3small", "mobilenetv3large", "efficientnetb0", "all"], default="all")
    args = parser.parse_args()

    tf.keras.utils.set_random_seed(SEED)
    build_fair_split(args.dataset_root, args.output_root / "dataset_split")

    candidates = ["mobilenetv3small", "mobilenetv3large", "efficientnetb0"] if args.candidate == "all" else [args.candidate]
    leaderboard = []
    for candidate in candidates:
        report, latency = run_candidate(candidate, args.output_root / "dataset_split", args.output_root, epochs=args.epochs, batch_size=args.batch_size)
        report["latency_ms_mean"] = latency["latency_ms_mean"]
        report["latency_ms_p95"] = latency["latency_ms_p95"]
        report["notes"] = "Experimental candidate trained with a leakage-safe split; production model remains untouched."
        leaderboard.append(report)

    summary = {
        "labels": LABELS,
        "seed": SEED,
        "candidates": leaderboard,
    }
    summary_path = args.output_root / "comparison_summary.json"
    summary_path.write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")

    write_comparison_csv(leaderboard, args.output_root / "comparison_table.csv")
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
