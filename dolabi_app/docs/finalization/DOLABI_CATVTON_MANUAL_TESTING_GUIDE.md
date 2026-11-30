# Dolabi CatVTON Manual Testing Guide

**Purpose:** Personal, temporary testing with the existing CatVTON workflow.
This is not an automatic cloud service. Kaggle supplies a temporary,
quota-limited notebook GPU; the app does not submit jobs to Kaggle or keep a
server running.

## 1. Start Dolabi

From `dolabi_app`, start the existing local Flutter app using its normal
development configuration. For the browser preview on Windows:

```powershell
flutter run -d chrome
```

If your local setup requires `supabase.env.json`, follow the project's private
local setup only. Do not paste that file's contents into chat or commit it.
The production remote try-on flag remains disabled by default; do not enable it
for this manual workflow.

## 2. Select and review inputs

1. Open the Try On screen.
2. Select a temporary person photo. It is separate from the profile photo and
   does not replace or delete it.
3. Select one supported upper-body top from the wardrobe. A photo must be
   available for the selected garment.
4. Review the person and selected-garment previews.
5. Use PNG, JPEG, or WebP images no larger than 20 MiB and 40 million pixels.
   Invalid or oversized images are rejected before full image decoding.
6. Choose **Prepare free Kaggle try-on** and read the consent prompt. Nothing
   is uploaded automatically. Continue only if you explicitly approve sending
   these test images to an external service.

For initial testing, use synthetic images or images explicitly approved for
external processing. Do not use real personal photos without consent.

## 3. Prepare the manual Kaggle inputs

Choose **Share notebook and images**:

- On a platform with a supported share sheet, choose a private destination.
- In Flutter Web, if the browser cannot share files, Dolabi uses the browser
  download fallback. Save `person.png`, `garment.png`, and
  `catvton_kaggle.ipynb` locally. These downloads are not uploads to Kaggle.
- If you dismiss the share sheet, Dolabi reports that sharing was cancelled,
  keeps the job in its waiting state, and removes its temporary share files.

If the browser blocks file download/sharing, stop rather than uploading through
an untrusted service. The app does not use a public tunnel or background
transfer.

## 4. Run the notebook manually

1. Open the reviewed
   [`catvton_kaggle.ipynb`](../../ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb)
   in Kaggle.
2. Use a private Kaggle dataset containing exactly `person.png` and
   `garment.png`; attach it to the notebook.
3. In the configuration cell set `INPUT_MODE = "kaggle_dataset"`. The default
   `public_demo` mode is for public demo images and is not your Dolabi result.
4. Select a free Tesla T4 if available. Verify the allocated device and CUDA
   before model loading. Free GPU availability, session time, and quota are
   not guaranteed.
5. Check every pinned revision and configuration. The notebook's embedded VAE
   is `31f26fde...`; the historical 10/10 baseline used
   `c01e0282...`. The difference is unresolved, so this run is not an exact
   reproduction of that historical baseline. Do not silently substitute one
   for the other.
6. Run only the reviewed CatVTON notebook cells. Do not run appended,
   unrelated cells in the opened private notebook until they have been
   reviewed.
7. On success, the private-input output is
   `/kaggle/working/catvton_outputs/catvton_result.png`. Expected format is a
   readable PNG at 768×1024. The notebook's output checks must pass before
   treating it as a result.
8. Download the PNG to the laptop. Dolabi cannot delete Kaggle datasets,
   notebook inputs, or Kaggle outputs; remove them yourself when finished.

For reproducibility work, record `nvidia-smi`, Python/PyTorch/CUDA and
dependency versions, both VAE runs, model-load time, inference time, peak GPU
memory, and output file size. Compare both VAE revisions only with identical
inputs and inference settings.

## 5. Import and save the result in Dolabi

1. Return to the same Try On job.
2. Choose **Import result from Files** (or Photos) and select the PNG.
3. Confirm that it is the real output of the pinned CatVTON notebook.
   Validation checks the image file; Dolabi cannot independently prove which
   model produced it.
4. Review the imported preview.
5. Choose **Save result on this device** or **Discard imported result**.
   Saved results remain in the existing local result store, separated by
   account. Open the saved-results section to reopen or delete the result.

## Troubleshooting

| Symptom | Action |
|---|---|
| Invalid/oversized image | Re-export as PNG/JPEG/WebP, under 20 MiB and 40 million pixels. |
| Garment cannot be selected for a job | Choose a top with an available photo; lower-body clothing and dresses are unsupported. |
| Browser share is unavailable | Use the built-in download fallback and upload the three files manually. Do not use a public tunnel. |
| Kaggle has no T4 or CUDA is unavailable | Stop; do not infer on the Quadro M1200 without a separate compatibility/VRAM test. Retry later if free Kaggle quota becomes available. |
| Notebook or session disconnects | Reconnect manually and rerun only reviewed cells. A prior saved output is not proof of a current run. |
| Result is missing | Check the notebook's output directory and ensure the private-input mode completed successfully; import the generated PNG, not a public-demo sample. |
| Result source cannot be confirmed | Discard it. Dolabi validates file contents, not model provenance. |

## Known limitations

- Kaggle is a manual, temporary, quota-limited environment; there is no
  verified Dolabi-to-Kaggle API or persistent endpoint.
- A complete Dolabi → T4 CatVTON → Dolabi round trip has not been verified.
- The two VAE revisions remain an unresolved reproducibility difference.
- The Quadro M1200 is not used for inference and has not passed a compatibility
  or VRAM test.
- This workflow does not enable or change the production Supabase try-on path.
- No paid server, GPU, tunnel, or inference service is required or configured.

