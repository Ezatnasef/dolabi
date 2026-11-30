# FashionCLIP Benchmark Report

## Executive summary

- Status: model_load_blocked; this is a research-only semantic retrieval benchmark.
- Model load error: The pinned checkpoint download repeatedly timed out and then failed with DNS/connection resets from Hugging Face CDN. No complete checkpoint was loaded. The incomplete weight shard was removed after the failed attempts.
- Cache note: one initial startup attempted loading before the isolated cache setting took effect and touched the default Hugging Face cache. Only the exact incomplete weight blob created by that attempt was removed; pre-existing cache metadata was left intact. The corrected runner forces all subsequent cache access into this benchmark directory.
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
| Architecture (model card) | Fashion-tuned ViT-B/16 CLIP image/text encoder |
| Model loading | Not measured; load blocked (includes network/model-cache effects) |
| Device | Not measured |
| Embedding dimension | Not measured |
| Complete model weights downloaded | No |
| Incomplete shard downloaded before cleanup | Yes; partial only, then removed |
| Model snapshot cached size | Not measured |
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
- Images excluded for cross-label duplicate ambiguity: part of the one cross-label component; no category was assigned to those ambiguous duplicates.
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

Not measured: no model was loaded or evaluated.

Precision@1/3/5 class-macro: Not measured.

Mean cosine similarity for same-category pairs: Not measured; different-category pairs: Not measured.

Nearest-neighbor label confusion and Top-5 neighbor-label distribution are saved in `results/run-20261106T234200Z/benchmark.json`. Example category-consistent retrieval: Not available. Category-mismatched example: Not available. These are label-proxy examples, not human-judged wins/failures.



## Text-to-image retrieval

These queries produce ranked images and raw cosine scores only. Similarity scores are not calibrated probabilities and do not indicate outfit compatibility.

Not measured: no model was loaded or evaluated.



## Visualizations

No retrieval visualizations were generated because the model was not evaluated.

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
