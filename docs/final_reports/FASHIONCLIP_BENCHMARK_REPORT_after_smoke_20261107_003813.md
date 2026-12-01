# FashionCLIP Benchmark Report

## Executive summary

- Status: completed; this is a research-only semantic retrieval benchmark.
- Model load error: None.
- Model: `Marqo/marqo-fashionCLIP` at revision `44f4c655124ed71e90cbf528d82f508d69d8a81b`.
- No production classifier, Flutter code, recommendation logic, API, or schema was changed.
- The benchmark uses only the existing classifier training partition. The already inspected 341-image validation/test set was not used.
- Same-category retrieval metrics below use existing category labels as a proxy. They do not prove fine-grained visual similarity or outfit compatibility.
- Text retrieval outputs are exploratory: there are no human-reviewed relevant-image labels, so text-query Recall@K/MRR/mAP are not reported.

## Model, software, and hardware

| Property | Value |
|---|---|
| Hugging Face model | `Marqo/marqo-fashionCLIP` |
| Pinned revision | `44f4c655124ed71e90cbf528d82f508d69d8a81b` |
| Model loading | 21.87 seconds (local checkpoint; no weights downloaded this run) |
| Device | cpu |
| Embedding dimension | 512 |
| Weights downloaded during this run | False |
| Pinned snapshot cached size | 602134276 bytes |
| Memory | peak process RSS 1495.046875 MiB; increase over start 1293.6796875 MiB |
| Inference latency | mean 200.816622882061 ms/item; median 198.7845250000646 ms/item; p95 214.5807125000374 ms/item |
| Throughput | 4.914821301420412 images/second |

Model load time is a single-run measurement and is not a repeated warm-start estimate. CPU/GPU memory includes framework/runtime overhead.

## Dataset provenance, license, and leakage

- Source: `https://github.com/alexeygrigorev/clothing-dataset-small`
- License evidence: `F:\Projects\Dolabi\dolabi_app\ml\source\clothing-dataset-small\LICENSE` contains CC0 1.0; the repository dataset documentation states that the source permits commercial use. This benchmark uses the repository's existing prepared training partition only.
- Commercial use: source declares CC0; verify upstream provenance/attribution obligations before redistributing images or benchmark artifacts.
- Training-partition images discovered: 2454 valid of 2454 image files.
- Unique representatives evaluated after duplicate filtering: 2408.
- Exact duplicate files removed: 0; perceptual duplicate files removed: 24; cross-label duplicate components excluded: 1.
- Images excluded for cross-label duplicate ambiguity: 22.
- Corrupted/unreadable files excluded: 0.
- Query/gallery partition: 20% query groups, remaining items in gallery; duplicate groups were kept in one partition and the script asserts zero overlap.
- Product/listing/person identity metadata is not present. Perceptual hashes mitigate exact/near-copy leakage but cannot guarantee identity-level independence.

### Category distribution

| Category | Total | Query | Gallery |
|---|---:|---:|---:|
| tops | 1201 | 240 | 961 |
| bottoms | 613 | 123 | 490 |
| dresses | 192 | 38 | 154 |
| outerwear | 146 | 29 | 117 |
| shoes | 158 | 32 | 126 |
| accessories | 98 | 20 | 78 |

## Image-to-image category retrieval

Relevance is defined as “same existing six-way category label.” This evaluates broad category-neighbor structure only. It is not a human-rated visual similarity test.

| Category | Queries | Recall@1 | Recall@3 | Recall@5 | MRR | mAP |
|---|---:|---:|---:|---:|---:|---:|
| tops | 240 | 0.001 | 0.003 | 0.005 | 0.983 | 0.760 |
| bottoms | 123 | 0.002 | 0.006 | 0.010 | 1.000 | 0.758 |
| dresses | 38 | 0.006 | 0.016 | 0.026 | 0.939 | 0.484 |
| outerwear | 29 | 0.006 | 0.020 | 0.033 | 0.824 | 0.468 |
| shoes | 32 | 0.008 | 0.024 | 0.039 | 1.000 | 0.460 |
| accessories | 20 | 0.012 | 0.037 | 0.063 | 0.975 | 0.442 |
| Macro average | — | 0.006 | 0.018 | 0.029 | 0.954 | 0.562 |

Precision@1/3/5 class-macro: 0.933 / 0.924 / 0.918.

Mean cosine similarity for same-category pairs: 0.5271105616288593; different-category pairs: 0.4442746415321065.

Nearest-neighbor label confusion and Top-5 neighbor-label distribution are saved in `results/run_after_smoke_20261107_003813/benchmark.json`. Example category-consistent retrieval: `accessories/hat_24fcfe3e-4ea1-481e-9f39-37a2edcb2c99.jpg` (accessories), category Recall@5 0.064. Category-mismatched example: `dresses/dress_9e3efd31-68df-4278-a592-acfc6bcaee82.jpg` (dresses), category Recall@5 0.000. These are label-proxy examples, not human-judged wins/failures.

![Class retrieval chart](../results/run_after_smoke_20261107_003813/class_retrieval.svg)

## Text-to-image retrieval

These queries produce ranked images and raw cosine scores only. Similarity scores are not calibrated probabilities and do not indicate outfit compatibility.

| Text query | Top-5 results (image id, category, cosine score) | Ground truth |
|---|---|---|
| A black casual shirt | tops/t-shirt_5927c07b-c5cb-4167-9fda-9e6dd22fc872.jpg (tops, 0.263); tops/longsleeve_0bd7a506-9042-4dfc-b061-0a8279c887bb.jpg (tops, 0.257); tops/t-shirt_a8710391-6b9a-4a8e-a673-0209093197de.jpg (tops, 0.256); tops/t-shirt_a1609752-8a13-463b-8298-85047e8bf951.jpg (tops, 0.253); tops/shirt_69a2aafb-a8ef-4734-9b78-ed7289171319.jpg (tops, 0.252) | No human relevance labels |
| Blue denim jeans | bottoms/pants_aba9306d-e0dc-4717-915c-345ad637c4db.jpg (bottoms, 0.275); bottoms/pants_6b184036-28e9-43fb-93b7-1282efa405c8.jpg (bottoms, 0.269); bottoms/pants_6f2e047c-673a-4d8a-ba75-f3ba4b23f22a.jpg (bottoms, 0.268); bottoms/pants_83a8cf9d-2453-4450-99a4-c402f0072d5f.jpg (bottoms, 0.267); bottoms/pants_8ec70fdb-7ae0-400d-bfc6-ef2ce57f05fa.jpg (bottoms, 0.264) | No human relevance labels |
| A formal black dress | dresses/dress_b59e4d4a-a283-4868-8a81-2f24d8b9c8d8.jpg (dresses, 0.267); dresses/dress_82878359-5004-44b9-8a93-6234169793a4.jpg (dresses, 0.262); dresses/dress_e6a8b33f-279c-4072-8dba-229d94205e55.jpg (dresses, 0.254); dresses/dress_dd0ff00d-5ce3-4150-b4ee-05da2c0a6555.jpg (dresses, 0.249); dresses/dress_bca1dfda-e2a6-470d-b7ae-b9d3dac2208c.jpg (dresses, 0.240) | No human relevance labels |
| White sneakers | shoes/shoes_d68db0de-f19c-409f-a1d2-11beba864afb.jpg (shoes, 0.283); shoes/shoes_e3f2266a-49db-412e-99ab-a57cb0b226e7.jpg (shoes, 0.267); shoes/shoes_1ece3817-f6ca-46a2-b514-f2d3de572399.jpg (shoes, 0.266); shoes/shoes_d09be031-92c0-4b14-bb7d-6d4926d3f6e2.jpg (shoes, 0.263); shoes/shoes_87a3d476-07dc-4ff7-af59-ec1240f95b62.jpg (shoes, 0.250) | No human relevance labels |
| Brown leather jacket | outerwear/outwear_3b67cb0e-eb7c-4f4e-a67a-804ae460932d.jpg (outerwear, 0.243); outerwear/outwear_f13cd156-4221-41da-b606-21445ca4c246.jpg (outerwear, 0.226); outerwear/outwear_aa0d4e07-d760-4706-8e27-5d95de2aecb5.jpg (outerwear, 0.214); tops/longsleeve_9e803923-d851-47e6-8376-6e557abb6dcd.jpg (tops, 0.198); outerwear/outwear_5c4bae39-ff5e-4d76-a2b1-9386906a565b.jpg (outerwear, 0.196) | No human relevance labels |

![Text query retrieval examples](../results/run_after_smoke_20261107_003813/text_query_top5.png)

## Visualizations

- Image query/top-5 contact sheet: `results/run_after_smoke_20261107_003813/image_retrieval_examples.png`
- Text query/top-5 contact sheet: `results/run_after_smoke_20261107_003813/text_query_top5.png`
- Class retrieval chart: `results/run_after_smoke_20261107_003813/class_retrieval.svg`
- t-SNE: Skipped: install requirements-visualization.txt to enable optional t-SNE.

## Comparison with current Dolabi capability

Dolabi's production classifier is a local TFLite six-category classifier; it returns a garment category but does not produce a shared image/text embedding or semantic nearest-neighbor ranking. FashionCLIP was loaded and evaluated for image/text embeddings and category-proxy retrieval. The existing classifier's reported 84.75% on its previously inspected 341-image set is not directly comparable to the category-retrieval metrics above, and that set was excluded here.

## Missing evidence and limitations

1. No human-reviewed image similarity judgments; same-category labels are a coarse proxy.
2. No positive-ID annotations for text queries; text Recall@K, MRR, and mAP cannot be calculated.
3. No human-reviewed outfit compatibility dataset; no compatibility claim or score is produced.
4. No product/person/source identifiers; the data is split by exact and dHash duplicate groups, not identity metadata.
5. Existing dataset class labels do not establish color, pattern, style, occasion, or seasonal ground truth.
6. Results use a small CC0 pilot source and one pinned model revision; they do not establish broad-domain or production quality.
7. t-SNE is exploratory only and cannot establish retrieval quality.

## Recommendation

**Continue research; do not integrate into production.** The pipeline can measure broad category retrieval and expose semantic text-ranking examples, but production value is not established without a separately human-reviewed relevance set, identity-level split metadata, and a comparison using the same retrieval task. Do not interpret FashionCLIP similarity as outfit compatibility.
