# CatVTON Zero-Cost Test Report

**Date:** 2026-11-14  
**Inference budget:** USD 0.00  
**Overall virtual try-on status:** **BLOCKED** — the Kaggle notebook has not run, so no real CatVTON result exists.
**Decision:** **NO-GO** to declaring the feature complete; **GO** to continue the free test after Kaggle's editor session is healthy.

## Deliverables and changed files

- [CatVTON Kaggle notebook](./ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb).
- Flutter workflow integration: `lib/features/try_on/presentation/try_on_screen.dart`, `lib/core/services/manual_try_on_workflow.dart`, `test/unit/manual_try_on_workflow_test.dart`, and `pubspec.yaml`.
- Updated localization source: `lib/l10n/app_ar.arb` and `lib/l10n/app_en.arb`.
- Updated guidance: [FREE_VIRTUAL_TRY_ON_GUIDE.md](./FREE_VIRTUAL_TRY_ON_GUIDE.md), [CATVTON_KAGGLE_NOTEBOOK_SETUP.md](./CATVTON_KAGGLE_NOTEBOOK_SETUP.md), and [CATVTON_LICENSE_AND_USAGE.md](./CATVTON_LICENSE_AND_USAGE.md).
- Completion evidence: `DOLABI_RELEASE_EVIDENCE_2026/20261114_161701_CATVTON_COMPLETION/status.txt`.
- Kaggle editor diagnostics: [sanitized browser/session evidence](../DOLABI_RELEASE_EVIDENCE_2026/20261114_162954_KAGGLE_SESSION_DIAGNOSTIC/diagnostic.txt).
- Detailed recovery report: [2026-11-14 Kaggle recovery](../DOLABI_RELEASE_EVIDENCE_2026/20261114_163721_KAGGLE_RECOVERY/RECOVERY_REPORT.md).
- Android debug APK: `build/app/outputs/flutter-apk/app-debug.apk`.

The prior IDM-VTON notebook and its historical report/evidence were preserved.

## Status summary

| Area | Status | Evidence |
|---|---|---|
| Pinned CatVTON notebook | **PASS** | Notebook uses the pinned author Space source and model revisions documented in [CATVTON_LICENSE_AND_USAGE.md](./CATVTON_LICENSE_AND_USAGE.md). |
| Notebook static validation | **PASS** | Valid notebook JSON; all 9 Python cells compile. The source-staging directory is created before copying pinned source files. |
| App integration | **PASS** | Dolabi prepares the CatVTON notebook and selected image files for the user's manual Kaggle workflow. The debug APK contains both the new CatVTON notebook and the preserved historical IDM-VTON notebook. |
| Free T4 resource path | **PASS (static feasibility only)** | Uses one T4 (`cuda:0`) in FP16; does not pool the two GPUs or use BF16. The notebook requires at least 12 GiB free VRAM and 16 GiB free working storage. |
| Kaggle session / free GPU access | **BLOCKED** | A blank private draft remains at “Loading,” with an `about:blank` editor frame, disabled cell controls, Kaggle editor HTTP 403 errors, and a reCAPTCHA connection error. A previous WebSocket handshake returned HTTP 404. Host DNS/TCP 443 to Kaggle and its proxy works, so this is not evidence of a total local internet outage. The failure occurs before CatVTON is loaded; notebook setup is not implicated. The available client evidence cannot distinguish a transient Kaggle backend issue from this browser/session's reCAPTCHA or proxy path. See the [sanitized diagnostic evidence](../DOLABI_RELEASE_EVIDENCE_2026/20261114_162954_KAGGLE_SESSION_DIAGNOSTIC/diagnostic.txt). |
| Checkpoint downloads | **NOT TESTED** | No weights were downloaded. The notebook is configured to download only pinned, verified sources into the Hugging Face cache. |
| Real inference and valid generated PNG | **NOT TESTED** | No model inference was executed. Dolabi must not present any mock or sample image as a real result. |
| Male and female person cases | **NOT TESTED** | Neither representative case was run through CatVTON. |
| Garment-category coverage | **PASS (scope documented)** | This workflow supports upper-body garments only. Lower-body garments and dresses are out of scope. |
| Import/preview/save/delete of a real CatVTON result | **NOT TESTED** | Existing Flutter tests cover manual workflow and image validation/storage behavior, but no CatVTON-generated image was available for an end-to-end import. |
| Paid inference / Replicate | **PASS (fail closed)** | Replicate service reports unavailable and throws instead of calling a provider; the focused test verifies this. The CatVTON notebook contains no token, Replicate, or paid-provider path. |
| Hosted author demo | **BLOCKED** | The author Space previously failed startup while loading gated `black-forest-labs/FLUX.1-Fill-dev` (HTTP 401). Dolabi does not depend on or automate the demo. |
| Flutter tests | **PASS** | Focused Try-On tests and the full Flutter suite passed: 124 tests. |
| Flutter analysis | **PASS** | `flutter analyze --no-pub` reported no issues. |
| Android debug APK build | **PASS** | `flutter build apk --debug --no-pub` succeeded with Java 20 and a temporary reduced Gradle heap. The original Flutter JDK setting and project Gradle properties were restored afterward. |
| Android API 35 runtime QA | **BLOCKED** | The connected emulator already contains `com.dolabi.app` signed with a different certificate. The installed app and its data were left untouched; the newly built APK was not installed. |

## Feasibility and resource findings

- The user-provided Kaggle allocation was two Tesla T4 GPUs, about 14.6 GiB VRAM per GPU, and 19.5 GiB free working storage. These are prior environment observations, not measurements from a CatVTON run.
- A T4 is compute capability 7.5. The notebook uses FP16 and selects only `cuda:0`; two T4 cards do not combine VRAM. BF16 is not assumed.
- The pinned masked CatVTON workflow's expected checkpoint payload is 5,978,137,116 bytes (about 5.57 GiB), including the inpainting UNet, safety checker, VAE, CatVTON attention, DensePose, and SCHP files. The notebook reuses the Hugging Face cache rather than making a second checkpoint copy.
- The 12 GiB free-VRAM and 16 GiB free-disk checks are preflight gates, not measured CatVTON peak usage. The published `<8 GB` claim is not a T4-FP16 benchmark. Actual peak VRAM, runtime compatibility, and peak disk use remain **NOT TESTED**.
- The notebook stops on missing GPU, insufficient resources, dependency/checkpoint errors, or invalid images. It has no fake-inference success fallback and saves output only after inference and PNG validation.

## Zero-cost and privacy controls

- No paid API, Replicate request, subscription, credit, paid compute, external hosting, public tunnel, or permanent Kaggle service was used or added.
- No personal image was uploaded to Kaggle and no model checkpoint was downloaded.
- A user must explicitly transfer images to a private Kaggle dataset. Kaggle processes them outside Dolabi; Dolabi cannot verify remote deletion. The user must remove Kaggle inputs and outputs manually.
- The existing Replicate integration is retained only as a fail-closed historical service; it is unavailable and cannot return a mock result.

## License and attribution

CatVTON code/checkpoints are associated with **CC BY-NC-SA 4.0**. Provide attribution, retain source/paper/license links, identify adaptations, and follow share-alike terms. The license is non-commercial; no unrestricted commercial-use claim is made. The Stable Diffusion inpainting base model has separate CreativeML OpenRAIL-M terms. Model weights are not redistributed. See [CATVTON_LICENSE_AND_USAGE.md](./CATVTON_LICENSE_AND_USAGE.md).

## Remaining owner actions

1. Restore a healthy Kaggle editor session: complete any normal reCAPTCHA prompt, re-authenticate or retry in a normal browser/network session, and check Kaggle service status. Do not change CatVTON notebook settings to compensate for this editor failure.
2. Import the notebook into a private Kaggle notebook and confirm the editor/kernel works.
3. Enable Internet and an available free T4 accelerator; attach a private dataset containing `person.png` and `garment.png` only after explicitly approving that third-party transfer.
4. Run only the GPU preflight first. If it passes, continue with pinned dependency installation and the male/female upper-body tests; record actual dependency results, elapsed time, peak VRAM, peak disk, and validated PNGs.
5. Import the actual PNG into Dolabi, inspect the preview, explicitly save or discard it, and verify result deletion.
6. Delete the private Kaggle dataset and notebook input/output files after use.
7. Perform API 35 runtime QA on a disposable emulator or another install that does not risk the existing app's data.

**Conclusion:** The zero-cost manual workflow is integrated and the APK builds, but the graduation-project objective of one successful real CatVTON inference is still **NOT TESTED** and the overall try-on feature is **BLOCKED** until Kaggle can run the pinned notebook.
