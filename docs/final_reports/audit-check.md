# FashionCLIP Benchmark Report

## Executive summary

- Status: not run; this is a research-only semantic retrieval benchmark.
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
| Model loading | Not measured seconds (includes network/model-cache effects) |
| Device | Not measured |
| Embedding dimension | Not measured |
| Model weights downloaded | False |
| Memory | peak process RSS Not measured MiB; increase over start Not measured MiB |
| Inference latency | mean Not measured ms/item; median Not measured ms/item; p95 Not measured ms/item |
| Throughput | Not measured images/second |

Model load time may include downloading files on first execution; it must not be interpreted as warm-start load time unless the model cache was already populated. CPU/GPU memory includes framework/runtime overhead.

## Dataset provenance, license, and leakage

- Source: `https://github.com/alexeygrigorev/clothing-dataset-small`
- License evidence: `F:\Projects\Dolabi\dolabi_app\ml\source\clothing-dataset-small\LICENSE` contains CC0 1.0; the repository dataset documentation states that the source permits commercial use. This benchmark uses the repository's existing prepared training partition only.
- Commercial use: source declares CC0; verify upstream provenance/attribution obligations before redistributing images or benchmark artifacts.
- Training-partition images discovered: 2454 valid of 2454 image files.
- Unique representatives evaluated after duplicate filtering: 2408.
- Exact duplicate files removed: 0; perceptual duplicate files removed: 24; cross-label duplicate components excluded: 1.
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

| Macro average | — | 0.000 | 0.000 | 0.000 | 0.000 | 0.000 |

Precision@1/3/5 class-macro: 0.000 / 0.000 / 0.000.

Mean cosine similarity for same-category pairs: Not available; different-category pairs: Not available.

Nearest-neighbor label confusion and Top-5 neighbor-label distribution are saved in `results/audit-check/benchmark.json`. Example category-consistent retrieval: Not available. Category-mismatched example: Not available. These are label-proxy examples, not human-judged wins/failures.

![Class retrieval chart](../results/audit-check/class_retrieval.svg)

## Text-to-image retrieval

These queries produce ranked images and raw cosine scores only. Similarity scores are not calibrated probabilities and do not indicate outfit compatibility.

| Text query | Top-5 results (image id, category, cosine score) | Ground truth |
|---|---|---|


![Text query retrieval examples](../results/audit-check/text_query_top5.png)

## Visualizations

- Image query/top-5 contact sheet: `results/audit-check/image_retrieval_examples.png`
- Text query/top-5 contact sheet: `results/audit-check/text_query_top5.png`
- Class retrieval chart: `results/audit-check/class_retrieval.svg`
- t-SNE: Not run

## Comparison with current Dolabi capability

Dolabi's production classifier is a local TFLite six-category classifier; it returns a garment category but does not produce a shared image/text embedding or semantic nearest-neighbor ranking. FashionCLIP demonstrates an embedding/retrieval capability in this offline benchmark, not a validated production improvement or replacement for classification. The existing classifier's reported 84.75% on its previously inspected 341-image set is not directly comparable to the category-retrieval metrics above, and that set was excluded here.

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
