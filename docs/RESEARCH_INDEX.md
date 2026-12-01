# Research and Experiment Index

This index distinguishes production components from research artifacts.

## Clothing classifier

- Production TFLite artifact: `ai/models/production/dolabi_clothing_classifier.tflite`
- Class labels: `ai/models/production/labels.txt`
- Dataset splits: `ai/datasets/classification/splits/`
- Dataset scripts and manifests: `ai/datasets/scripts/` and `ai/datasets/manifests/`
- No classification Jupyter notebook is currently present.
- Existing production holdout: 289/341 correct (84.75%); preserved.

## Outfit recommender

- Production recommender: `application/dolabi_app/lib/core/services/outfit_recommender.dart`
- The recommender is rule-based, not a trained model.
- Human-review candidate: `ai/datasets/recommendation/evaluation/DOLABI_RECOMMENDATION_HUMAN_REVIEW.csv`
- The candidate has no human relevance labels; it is not ground truth.
- No recommendation Jupyter notebook is currently present.

## Virtual try-on

- CatVTON notebook: `ai/notebooks/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`
- IDM-VTON notebook: `ai/notebooks/virtual_try_on/kaggle/idm_vton_kaggle.ipynb`
- Manual workflow documentation: `docs/ai_documentation/DOLABI_VIRTUAL_TRYON.md`
- Local QA media and result outputs under `ai/catvton/` are not included in the
  public Git upload because they may contain private person/garment imagery.
- Model and base-model licenses must be reviewed independently.
