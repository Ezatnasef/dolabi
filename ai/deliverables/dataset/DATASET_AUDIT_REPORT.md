# Dolabi Dataset Package Audit

Audit date: 2026-12-02

## Verdict

**PARTIAL.** The dataset documentation, source split inventory, and
reproducibility notebook have been created without copying large datasets or
inventing counts. The historical EfficientNet-B0 92.38% result is present in
an existing report, but the original training notebook, candidate model
artifact, raw predictions, and run logs were not found. The training split
associated with that specific model therefore remains **NOT VERIFIED**.

## Requirement results

| Requirement | Status | Evidence |
|---|---|---|
| Required dataset root and component folder structure | **PASS** | PowerShell/Python directory assertions passed for the requested classification `used_datasets/`, `proposed_datasets/`, `tried_but_not_used/`, `splits/{train,validation,test}/`, `manifests/`; recommendation categories and `splits/`; CatVTON categories, `inference_test_samples/`, and `manifests/`. Each contains explanatory documentation; no dummy dataset files were created. |
| Preserve original deliverables before editing | **PASS** | Recovery copy created at `C:\Users\Nasef\.copilot\session-state\a80ac235-8093-4329-84a7-b7111f6eb54a\files\dolabi-deliverables-dataset-recovery-20261202`; 76 files, 6,705,621 bytes. |
| Classification source split files and counts | **PASS** | Python 3 integrity check verified 3,781 source manifest rows and all 30 source-label counts in `ai/deliverables/dataset/01_clothing_classification/manifests/split_counts.csv`; split totals are 3,068 train, 341 validation, 372 test. |
| Classification source/split manifest hash references | **PASS** | Python 3 recomputed file size and SHA-256 for all 3,781 image paths from `ai/deliverables/01_clothing_classification/dataset/classification_dataset_manifest.json`; all paths, sizes and hashes matched. |
| Training augmentation artifact integrity | **PASS** | Python 3 recomputed SHA-256 for 3,068 source and 3,068 augmented files using `ai/datasets/classification/augmented/train_seed_42/augmentation_manifest.json`; 6,136 hashes matched. |
| Classification production result preserved | **PASS** | `ai/deliverables/01_clothing_classification/model/validation-report.json` records 289 correct of 341, accuracy `0.8475073313782991` (84.75%), with dataset path `ml/dataset/validation`. |
| Production model file integrity | **PASS** | `ai/models/production/dolabi_clothing_classifier.tflite`: 1,112,936 bytes; SHA-256 `9f7463ff991cc8fd88cf6b5583e06518bbfabc437c7241b0031e1b0b79c887b1` (PowerShell `Get-FileHash -Algorithm SHA256`). |
| EfficientNet-B0 92.38% evidence | **PARTIAL** | `docs/final_reports/CLASSIFIER_FINAL_VALIDATION.md` reports 315/341 (92.38%) TFLite accuracy and Dresses 18/32 (56.25%); the report states direct TFLite evaluation. The model file and item-level predictions are absent from the current tree, so this audit did not independently rerun it. |
| Original EfficientNet-B0 notebook search | **PASS** for search completion; **NOT FOUND** for artifact | Ten `.ipynb`-named files were found in the repository tree, including saved CatVTON outputs; none is an EfficientNet classifier training notebook. Git path history for notebook/experiment locations contains no EfficientNet notebook. The archive scan found CatVTON/QA archives and environment archives, not an EfficientNet notebook package. |
| EfficientNet experiment's exact train/validation split | **NOT VERIFIED** | Existing sources disagree: an older report documents 2,454/614/341, while `ai/datasets/manifests/classification_split_seed42.json` records 2,383/508/518. Neither is tied to the 92.38% model artifact. Its reported 341-image evaluation cohort is documented separately and matches the source validation cohort by the final validation report. |
| Recommendation production model correctly characterized | **PASS** | `ai/deliverables/02_outfit_recommendation/README.md` and source identify the production system as rule-based; the review CSV has 42 synthetic rows, 11 scenarios and zero human labels/notes. Its SHA-256 was recomputed and matches the dataset manifest. No ML Train/Validation/Test split is claimed. |
| Recommendation external dataset use | **PASS** for no local evidence | No Polyvore Outfits, Maryland Polyvore, or FashionRec data, manifest, or run log was found. Reports explicitly classify them as proposed/not used and their license/source provenance as unverified. |
| CatVTON pretrained/inference-only status | **PASS** | Pinned references are in `ai/deliverables/03_virtual_try_on_catvton/model/catvton_model_references.md`; weights are link-only and no Dolabi CatVTON training dataset is present. |
| CatVTON QA input integrity | **PASS** | Python 3/Pillow verified hashes and dimensions for the person, garment and mask in `ai/deliverables/03_virtual_try_on_catvton/dataset/qa_case/`; decoded mask values are only 0/255 and manifest semantics are white=replace, black=preserve. |
| CatVTON inference inputs and existing outputs | **PARTIAL** | Ten output PNGs under `ai/catvton/outputs/2026-11-29-results/` passed size, SHA-256 and PNG-header/dimension checks against `03_virtual_try_on_catvton/manifests/inference_samples.json`. The CSV has ten `SUCCESS` rows and mean 121.011 seconds (computed from CSV). Input/run provenance is not independently established; no fresh inference is claimed. |
| No fabricated dataset splits or sample counts | **PASS** | Recommendation and CatVTON have no invented train/validation/test splits. Unknown experimental split counts are marked unknown. |
| Dataset licenses and source metadata | **PARTIAL** | Fashion Product Images Small points to its Kaggle source and recorded MIT metadata check. Local acquisition date and immutable revision are unavailable. Candidate dataset sources/licenses without repository records are not asserted as verified. |
| New JSON manifests and Markdown relative links | **PASS** | Python 3 parsed all four new dataset-package JSON manifests and checked all local relative Markdown links in 19 dataset-package Markdown files; no broken relative links found. |
| Avoid copying large datasets and model weights | **PASS** | Dataset package uses manifests and pointers to existing split files; no dataset corpus, pretrained CatVTON weights, or candidate EfficientNet model was copied into the package. |
| New EfficientNet notebook JSON and kernel metadata | **PASS** | New notebook is nbformat 4 JSON with Python 3 kernel metadata; its code cells parse with Python's AST parser. |
| New EfficientNet notebook data-check cells | **PASS** | Executed all four code cells from `Dolabi_EfficientNetB0_92_38_Experiment.ipynb`; output verified source counts 3,068/341/372, zero manifest hash errors, and candidate checkpoint absent. |
| All `.ipynb`-named repository files are valid notebooks | **PARTIAL** | Nine of ten files parse as nbformat 4. `ai/catvton/outputs/2026-11-29-results/__notebook_source__.ipynb` is plain Python text, not notebook JSON. It is a pre-existing archive/source file and was not modified. |
| No production code or model changes | **PASS** | This task added documentation and a notebook only; no production implementation or model file was edited. |
| Secrets scan of new dataset deliverables | **PASS** | `rg` scan of the new dataset package and new notebook for common GitHub, AWS, Google, API-key, and private-key patterns returned no matches. This does not certify unrelated pre-existing files. |

## Dataset split and hash verification

The source directory was enumerated directly. The observed per-source-label
counts are recorded in
`01_clothing_classification/manifests/split_counts.csv`. Every one of the
3,781 image paths, byte counts and SHA-256 values in
`ai/deliverables/01_clothing_classification/dataset/classification_dataset_manifest.json`
was recalculated and matched. The augmentation manifest's 3,068 source and
3,068 output hashes were also recalculated and matched.

Training augmentation is documented as 3,068 outputs in
`ai/datasets/classification/augmented/train_seed_42/`, with source/output
hashes. It is verified as a generated train-only artifact, not proof that a
specific production or EfficientNet run consumed it.

## Notebook search and EfficientNet blocker

Search covered:

- All `.ipynb` files visible in the repository.
- Current Git-tracked notebook and classifier-experiment paths across refs.
- Repository archives and baseline backup files for notebook/checkpoint/log
  artifacts.
- EfficientNet/B0 terms and the 92.38% result in reports and manifests.

Ten `.ipynb`-named files were found in the full repository walk; one is a
plain-Python archive source incorrectly named with an `.ipynb` extension.
No original EfficientNet training notebook, 92.38% candidate model file,
item-level predictions, confusion matrix, or training log is available in the
current checkout. The report evidence is enough to document the reported
aggregate score but not enough to reconstruct training or independently
verify that score. The newly created notebook is therefore explicitly a
**REPRODUCIBILITY NOTEBOOK – ORIGINAL TRAINING NOTEBOOK NOT FOUND** and does
not claim to have achieved 92.38%.

## Remaining blockers

1. Recover the original EfficientNet experiment notebook, checkpoint/TFLite
   model, and raw predictions if available from the experiment author's
   Kaggle account or another archive.
2. Recover the exact training/validation split manifest, preprocessing,
   augmentation, hyperparameters, training history, and checkpoint-selection
   record for the 92.38% model.
3. Re-run the frozen candidate against the identified test cohort and compare
   item-level predictions with the report.
4. If the reported 341 cohort is to be called an independent test set, resolve
   its naming conflict: the production validation report and source split
   call it validation, while the candidate validation report calls it test.
5. Verify the acquisition record and license terms for any future external
   datasets before downloading or using them.
