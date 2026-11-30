# Dolabi Phase 2 AI Evaluation and Plan

## Decision

Phase 2 will use a **hybrid fashion stylist**:

1. A deterministic, explainable on-device recommendation layer for weather,
   season, occasion, wardrobe availability, style preferences, laundry state,
   favorites, wear history, and recent suggestions.
2. Optional backend semantic similarity using FashionCLIP only after a small
   representative wardrobe benchmark and license review.
3. The existing TFLite classifier remains the category model.
4. The existing Supabase Edge Function remains the Virtual Try-On gateway for
   `cuuupid/idm-vton`.

This keeps Flutter as the primary runtime, avoids shipping large Transformer
weights to phones, preserves offline behavior, and makes every recommendation
explainable.

## Resource evaluation

| Resource | Useful part | Decision |
|---|---|---|
| Weather-Based Clothing Recommendation notebook | Temperature bands, seasonal filtering, weather-aware ranking | Adapt logic; do not copy notebook runtime |
| Fashion Stylist multi-agent writeup | Separate weather, wardrobe, styling, and safety responsibilities | Use as architecture inspiration; no direct agent dependency |
| Fashion Products Recommendation notebook | Image/content similarity and ranked retrieval | Evaluate later as a backend benchmark |
| IDM-VTON notebooks | Reproducing IDM-VTON inference and VITON-HD setup | Keep current Replicate integration; do not replace |
| iMaterialist Fashion 2020 | Fine-grained segmentation and attributes | Research-only until commercial rights are confirmed |
| Marqo-FashionCLIP | Fashion image/text embeddings and similarity retrieval | Candidate backend service, not an on-device model |

The Kaggle notebook pages are demonstrations, not production packages. Their
code, data, and dependencies require separate license and reproducibility
checks. The iMaterialist competition is not treated as commercially cleared.
FashionCLIP is a large ViT-B/16-style model and is better suited to a
server-side embedding worker than to the Flutter APK.

## Existing baseline

- Category classifier: MobileNetV3Small exported to TFLite.
- Native direct TFLite validation: **84.75%**, `289/341` images.
- Web classifier: safe heuristic fallback, not equivalent to native accuracy.
- Recommendation engine: local weather/season/occasion rules plus wardrobe
  state, now ranking favorites and less-worn pieces and avoiding duplicates.
- Virtual Try-On: Supabase Edge Function calling Replicate IDM-VTON.
- Existing occasions: casual, work, formal, sport, party, date, travel, prayer.

## Phase 2 requirements

### Occasion taxonomy

Add these user-facing contexts while preserving existing stored values:

- Casual
- University
- Work
- Business
- Wedding
- Party
- Sports
- Travel

Existing `formal`, `date`, and `prayer` values remain supported for backward
compatibility and can be mapped to the new presentation groups.

### Recommendation output

Every generated suggestion must contain:

- a complete outfit where the wardrobe has the required pieces;
- weather and season compatibility;
- occasion/style compatibility;
- no laundry items;
- preference for favorites and less-worn items;
- no duplicate outfit signature in the returned top three;
- a localized explanation of the strongest reasons;
- a stable score suitable for future feedback logging.

### Feedback loop

After the core output is stable, record accept, skip, save, wear, and try-on
actions. The first learned ranker should be trained only on consented Dolabi
events, not on copied user data from external datasets.

## Implementation stages

### Stage 1: Explainable stylist core

- Extend the occasion model and localization.
- Add a typed recommendation context and scoring breakdown.
- Add weather bands for hot, warm, mild, cool, cold, rain, and wind.
- Generate localized reason codes instead of hard-coded English reason strings.
- Keep the current repository and Supabase schema compatible.
- Add unit tests for every occasion/weather combination.

Acceptance:

- Existing tests remain green.
- Top three suggestions are deterministic for the same inputs.
- Explanations identify weather, occasion, season, or personal preference.

### Stage 2: Recent-history and personalization

- Persist recommendation signatures and feedback locally first.
- Sync only user-owned feedback through Supabase after migration review.
- Penalize recently shown/rejected signatures without making valid wardrobes
  impossible to recommend.

Acceptance:

- A recently shown outfit is down-ranked.
- A saved/favorite outfit receives a positive personalization signal.
- Offline mode continues to work.

### Stage 3: Semantic fashion retrieval

- Build a small benchmark from consented wardrobe photos and text prompts.
- Compare current metadata matching with FashionCLIP embeddings.
- Run embeddings in a backend worker; store only user-scoped vectors or
  derived similarity results.
- Do not add a model dependency until latency, memory, license, and quality
  pass the benchmark.

Acceptance:

- Compare Recall@1/Recall@5 and latency against the metadata baseline.
- Reject the model if it does not improve the benchmark materially.

### Stage 4: Classifier and Virtual Try-On

- Keep the current TFLite classifier unless a candidate exceeds **90%**
  exported-TFLite accuracy on the fixed 341-image validation set.
- Add iMaterialist only as a research experiment until rights are cleared.
- Keep IDM-VTON through the existing protected backend.
- Add request limits, status/error telemetry, and manual end-to-end testing.

## Proposed architecture

```text
Flutter
  ├─ Local wardrobe repository / Supabase sync
  ├─ Weather service
  ├─ Explainable Stylist Scorer (offline)
  ├─ TFLite category classifier (native)
  └─ Try-On UI
          │
          ├─ Optional Supabase recommendation/embedding endpoint
          │       └─ FashionCLIP worker (future, server-side)
          └─ Supabase virtual-try-on Edge Function
                  └─ Replicate IDM-VTON
```

## Proposed additional models

1. **FashionCLIP embedding model** for image/text similarity and related-item
   retrieval.
2. **Color/attribute extractor** to replace the current dominant-pixel
   heuristic after a labeled benchmark exists.
3. **Outfit compatibility ranker** trained from consented Dolabi feedback.
4. **Weather-to-outfit ranker** on top of the deterministic scorer.
5. **Browser classifier** only if a validated TensorFlow.js/WebAssembly model
   is needed; the current native model remains the mobile baseline.

## Risks and controls

- Large models: keep them server-side and measure latency/cost before adoption.
- Dataset licensing: do not ship iMaterialist-derived commercial behavior
  without explicit rights.
- Recommendations becoming opaque: retain score components and reason codes.
- User privacy: keep images private, use RLS, and never put provider secrets in
  Flutter.
- Backward compatibility: preserve existing enum/database values and migrate
  presentation labels rather than rewriting stored history.

