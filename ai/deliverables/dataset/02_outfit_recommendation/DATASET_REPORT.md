# Outfit Recommendation Dataset Report

## Production and experiment context

Dolabi's production recommendation implementation is a rule-based engine.
The source is included in
`ai/deliverables/02_outfit_recommendation/model/production/`. It does not
train on an interaction dataset. Experimental candidate generation/scoring
code is separately packaged and is not connected to the production provider.

No real user interaction history or human relevance labels were found. Do not
describe synthetic candidates, illustrative ranking examples, or the
production rule engine as a trained ML dataset/model.

## Dataset inventory

| Dataset | Category | Source / version | Local path / downloaded | Size, labels and split | License | Evidence and usage |
|---|---|---|---|---|---|---|
| Dolabi recommendation human-review candidate CSV | **TRIED BUT NOT USED** as labeled training or ranking ground truth | Generated project fixture; no external source or dataset version | Present at `ai/datasets/recommendation/evaluation/DOLABI_RECOMMENDATION_HUMAN_REVIEW.csv`; 42 rows | 42 candidate rows, 11 synthetic scenarios; 14 production-rule and 28 experimental-generator candidates; 0 human relevance labels and 0 human notes | Project fixture; not a redistribution of an external dataset | `ai/deliverables/02_outfit_recommendation/dataset/recommendation_dataset_manifest.json` and source CSV. Available for review/export checks only; no training or valid Precision@K/Recall@K/NDCG@K evaluation. |
| Polyvore Outfits | **PROPOSED – NEVER USED** | [Dataset repository](https://github.com/xthan/polyvore-dataset); upstream version not pinned | No local data, manifest, or download record found | Unknown; no splits | Repository lists Apache-2.0; dataset/image rights and terms must be checked separately | External source URL was found during this audit; no source, download, preprocessing, training, or evaluation evidence exists in the Dolabi repository. |
| Maryland Polyvore | **PROPOSED – NEVER USED** | [Dataset repository](https://github.com/hrsma2i/dataset-MarylandPolyvore); upstream version not pinned | No local data, manifest, or download record found | Unknown; no splits | Not verified | External repository identified during this audit; no source, download, preprocessing, training, or evaluation evidence exists in Dolabi. |
| FashionRec | **PROPOSED – NEVER USED** | Original source URL/version not recorded in repository | No local data, manifest, or download record found | Unknown; no splits | Not verified | No source, download, preprocessing, training, or evaluation evidence found. |
| Other recommendation datasets | **NOT VERIFIED** | None identified in tracked source, notebook, manifest, or report evidence | No local dataset found | Unknown | Unknown | No additional dataset was substantiated by repository evidence. |

The source URL for FashionRec was not present in the repository and no
unambiguous official release was identified during this audit. Its source
identity, version, availability, access requirements and license remain
unverified. Polyvore repository links are candidate pointers, not evidence of
Dolabi download or use.

## Splits and usage

No Train/Validation/Test split is documented or created. The application
production model is deterministic rules, not a trained recommender. There are
no ML training examples, no user-interaction history export, and no
human-labeled ranking set. The 42-row candidate CSV is not split into
training, validation and test because those rows are synthetic review
candidates without relevance labels.

Production recommendation history is application state/feedback logic. It is
not a bulk historical interaction dataset and must not be recharacterized as
one. The existence of history code does not establish a training corpus.

## Metrics and limitations

The notebook contains optional, clearly **SIMULATED** ranking arrays for
academic illustration. Those values do not come from the 42-row CSV or real
users. Actual recommendation Precision@K, Recall@K, F1@K, NDCG@K, MAP@K,
Hit Rate@K and MRR are **NOT VERIFIED / NOT CALCULABLE** until human relevance
labels or an independently sourced ground-truth set exists.

## Machine-readable manifest

See `manifests/dataset_inventory.json` for counts, exact local paths, statuses
and evidence references. No dataset files are copied into this component
folder.
