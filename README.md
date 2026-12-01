# Dolabi

Dolabi is a bilingual Flutter wardrobe and outfit-planning application.

## Project layout

- `application/dolabi_app/` — authoritative Flutter application.
- `ai/models/production/` — production TFLite clothing classifier.
- `ai/datasets/classification/splits/` — classification train, validation, and test images.
- `ai/datasets/classification/augmented/train_seed_42/` — reproducible, training-only augmented images and manifest.
- `ai/datasets/scripts/` and `ai/datasets/manifests/` — dataset preparation and audit tools.
- `ai/datasets/recommendation/evaluation/` — recommendation review data (not labeled ground truth).
- `ai/notebooks/virtual_try_on/` — canonical CatVTON and IDM-VTON Kaggle notebooks.
- `ai/catvton/` — local QA inputs and inference outputs; private image files are excluded from Git.
- `backend/supabase/` and `backend/python_workers/` — backend migrations, functions, and worker.
- `docs/` — setup, architecture, final reports, and AI documentation.
- `testing/` — tests and non-sensitive evidence.
- `tools/automation/` — project automation.
- `archive/` — retained legacy material.

## Notebooks and datasets

There are currently **two** virtual try-on notebooks:

- CatVTON: `ai/notebooks/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`
- IDM-VTON: `ai/notebooks/virtual_try_on/kaggle/idm_vton_kaggle.ipynb`

There is no classification or recommendation `.ipynb` in the repository.
Classification preparation is implemented by scripts under
`ai/datasets/scripts/`; the available image splits are under
`ai/datasets/classification/splits/{train,validation,test}/`.
Recommendation logic is rule-based in
`application/dolabi_app/lib/core/services/outfit_recommender.dart`.
Its human-review candidate CSV is under
`ai/datasets/recommendation/evaluation/` and has no relevance labels.

See [the dataset catalog](ai/datasets/DATASET_CATALOG.md),
[source links](ai/datasets/DATASET_SOURCE_LINKS.md), and
[virtual try-on guide](docs/ai_documentation/DOLABI_VIRTUAL_TRYON.md) for
dataset provenance, limitations, and notebook instructions.

## Flutter setup

```powershell
cd application\dolabi_app
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
```

Additional setup instructions are in
[`application/dolabi_app/README.md`](application/dolabi_app/README.md).

## Validation status

The latest recorded test and release results are in `docs/final_reports/`.
The project is not approved for production distribution; review the release
readiness and remaining-blockers reports before deployment.

## Privacy and licensing

Do not publish private Kaggle inputs, personal photos, account snapshots, local
credentials, or signing keys. Some datasets and research models have separate
licenses and use restrictions; consult the dataset source and model manifests
before redistribution or commercial use.
