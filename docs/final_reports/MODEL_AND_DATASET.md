# Dolabi Clothing Classifier: Model and Dataset

This document describes the clothing-classification model shipped with Dolabi,
the dataset used to train it, the training pipeline, and the limitations that
must be considered before production release.

## 1. Model summary

| Property | Value |
|---|---|
| Model file | `assets/models/dolabi_clothing_classifier.tflite` |
| Model format | TensorFlow Lite |
| Backbone | `MobileNetV3Small` |
| Backbone weights | ImageNet pretrained weights |
| Input shape | `224 x 224 x 3` |
| Input color format | RGB |
| Input value range | `[-1, 1]` |
| Output | Six-class softmax probabilities |
| Mobile runtime | `tflite_flutter` |
| Confidence threshold in app | `0.65` |
| Labels file | `assets/models/labels.txt` |
| Metrics file | `assets/models/metrics.json` |
| Export optimization | TensorFlow Lite default optimization |

The model is designed to provide a useful automatic suggestion while keeping
manual editing available. It is not a replacement for user confirmation,
especially for visually ambiguous items.

### Numeric results at a glance

| Metric or setting | Exact value | Percentage / interpretation |
|---|---:|---:|
| Validation accuracy | `0.8768328428268433` | **87.6833%** (reported as 87.68%) |
| Validation error rate | `0.1231671571731567` | **12.3167%** (`1 - accuracy`) |
| Validation loss | `0.3850436508655548` | Loss value; it is not a percentage |
| Output classes | `6` | Six clothing labels |
| Source classes | `10` | Mapped into six app labels |
| App confidence threshold | `0.65` | **65%** minimum for automatic tags |
| Web fallback confidence | `0.66` | **66%**, heuristic only |
| Input pixels | `50,176` | `224 × 224` pixels per image |
| Input channels | `3` | RGB |
| Dropout | `0.20` | **20%** during classifier training |
| Default batch size | `32` | 32 images per training batch |
| Default classifier epochs | `12` | Maximum before early stopping |
| Random seed | `42` | Reproducible split/shuffle behavior |

The validation accuracy means that approximately 87.68 out of every 100
validation images were assigned the correct mapped label in the recorded
evaluation. It does not mean that every class has 87.68% precision or recall.

## 2. Model architecture

The training script in `ml/train.py` builds the following pipeline:

```text
Input image (224 x 224 x 3)
        |
Data augmentation during training
  - horizontal flip
  - random rotation up to 0.08
  - random zoom up to 0.10
        |
MobileNetV3Small feature extractor
  - include_top=False
  - ImageNet initialization
  - frozen during the classifier phase
        |
GlobalAveragePooling2D
        |
Dropout(0.20)
        |
Dense(6, activation="softmax")
        |
Six class probabilities
```

The initial optimizer is Adam with a learning rate of `1e-3`. Optional
fine-tuning can unfreeze the last 30 layers of the MobileNetV3Small backbone
and continue with Adam at `1e-5`.

Training uses:

- sparse categorical cross-entropy;
- accuracy as the training metric;
- early stopping on validation accuracy;
- patience of three epochs;
- restoration of the best validation weights;
- random seed `42`;
- batch size `32`;
- default maximum of `12` classifier epochs.

The exported TensorFlow Lite model is written together with the ordered labels
and evaluation metrics:

```text
assets/models/
  dolabi_clothing_classifier.tflite
  labels.txt
  metrics.json
```

## 3. Supported labels

The output order is defined by `labels.txt` and must not be changed without
retraining and replacing the model:

```text
tops
bottoms
dresses
outerwear
shoes
accessories
```

| Model label | App category | Dataset source classes |
|---|---|---|
| `tops` | Tops | `t-shirt`, `shirt`, `longsleeve` |
| `bottoms` | Bottoms | `pants`, `shorts`, `skirt` |
| `dresses` | Dresses | `dress` |
| `outerwear` | Outerwear | `outwear` |
| `shoes` | Shoes | `shoes` |
| `accessories` | Accessories | `hat` |

The source dataset does not contain a bag class. Although the application data
model supports bags, the current classifier must not claim to detect bags.
Adding bag detection requires licensed bag images, a new dataset split, model
training, and a new evaluation.

### Class mapping percentages

These percentages describe the **number of source class names mapped to each
app label**, not the number of images:

| App label | Source class names | Count | Share of 10 source class names |
|---|---|---:|---:|
| `tops` | `t-shirt`, `shirt`, `longsleeve` | 3 | **30%** |
| `bottoms` | `pants`, `shorts`, `skirt` | 3 | **30%** |
| `dresses` | `dress` | 1 | **10%** |
| `outerwear` | `outwear` | 1 | **10%** |
| `shoes` | `shoes` | 1 | **10%** |
| `accessories` | `hat` | 1 | **10%** |

The source repository's ten class names should not be confused with ten
equally sized image groups. Exact image counts are not embedded in the
shipped model metadata. They must be generated from the downloaded dataset
directory before reporting a per-class image percentage.

To calculate exact image counts and percentages for a prepared dataset on
Windows PowerShell:

```powershell
$root = ".\dataset"
foreach ($split in "train", "validation") {
  $folders = Get-ChildItem "$root\$split" -Directory
  $total = ($folders | ForEach-Object {
    (Get-ChildItem $_.FullName -File).Count
  } | Measure-Object -Sum).Sum
  Write-Host "`n$split total: $total images"
  foreach ($folder in $folders) {
    $count = (Get-ChildItem $folder.FullName -File).Count
    $percent = if ($total) { $count / $total * 100 } else { 0 }
    "{0}: {1} images ({2:N2}%)" -f $folder.Name, $count, $percent
  }
}
```

## 4. Dataset

### Source

The pilot dataset is
[clothing-dataset-small](https://github.com/alexeygrigorev/clothing-dataset-small)
by Alexey Grigorev. The repository publishes the dataset under a
[CC0 license](https://github.com/alexeygrigorev/clothing-dataset-small/blob/master/LICENSE),
which permits reuse, including commercial model training, subject to retaining
the source and license information.

The original source classes are:

```text
dress
hat
longsleeve
outwear
pants
shirt
shoes
shorts
skirt
t-shirt
```

The downloaded archive belongs under `ml/source/` and is intentionally not
bundled into the mobile application. The app ships only the final TFLite model
and its label/metric metadata.

### Prepared dataset layout

The training scripts expect the mapped dataset to have this structure:

```text
dataset/
  train/
    tops/
    bottoms/
    dresses/
    outerwear/
    shoes/
    accessories/
  validation/
    tops/
    bottoms/
    dresses/
    outerwear/
    shoes/
    accessories/
```

Every image must belong to exactly one class directory. `train/` images are
shuffled. `validation/` images are not augmented and are used as the held-out
evaluation set.

### Balanced dataset preparation

`ml/prepare_balanced_dataset.py` preserves every original training image and
augments smaller classes until the configured target count is reached. The
default target is `600` images per class.

If all six class folders require augmentation, the configured balanced target
is:

```text
6 classes × 600 images = 3,600 training images
```

This is a preparation target, not a claim about the number of images used for
the current model. The script only adds generated images to classes below 600
and keeps validation images unchanged.

The augmentation used by this preparation step is intentionally lightweight:

- optional horizontal mirror;
- brightness adjustment between `0.85` and `1.15`;
- contrast adjustment between `0.85` and `1.15`;
- JPEG output at quality `92`;
- deterministic random seed `42`.

The random operations have these configured probabilities:

| Operation | Probability |
|---|---:|
| Horizontal mirror | **50%** |
| Brightness adjustment | **70%** |
| Contrast adjustment | **70%** |

Validation images are copied without modification. This is important because
the reported validation metric should measure performance on real held-out
images rather than on synthetic validation variants.

Example:

```powershell
python prepare_balanced_dataset.py `
  --source source-mapped `
  --output dataset-balanced `
  --target-per-class 600
```

## 5. Current evaluation result

The current shipped metrics are recorded in
`assets/models/metrics.json`:

```json
{
  "accuracy": 0.8768328428268433,
  "loss": 0.3850436508655548
}
```

Rounded for reporting:

- validation accuracy: **87.68%**;
- validation loss: **0.3850**.
- calculated validation error rate: **12.32%**.

The exported TFLite model was also tested directly with
`assets/models/validation-report.json` on **341 validation images**:

- correct predictions: **289 / 341**;
- TFLite accuracy: **84.75%**;
- TFLite error rate: **15.25%**.

The direct TFLite result is the more relevant deployment test. The difference
from the original Keras metric can come from export/runtime and image-resize
differences, so both values are retained rather than silently replacing one
with the other.

Per-class TFLite accuracy from the direct test:

| Label | Correct / total | Accuracy |
|---|---:|---:|
| `tops` | 142 / 159 | **89.31%** |
| `bottoms` | 71 / 86 | **82.56%** |
| `dresses` | 18 / 32 | **56.25%** |
| `outerwear` | 21 / 24 | **87.50%** |
| `shoes` | 25 / 26 | **96.15%** |
| `accessories` | 12 / 14 | **85.71%** |

For six classes, a uniform random classifier would have a theoretical
single-choice baseline of `1 / 6 = 0.1667`, or **16.67%**. This is only a
reference point; it is not a substitute for a matched baseline evaluated on
the same images.

These are aggregate validation metrics. They are not per-class precision,
recall, F1, confusion-matrix, or production performance measurements. A future
release should add those measurements and evaluate images collected from the
actual target use cases.

For a reproducible detailed test, run `ml/evaluate.py`:

```powershell
python evaluate.py `
  --model ..\assets\models\dolabi_clothing_classifier.tflite `
  --dataset dataset\validation `
  --output ..\assets\models\validation-report.json
```

The test checks all supported validation folders and reports:

- total image count and number classified correctly;
- aggregate accuracy and error rate;
- accuracy, precision, recall, and F1 for each of the six labels;
- a `6 x 6` confusion matrix in label order.

The committed `metrics.json` currently contains only aggregate evaluation
values. Per-class numbers should be generated by the command above after the
validation dataset is available.

## 6. Runtime preprocessing and prediction

On Android and iOS, the classifier:

1. reads the selected image from bytes or a local file;
2. decodes it as RGB;
3. resizes it to the input tensor dimensions;
4. converts each channel using:

   ```text
   input = channel
   ```

   The exported MobileNetV3 model includes its preprocessing layer and
   therefore receives RGB values in the original `0..255` range.
5. runs the TFLite interpreter;
6. selects the highest-probability label;
7. returns the label and confidence to the wardrobe editor.

The app applies automatic category/tags only when confidence is at least
`0.65`. Below that threshold, the image remains available and the user edits
the wardrobe metadata manually.

Color is not predicted by this model. The app separately estimates a dominant
color by sampling image pixels and classifies it into a small set of UI colors:
`White`, `Black`, `Sage`, `Blue`, `Rose`, or `Camel`. This is a heuristic and
should be treated as an editable suggestion.

Season, style, and material are also application-level suggestions/metadata;
they are not ground-truth outputs from the training dataset.

## 7. Web behavior

The browser implementation does not run the native TFLite interpreter. Web
classification currently uses a safe fallback based on image dimensions:

- a strongly portrait image suggests `dresses`;
- a strongly landscape image suggests `bottoms`;
- other images suggest `tops`.

It uses the same dominant-color heuristic and returns a confidence of `0.66`.
This keeps the Web preview functional without using unsupported native
`dart:io` or TFLite runtime behavior in the browser.

Therefore, the **87.68% metric applies to the trained native model**, not to
the Web fallback. The Web fallback must not be presented as equivalent model
accuracy. A future Web release can replace it with a browser-compatible
TensorFlow.js or WebAssembly model after separate validation.

## 8. Reproducible training

From the `ml/` directory:

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python train.py `
  --dataset dataset `
  --output ..\assets\models
```

Optional balanced training:

```powershell
python train.py `
  --dataset dataset-balanced `
  --output ..\assets\models `
  --balanced
```

Optional fine-tuning:

```powershell
python train.py `
  --dataset dataset-balanced `
  --output ..\assets\models `
  --balanced `
  --fine-tune-epochs 5
```

Do not replace the shipped model solely because a new training run has a
higher aggregate accuracy. Compare the same fixed validation split, inspect
per-class results, check for leakage, and test representative wardrobe photos
before accepting a new model.

## 9. Known limitations and next improvements

- No bag examples are currently included.
- No color, season, style, or material annotations exist in the source data.
- The current metric is aggregate accuracy only.
- The direct exported-TFLite test currently measures **84.75%**, below the
  original Keras metric of **87.68%**.
- Dataset class mapping can hide fine-grained distinctions such as shirts
  versus long-sleeve tops.
- Backgrounds, poses, cropping, lighting, and multiple garments may reduce
  accuracy on user photos.
- The native model and Web fallback have different behavior.
- The model has not yet been validated on a large, user-consented production
  image set.

Recommended next steps:

1. Add a held-out test set that is never used for model selection.
2. Report precision, recall, F1, and a confusion matrix per label.
3. Add licensed bag examples if bag detection is required.
4. Collect consented real-world wardrobe images across lighting and backgrounds.
5. Calibrate confidence and review the `0.65` threshold by class.
6. Validate the TFLite model on physical Android and iOS devices.
7. Add a separately measured browser model if high-quality Web classification
   is required.
8. Investigate the Keras-to-TFLite accuracy gap and optimize the weak
   `dresses` class before claiming a 90% or 95% target.

## 10. Experiments and acceptance rule

Two balanced-data candidates were trained and tested on the same fixed
validation set of 341 images:

| Candidate | Configuration | TFLite result | Decision |
|---|---|---:|---|
| Current model | Existing 224px model | **84.75%** | Keep as baseline |
| Candidate A | Balanced data, 160px, stronger augmentation | **83.28%** | Rejected |
| Candidate B | Balanced data, 224px, stronger augmentation | **82.99%** | Rejected |

Neither candidate is copied over the shipped model. A candidate is accepted
only when its exported TFLite file scores **more than 90%** on the same 341
validation images and does not introduce an unacceptable drop in any important
class. The 95% target remains aspirational until it is measured.

The test set is intentionally held fixed for comparability. It must not be
used to create augmented training images or tune the model.

## 11. Recommended additional models

The most useful next models are separate from the six-class classifier:

1. **Color extraction model** — replace the current dominant-pixel heuristic
   with a garment-segmentation or color-classification model. This improves
   color metadata without changing clothing category accuracy.
2. **Garment embedding / similarity model** — a CLIP-style or MobileNet
   embedding model for “similar items” and duplicate detection. The Fashion
   Product Images dataset is a possible source, subject to confirming its
   commercial image license.
3. **Outfit compatibility ranker** — a small tabular/ranking model that learns
   which wardrobe items work together from user favorites, wear history, and
   skips. It should be trained on user-consented app events, not copied from
   H&M data.
4. **Weather-to-outfit ranker** — extend the existing deterministic
   recommendation rules with a learned ranking layer using temperature,
   rain, season, occasion, and user feedback. The Weather-Based notebook is
   useful as design inspiration; its dataset is not required for the first
   version.
5. **Browser classifier** — a TensorFlow.js/WebAssembly version of the native
   classifier if Web accuracy must match Android/iOS. The current Web fallback
   is intentionally heuristic and has no 87.68% accuracy claim.
6. **Virtual Try-On model** — this is already delegated to Replicate
   `cuuupid/idm-vton` through the protected Supabase Edge Function; it should
   remain separate from the wardrobe classifier.

The H&M recommendation dataset is better suited to an offline
recommendation-system experiment based on product metadata and transactions.
It is not a direct fix for the image-classification problem, and its competition
terms must be reviewed before any commercial reuse. The Fashion Stylist and
Fashion Recommender notebooks are implementation references, not model files
that should be added blindly to the app.
