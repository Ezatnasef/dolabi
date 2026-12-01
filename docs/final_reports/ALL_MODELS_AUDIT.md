# Dolabi AI/ML Model Audit

## Scope and method

This audit covers every model and AI-capable component currently present in the repository or wired into the app workflow. It reflects the repository state as it exists in this workspace and does not modify production code or shipped model files.

Evidence for this report comes from the following files and artifacts already in the project:

- `ml/train.py`
- `ml/evaluate.py`
- `ml/MODEL_AND_DATASET.md`
- `ml/FASHIONCLIP_BENCHMARK.md`
- `ml/REAL_WORLD_RECOMMENDATION_EVALUATION.md`
- `assets/models/metrics.json`
- `assets/models/validation-report.json`
- `lib/core/services/clothing_classifier_io.dart`
- `lib/core/services/outfit_recommender.dart`
- `lib/core/services/replicate_try_on_service.dart`
- `supabase/functions/virtual-try-on/index.ts`
- `supabase/migrations/20261106210000_recommendation_history.sql`

This report intentionally distinguishes between:

- trained model artifacts,
- externally hosted model APIs,
- benchmark-only research models,
- rule-based recommendation systems,
- and future development work that still needs objective evidence.

## Executive summary

1. The only model in this repository that is clearly trained and stored as a shipped artifact is the TFLite clothing classifier.
2. The shipped TFLite model has a measured direct validation result of 84.75% on the fixed 341-image validation set; this is the current deployment truth. It is not a promise of better performance on unseen data.
3. FashionCLIP is present only as a research benchmark candidate. There is no trained FashionCLIP checkpoint, no production integration, and no measured production improvement claim in the repo.
4. IDM-VTON is not trained locally in this project. It is an external model accessed through the Replicate API via a Supabase Edge Function.
5. The outfit recommendation engine is a deterministic rule-based recommender, not a trained ML model. It includes personalization and repetition penalties, but it has no learned weights or model checkpoint in the repo.
6. There are no other local AI model files or external AI provider integrations detected in the current repo beyond the on-device classifier, the Replicate-backed try-on service, and the benchmark-only FashionCLIP evaluation scripts.

## Model inventory

### 1) TFLite clothing classifier

- Model name: Dolabi clothing classifier
- Architecture: MobileNetV3Small backbone with a final dense softmax classifier
- Source: `ml/train.py` builds a Keras MobileNetV3Small classifier with ImageNet-pretrained weights and exports it to TFLite
- Training status: Yes, trained in this project using a reproducible training script
- Training script: `ml/train.py`
- Dataset: `ml/source/` pilot dataset based on the clothing-dataset-small project; mapped and prepared via the repository dataset scripts
- Dataset provenance: `ml/MODEL_AND_DATASET.md` documents the source as `clothing-dataset-small` with CC0 licensing and a mapped six-class app taxonomy
- Training date: No explicit training timestamp is recorded in the repository. The project includes the script and metrics but not a persistent training log with the exact training date.
- Before/after metrics: The repo contains no before/after retraining comparison for a directly improved model; the current model is the single shipped baseline. The relevant measured validation values are:
  - Keras validation accuracy: 87.68% (`assets/models/metrics.json`)
  - Direct TFLite validation accuracy on 341 images: 84.75% (`assets/models/validation-report.json`)
- Current model files:
  - `assets/models/dolabi_clothing_classifier.tflite` — 1,112,936 bytes — TensorFlow Lite model
  - `assets/models/labels.txt` — 55 bytes — ordered label map
  - `assets/models/metrics.json` — 69 bytes — validation metrics snapshot
  - `assets/models/validation-report.json` — 2,083 bytes — detailed held-out evaluation summary
- Inference location: On-device, using `tflite_flutter` through `lib/core/services/clothing_classifier_io.dart`
- Current limitations:
  - It is a six-class, coarse category model; it does not identify color/style nuance or outfit compatibility.
  - It is not a full fashion recommendation engine.
  - It only supports the mapped classes and must not be treated as a bag or fine-attribute classifier.
  - The model is not a direct replacement for human review.
- Possible improvements:
  - Increase the validation accuracy above 90% on the same fixed evaluation set before replacement.
  - Add better attribute-level labels or a second model for style/color metadata.
  - Keep quality gating strict and compare any replacement against the same held-out set.

Verdict: trained, production-integrated, and currently the only verified local model in the app. It remains the baseline classifier unless a new candidate exceeds the project threshold on the same evaluation set.

### 2) FashionCLIP

- Model name: `marqo/marqo-fashionCLIP`
- Architecture: Vision-language embedding model for fashion image/text similarity
- Source: Research benchmark candidate referenced in `ml/FASHIONCLIP_BENCHMARK.md` and the Phase 2 planning document
- Training status: Not trained in this project; there is no local checkpoint and no fine-tuning pipeline in this repo
- Training script: None in the repo
- Dataset: Not established as a project training dataset; benchmark scripts exist, but no productionized labeled dataset is included in the app repo
- Training date: Not applicable; no training was performed here
- Evaluation status: Benchmark-only; research groundwork exists in `ml/fashionclip_benchmark.py`, `ml/fashionclip-manifest.example.json`, and `ml/FASHIONCLIP_BENCHMARK.md`
- Current model files: None checked into the repo; no local `.bin`, `.ckpt`, `.pt`, or `.onnx` model files were found for FashionCLIP under the project tree
- Inference location: Not integrated in production; intended as a backend or benchmark worker only
- Actual measured results: None in the repo on a held-out test set; the project explicitly states that FashionCLIP must not be integrated until it beats the baseline with evidence
- Current limitations:
  - Embedding similarity is not outfit compatibility.
  - It is not a complete recommender by itself.
  - It must be evaluated on a human-rated, leakage-safe dataset.
  - It requires image/text metadata management, a separate backend service, and privacy review.
- Possible improvements:
  - Build a proper compatibility dataset with human labels.
  - Benchmark precision@3, NDCG@3, compatibility accuracy, and latency against the current recommender.
  - Integrate only if measurable gains are demonstrated on the same test set.

Verdict: benchmark-only; not trained; not production-integrated; still needs development and a human-reviewed benchmarking dataset before any integration decision.

### 3) IDM-VTON

- Model name: `cuuupid/idm-vton` via Replicate
- Architecture: Virtual try-on model exposed as a remote Replicate model endpoint
- Source: External API model; the repository calls the Replicate model endpoint from a Supabase Edge Function
- Training status: No local training or fine-tuning performed in this project
- Training script: None in the repo
- Dataset: No local training dataset for the model is stored in the repo
- Training date: Not applicable to the current repository
- Before/after metrics: None provided in the project; the repository does not claim model improvement or retraining
- Current model files: No local model weights or checkpoint files in the repo
- Inference location: Backend / external API, via `supabase/functions/virtual-try-on/index.ts`
- Integration details:
  - `lib/core/services/replicate_try_on_service.dart` constructs the app-side flow
  - `supabase/functions/virtual-try-on/index.ts` posts the person and garment images to `https://api.replicate.com/v1/models/cu.../idm-vton/predictions`
  - `REPLICATE_API_TOKEN` is read server-side and not embedded in Flutter
- Current limitations:
  - The app depends on a third-party service and external provider availability.
  - It is not a local model and therefore cannot be audited as a repo-trained artifact.
  - It remains a feature dependency rather than a Dolabi-trained model.
- Possible improvements:
  - Keep the current integration unless an equivalent or better alternative is shown to be superior on a controlled benchmark.
  - Improve request monitoring, error handling, and latency tracking.

Verdict: external model API, production-integrated, but not trained in this project and not a local artifact.

### 4) Outfit recommendation engine

- Model name: Rule-based outfit recommender (not a trained ML model)
- Architecture: Deterministic recommendation engine driven by weather, occasion, style preferences, wardrobe state, favorites, wear counts, and recent recommendation history
- Source: `lib/core/services/outfit_recommender.dart` and `lib/features/outfits/domain/recommendation_rules.dart`
- Training status: No training or fine-tuning was performed; there are no learned weights or model files
- Training script: None
- Dataset: No ML dataset is required to run the current recommender; it is a logic-and-scoring engine
- Before/after metrics: No objective training-before/after report exists in the repo; however, the project has evaluation scripts for ranking metrics and compatibility assessment
- Current model files: None; no serialized model artifact
- Inference location: On-device (within the Flutter app)
- Current limitations:
  - It is explainable and deterministic, but not data-driven enough to claim true personalization beyond the explicit rules and user history.
  - It still needs a real human-reviewed outfit compatibility dataset to measure actual recommendation quality.
  - It is sensitive to the quality of metadata and user wardrobe labels.
- Possible improvements:
  - Add a measured hybrid ranker that combines rule-based scoring with user feedback and compatibility signals.
  - Evaluate against a fixed recommendation benchmark and human-rated compatibility pairs.

Verdict: integrated, explainable, and useful as the current baseline, but not a trained AI model and not a production-proven recommendation engine in the scientific sense.

### 5) Recommendation history and personalization service

- Model name: Not a model; user-specific personalization state and feedback logger
- Architecture: Local preferences + Supabase-backed recommendation history
- Source: `lib/core/services/recommendation_history_service.dart` and `supabase/migrations/20261106210000_recommendation_history.sql`
- Training status: Not trained; it stores user interaction data rather than model weights
- Integration status: Yes, active in the app
- Data flow:
  - stores viewed, liked, disliked, selected, worn, and rejected outfit interactions
  - blocks repeated recommendation signatures and down-ranks recently rejected combinations
  - supports 1–5 star ratings and per-user personalization
- Current limitations:
  - It is a feedback system, not a learned model.
  - It requires an evaluation dataset to prove that it improves recommendation acceptance over the rule baseline.
- Possible improvements:
  - Pair it with a measured hybrid model and recommend-only feedback-driven ranking.

Verdict: important personalization layer, but not an AI model.

### 6) Other AI-related components found in the repo

Search across the project did not reveal any other local model checkpoints or vendor AI integrations beyond the ones above.

- No local OpenAI, Gemini, Anthropic, or other LLM provider code was found in the app or Supabase codebase.
- No additional local TensorFlow or PyTorch model artifacts were located outside the TFLite classifier.
- The evaluation and benchmark scripts are research utilities, not production models.

## Measured performance and evidence

### TFLite classifier — verified deployment evidence

From `assets/models/validation-report.json`:

- total images: 341
- correct predictions: 289
- accuracy: 0.8475073313782991 = 84.75%
- error rate: 0.15249266862170086 = 15.25%
- strongest classes: shoes (96.15%), accessories (85.71%), outerwear (87.5%), tops (89.31%)
- weakest class: dresses (56.25%)

This is the strongest objective claim possible for the shipped TFLite model: it reflects a direct held-out evaluation of the exported model, not the training-time Keras validation alone.

### FashionCLIP — no production evidence yet

The repository contains benchmark scaffolding but no measured held-out test evaluation result. The project explicitly states that FashionCLIP remains a benchmark-only candidate until it shows a measurable improvement over the baseline using an independent compatibility dataset and same-test-set comparison.

### Recommendation engine — baseline only

The recommendation engine is integrated and explainable, but no objective human-rated compatibility benchmark is currently present in the repo, so there is no evidence here that it is definitively better than a previous rule set or that it is meeting the Phase 2 scientific evaluation requirements.

## Final status table: trained vs integrated vs benchmark-only vs needs development

| Component | Trained in this project | Integrated in production app | Benchmark-only | Needs development / evidence gap |
|---|---|---|---|---|
| TFLite clothing classifier | Yes | Yes | No | Yes — must exceed 90% on the same fixed validation set before replacement |
| FashionCLIP | No | No | Yes | Yes — needs human-labeled compatibility dataset, same-test-set evaluation, and objective comparison |
| IDM-VTON (Replicate API) | No | Yes | No | Yes — keep external API monitoring and benchmark only if a better alternative is proven |
| Outfit recommendation engine | No (rule-based; not a trained model) | Yes | No | Yes — needs human-rated compatibility benchmark and hybrid scoring evaluation |
| Recommendation history / feedback service | No | Yes | No | Yes — must be validated against actual recommendation acceptance data |
| Additional AI APIs found | No | No | N/A | No additional local/integrated AI model providers were found |

## Conclusion

Dolabi currently has one real trained model shipped in the repo: the TFLite clothing classifier. It is the only artifact with measurable, direct validation evidence in the project. FashionCLIP is research-only benchmark infrastructure, not a trained or production-integrated model. IDM-VTON is a remote backend service and remains an external API dependency rather than a local model. The recommendation engine is an explainable rule-based baseline, and it still needs an objective human-reviewed compatibility dataset and reproducible before/after benchmark measurements before any AI model integration can be justified.

No production code or model files were edited for this audit.
