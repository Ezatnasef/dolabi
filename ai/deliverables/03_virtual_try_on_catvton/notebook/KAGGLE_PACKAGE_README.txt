DOLABI FREE CATVTON TRY-ON PACKAGE

This ZIP contains:
- person.png: the selected person image
- garment.png: the selected upper-body garment
- manual_mask.png: a black-and-white mask drawn in Dolabi
- catvton_kaggle.ipynb: the pinned CatVTON notebook
- README.txt: these instructions

1. Keep this ZIP private. In Kaggle, create a private Dataset and upload this
   ZIP as its data file. Do not publish the Dataset.
2. Extract this ZIP on your device. In Kaggle Code, import the extracted
   catvton_kaggle.ipynb as a new private notebook.
3. Attach the private Dataset to the notebook. Select a free Tesla T4 GPU and
   enable Internet only as needed to download the pinned model files.
4. Run the notebook cells in order. Inspect the displayed black-and-white mask
   before running the inference cell. White pixels are replaced; black pixels
   are preserved.
5. Download catvton_result.png from Kaggle Outputs. In Dolabi, import the PNG
   from Files or Photos, review it, and explicitly save or discard it.

The notebook checks for an available T4, disk, model revisions, image inputs,
and a non-empty mask. It does not install or replace PyTorch or CUDA. Inference
uses the pinned CatVTON model, FP16, 768x1024, 50 steps, guidance 2.5, and seed
2026. A failed check or inference is an error, not a successful result.

Privacy: Dolabi prepares this ZIP locally and does not upload it. If you upload
it to Kaggle, the selected images leave your device and are processed by
Kaggle. Use private Kaggle notebook and Dataset settings. Kaggle free GPU
availability and quotas are controlled by Kaggle and are not guaranteed.
Delete the private Dataset, notebook outputs, and downloaded package yourself
when finished; Dolabi cannot delete Kaggle copies.

CatVTON is limited here to upper-body clothing. The model/code license is
CC BY-NC-SA 4.0; this is a non-commercial workflow. The inpainting base has
separate license terms. Review the licenses before reuse.
