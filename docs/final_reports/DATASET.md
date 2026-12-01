# Training dataset

The pilot dataset is downloaded from the official
[clothing-dataset-small repository](https://github.com/alexeygrigorev/clothing-dataset-small)
and is also available through its
[CC0 license](https://github.com/alexeygrigorev/clothing-dataset-small/blob/master/LICENSE).
The repository states that the dataset can be freely used for any purpose,
including commercial training.

The downloaded archive is kept under `ml/source/`. Its source classes are:

`dress`, `hat`, `longsleeve`, `outwear`, `pants`, `shirt`, `shoes`, `shorts`,
`skirt`, and `t-shirt`.

The training pipeline maps those source classes into six reliable app labels:

| Source classes | App label |
|---|---|
| `t-shirt`, `shirt`, `longsleeve` | `tops` |
| `pants`, `shorts`, `skirt` | `bottoms` |
| `dress` | `dresses` |
| `outwear` | `outerwear` |
| `shoes` | `shoes` |
| `hat` | `accessories` |

This pilot dataset contains no bag class. The app must not claim bag detection
until licensed bag images are added and the model is retrained. It also has no
ground-truth color, season, or material annotations; color is estimated from
pixels and season/material remain editable metadata.

The extracted source is intentionally kept outside `assets/models/`: the
mobile app ships only the final validated `.tflite` model, not the training
images.

The current improved model was trained from this CC0 source with additional
offline brightness, contrast, and horizontal-flip augmentation for smaller
training classes. Validation images remain unmodified to keep the comparison
meaningful.
