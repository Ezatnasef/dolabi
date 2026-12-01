# Dolabi Virtual Try-On

## Status

Dolabi has a consent-based, manual CatVTON workflow. The app prepares a private
package on-device; the user may upload it to a private Kaggle resource, run the
notebook, and import the generated image back into Dolabi. It is not an
automatic hosted inference service.

No verified free, authorized, programmatically accessible endpoint is
available for the app's complete person-image/garment-image-to-result flow.
Paid Replicate inference and scraped browser automation are not used.

## Notebooks

- CatVTON: `ai/notebooks/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`
- IDM-VTON: `ai/notebooks/virtual_try_on/kaggle/idm_vton_kaggle.ipynb`

The app also contains notebook copies under
`application/dolabi_app/ml/virtual_try_on/`; use the `ai/notebooks/` copies as
the canonical standalone research notebooks.

## User workflow

1. In Dolabi, select a person photo and an upper-body wardrobe garment.
2. Paint and inspect the mask in the app. White marks the area to replace;
   black preserves the rest of the image.
3. Create and save the Kaggle ZIP package locally.
4. If the user chooses to proceed, upload the ZIP to a private Kaggle dataset,
   import the CatVTON notebook, and select an available free GPU. Free GPU
   availability, account verification, Internet access, quotas, and runtime
   are controlled by Kaggle and are not guaranteed.
5. Run the notebook and inspect its validation and inference output. Stop if a
   preflight, dependency, model-loading, or inference check fails.
6. Download the validated result image, import it into Dolabi, review it, and
   save it locally.

The workflow supports upper-body garments; lower-body clothing and dresses
are not supported by the current manual notebook integration.

## Privacy and licensing

Images remain local unless the user deliberately uploads the package to
Kaggle. Kaggle will receive and process the selected photos after upload. Keep
the Kaggle dataset private and remove uploaded data and outputs when no longer
needed. Do not commit person/garment photos, package ZIPs, or generated images
to a public repository.

CatVTON is subject to CC BY-NC-SA 4.0 terms. The inpainting base model and
other model artifacts have separate licenses; review each license before
reuse or redistribution. See the execution evidence at
`docs/final_reports/DOLABI_CATVTON_E2E_EXECUTION_REPORT.md` for the previously
recorded manual run and its limitations.
