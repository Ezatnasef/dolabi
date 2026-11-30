import argparse
import json
from pathlib import Path

import tensorflow as tf


BATCH_SIZE = 32
SEED = 42


def load_split(path: Path, class_names: list[str], image_size: tuple[int, int]):
    return tf.keras.utils.image_dataset_from_directory(
        path,
        class_names=class_names,
        label_mode="int",
        image_size=image_size,
        batch_size=BATCH_SIZE,
        shuffle=path.name == "train",
        seed=SEED,
    ).prefetch(tf.data.AUTOTUNE)


def class_weights(path: Path, class_names: list[str]) -> dict[int, float]:
    counts = {
        index: len(list((path / name).glob("*")))
        for index, name in enumerate(class_names)
    }
    total = sum(counts.values())
    return {
        index: total / (len(class_names) * count)
        for index, count in counts.items()
        if count
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dataset", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--epochs", type=int, default=12)
    parser.add_argument("--fine-tune-epochs", type=int, default=0)
    parser.add_argument("--balanced", action="store_true")
    parser.add_argument("--image-size", type=int, default=224)
    parser.add_argument(
        "--dynamic-range",
        action="store_true",
        help="Apply TensorFlow Lite dynamic-range weight quantization.",
    )
    args = parser.parse_args()

    class_names = [
        "tops",
        "bottoms",
        "dresses",
        "outerwear",
        "shoes",
        "accessories",
    ]
    image_size = (args.image_size, args.image_size)
    train = load_split(args.dataset / "train", class_names, image_size)
    validation = load_split(args.dataset / "validation", class_names, image_size)

    augmentation = tf.keras.Sequential(
        [
            tf.keras.layers.RandomFlip("horizontal"),
            tf.keras.layers.RandomRotation(0.06),
            tf.keras.layers.RandomZoom((-0.1, 0.1)),
            tf.keras.layers.RandomContrast(0.15),
        ],
        name="augmentation",
    )
    base = tf.keras.applications.MobileNetV3Small(
        input_shape=(*image_size, 3),
        include_top=False,
        weights="imagenet",
    )
    base.trainable = False
    inputs = tf.keras.Input(shape=(*image_size, 3))
    x = augmentation(inputs)
    x = tf.keras.applications.mobilenet_v3.preprocess_input(x)
    x = base(x, training=False)
    x = tf.keras.layers.GlobalAveragePooling2D()(x)
    x = tf.keras.layers.Dropout(0.2)(x)
    outputs = tf.keras.layers.Dense(len(class_names), activation="softmax")(x)
    model = tf.keras.Model(inputs, outputs)
    model.compile(
        optimizer=tf.keras.optimizers.Adam(1e-3),
        loss="sparse_categorical_crossentropy",
        metrics=["accuracy"],
    )
    callbacks = [
        tf.keras.callbacks.EarlyStopping(
            monitor="val_accuracy",
            patience=3,
            mode="max",
            restore_best_weights=True,
        ),
    ]
    fit_options = {
        "validation_data": validation,
        "epochs": args.epochs,
        "callbacks": callbacks,
    }
    if args.balanced:
        fit_options["class_weight"] = class_weights(
            args.dataset / "train", class_names
        )
    model.fit(train, **fit_options)
    if args.fine_tune_epochs:
        base.trainable = True
        for layer in base.layers[:-30]:
            layer.trainable = False
        model.compile(
            optimizer=tf.keras.optimizers.Adam(1e-5),
            loss="sparse_categorical_crossentropy",
            metrics=["accuracy"],
        )
        fine_tune_options = {
            "validation_data": validation,
            "epochs": args.fine_tune_epochs,
            "callbacks": callbacks,
        }
        if args.balanced:
            fine_tune_options["class_weight"] = class_weights(
                args.dataset / "train", class_names
            )
        model.fit(train, **fine_tune_options)
    metrics = model.evaluate(validation, return_dict=True)

    args.output.mkdir(parents=True, exist_ok=True)
    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    if args.dynamic_range:
        converter.optimizations = [tf.lite.Optimize.DEFAULT]
    model_bytes = converter.convert()
    (args.output / "dolabi_clothing_classifier.tflite").write_bytes(model_bytes)
    (args.output / "labels.txt").write_text(
        "\n".join(class_names) + "\n", encoding="utf-8"
    )
    (args.output / "metrics.json").write_text(
        json.dumps(
            {
                **{key: float(value) for key, value in metrics.items()},
                "image_size": args.image_size,
                "classes": class_names,
            },
            indent=2,
        ),
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
