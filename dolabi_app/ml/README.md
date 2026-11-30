# Dolabi clothing classifier

This directory contains the reproducible training pipeline for the on-device
clothing classifier. The app deliberately does not ship a guessed or
unvalidated model. Add a licensed dataset before training.

For the complete model card, dataset provenance, label mapping, preprocessing,
evaluation, Web behavior, and limitations, see
[MODEL_AND_DATASET.md](MODEL_AND_DATASET.md).

## Dataset layout

For the downloaded pilot source, use `ml/DATASET.md` for the source-to-app
label mapping. A prepared dataset for the six supported labels should have
this structure:

```text
dataset/
  train/
    t-shirt/
    shirt/
    pants/
    dress/
    jacket/
    shoes/
    bag/
    accessory/
  validation/
    ...same class folders...
```

Only images with a license that permits commercial model training may be used.
Keep the dataset license and source URL in `dataset/LICENSE.txt`.

## Training

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python train.py --dataset dataset --output ..\assets\models
```

The script writes:

- `dolabi_clothing_classifier.tflite`
- `labels.txt`
- `metrics.json`

Do not claim production accuracy until `metrics.json` is reviewed. The mobile
integration applies predictions only when confidence is at least 0.65 and
leaves manual editing available.

Evaluate a trained TFLite model on every image in a validation split:

```powershell
python evaluate.py `
  --model ..\assets\models\dolabi_clothing_classifier.tflite `
  --dataset dataset\validation `
  --output ..\assets\models\validation-report.json
```

The report includes aggregate accuracy, error rate, per-class accuracy,
precision, recall, F1, and a confusion matrix.

The current report is saved at
`assets/models/validation-report.json`. It evaluates 341 images and currently
records 289 correct predictions (**84.75%** TFLite accuracy).

Candidate models are kept separate until their exported TFLite accuracy is
above 90% on the same 341-image validation set. See
[MODEL_AND_DATASET.md](MODEL_AND_DATASET.md) for the experiment results and
the roadmap for color, similarity, recommendation, Web, and Virtual Try-On
models.

For imbalanced classes, `prepare_balanced_dataset.py` keeps every original
training image and adds lightweight licensed-data augmentations only to smaller
classes. Compare the resulting `metrics.json` with the baseline before
replacing the shipped model.

The standalone FashionCLIP evaluation is documented in
[FASHIONCLIP_BENCHMARK.md](FASHIONCLIP_BENCHMARK.md). It is a backend/research
benchmark only and does not change the shipped TFLite classifier.
