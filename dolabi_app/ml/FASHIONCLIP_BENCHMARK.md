# FashionCLIP benchmark

This is a research-only benchmark for `Marqo/marqo-fashionCLIP`. FashionCLIP
is not downloaded by the Flutter app and is not part of the production
recommendation path.

## What must be measured

The manifest is deliberately explicit about evidence:

- `queries` measure image retrieval for style, color, pattern, season,
  garment-type, and occasion text.
- `pairs` measure compatibility only when `source` is `human` and `split` is
  `test`. A similarity score by itself is **not** an outfit-compatibility
  label.
- image records contain optional metadata for auditing and stratifying results.
  Metadata is not silently treated as model ground truth.

Copy the template in
[`fashionclip-manifest.example.json`](fashionclip-manifest.example.json) and
record the source and license for every image. Do not use iMaterialist or
Fashion Product Images for commercial evaluation until their license and
competition terms have been independently verified. The current Dolabi
classifier source is CC0, but it has no color, season, or compatibility
annotations.

## Reproducible commands

Validate a manifest without downloading a model:

```powershell
python fashionclip_benchmark.py `
  --manifest fashionclip-manifest.example.json `
  --validate-only
```

Install the optional research environment:

```powershell
pip install -r fashionclip-requirements.txt
```

Run the benchmark:

```powershell
python fashionclip_benchmark.py `
  --manifest path\to\licensed-manifest.json `
  --output reports\fashionclip.json `
  --baseline-report reports\baseline.json
```

The command writes JSON, CSV, and SVG outputs next to the requested report.
The JSON contains Precision@3, Recall@3, NDCG@3, human-rated compatibility
accuracy, per-item embedding latency, and an explicit capability boundary.

## Baseline and production gate

The current Dolabi engine is deterministic and metadata/rule based. Its
baseline must be measured on the same query and human-rated pair split before
comparing a hybrid ranker. A valid promotion decision requires:

1. no leakage between calibration and test compatibility pairs;
2. FashionCLIP improves the fixed test Precision@3 and NDCG@3;
3. compatibility accuracy improves over the rule baseline;
4. latency, memory, and model size fit a separately approved backend budget;
5. the gain remains after user-history and weather/occasion signals are
   included;
6. privacy review confirms that wardrobe images are not uploaded unnecessarily.

Until those conditions are met, FashionCLIP remains a benchmark only. It must
not replace the TFLite classifier or IDM-VTON integration.
