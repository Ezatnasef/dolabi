# Dolabi CatVTON End-to-End Execution Report

## 2026-11-29 fresh execution update

**Overall:** PARTIAL PASS. Genuine CatVTON inference passed on the active
Tesla T4 Kaggle kernel. Mobile import/save/reopen and APK runtime remain
unverified because no Android device is connected.

| Requirement | Status | Evidence |
|---|---|---|
| Synthetic person/garment/mask QA | PASS | Synthetic adult person generated locally in Kaggle at 768x1024; synthetic person SHA-256 `42cb854c1fa3c1063d5794eaec16d678f682eba4de87578c3356c2700ee82495`; binary mask visually reviewed; white replacement area 31.77%; bounds `(102,324,615,1021)` |
| CatVTON pipeline load | PASS | Pinned CatVTON pipeline loaded with FP16 on GPU 0 Tesla T4 |
| Genuine inference | PASS | 50/50 steps completed in 115.0 seconds; 768x1024 PNG; settings FP16, guidance 2.5, seed 2026 |
| Generated output integrity | PASS | Kaggle displayed and validated `catvton_result.png`; SHA-256 `fefc40150c70c48722f569a8a83a2c6cf2883dd15360184ceb75a9606cdf87da`; peak allocated/reserved VRAM 4.89/5.84 GiB |
| Visual review | PASS | Result preview shows the synthetic person wearing the selected light T-shirt without an obvious pose/background failure |
| Local APK build | PASS | `flutter build apk --debug --no-pub`; exit 0 |
| APK package and signature | PASS | Package `com.dolabi.app`, version `1.0.0`/`1`; 575755239 bytes; SHA-256 `417e37bfa99e65059420ed8b3d7933cae13bd2a231c5bb9cde113298d966dddc`; v2 APK signature verified with Android Debug certificate |
| Flutter analyze | PASS | exit 0; no issues |
| Flutter tests | PASS | exit 0; 136 passed, 1 skipped |
| Python worker tests | PASS | package-root `python -m pytest -q`; exit 0; 27 passed |
| Android runtime/import/save/reopen | BLOCKED | No ADB devices are attached; `emulator-5554` was not touched |
| Local persisted result bytes | BLOCKED | The VS Code browser bridge could not persist the Kaggle file to Windows; no fake or reconstructed PNG was substituted |

> **Current execution snapshot — 2026-11-22:** BLOCKED. The approved VAE was verified in an earlier run, but the current Kaggle notebook cannot start its kernel (reCAPTCHA/Jupyter connection failure). No fresh inference or import was completed. The latest APK built, but its AVD install and launch were not verified.

The current full report is also maintained at [`dolabi_app/docs/finalization/DOLABI_CATVTON_E2E_EXECUTION_REPORT.md`](./dolabi_app/docs/finalization/DOLABI_CATVTON_E2E_EXECUTION_REPORT.md).

**Updated:** 2026-11-22  
**Overall:** BLOCKED — current Kaggle kernel and isolated Android AVD are unavailable; no fresh CatVTON inference or import was completed.  
**Scope:** Continue using the approved VAE revision, execute feasible local checks, and preserve the existing Pixel installation and production Supabase configuration. See the [current execution report](./dolabi_app/docs/finalization/DOLABI_CATVTON_E2E_EXECUTION_REPORT.md) for this run's evidence and blockers.

## Historical status snapshot — 2026-11-21

The following table records the previous execution only. Its GPU, APK-install, and runtime claims are historical and must not be interpreted as verification of the 2026-11-22 build or Kaggle session.

## Status Summary

| Step | Status | Evidence |
|---|---|---|
| Full-project backup | NOT REQUIRED | User said not to delay execution for a backup. No source files were changed in this continuation. |
| Kaggle account and existing notebook | PASS | Authenticated Kaggle session remained open on the existing `ezatnasef/catvton-kaggle` notebook. |
| Fresh GPU and CUDA check | PASS | Fresh `nvidia-smi`: GPU 0 Tesla T4, 14,759/15,360 MiB free; GPU 1 Tesla T4, 14,909/15,360 MiB free. PyTorch reported CUDA available, CUDA 13.0, device 0 Tesla T4. |
| Protected environment versions | PASS | NumPy 2.1.3, PyTorch 2.11.0+cu130, torchvision 0.26.0+cu130, and CUDA 13.0 were unchanged. |
| Approved VAE revision and file integrity | PASS | VAE revision `31f26fdeee1355a5c34592e401dd41e45d25a493` was downloaded and its pinned snapshot/file checks passed. `diffusion_pytorch_model.safetensors` (334,643,276 bytes), SHA-256 `a1d993488569e928462932c8c38a0760b874d166399b14414135bd9c42df5815`. |
| Other model revisions | PASS | CatVTON source `24a6952918a8c6168b89ae32ad61e7e447e3987b`; checkpoint `2969fcf85fe62f2036605716f0b56f0b81d01d79`; base model `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb`. No other model revision was changed. |
| Manual-mask code path | PASS | The pinned implementation's manual path bypasses `AutoMasker`/Detectron2; white denotes the replacement/inpainting region and black denotes the preserved region. No Detectron2 installation or NumPy downgrade was performed. |
| Original synthetic input files | FAIL | Kaggle validation reported `/kaggle/working/catvton_e2e/person.png` missing; `person.png`, `garment.png`, and `manual_mask.png` were absent from the expected Kaggle paths. A workspace search also found no matching files. No images or masks were reconstructed from their hashes. |
| Fresh input alignment/display validation | NOT TESTED | The original input files were unavailable in this active session, so current dimensions, mask pixels, and visual alignment could not be revalidated. |
| Base pinned dependency imports | PARTIAL | The pinned base dependencies were installed without changing NumPy/PyTorch/CUDA/torchvision. `tokenizers==0.22.2` was installed because it satisfies Transformers 4.57.1's declared range. A fresh Python process imported it as 0.22.2; the already-running notebook kernel still reported the previously loaded module as 0.23.3. |
| VAE component load | PASS, PRIOR CHECK | The approved VAE was observed as `AutoencoderKL`, FP16 on `cuda:0` during the earlier candidate-revision load. |
| Complete CatVTON pipeline load | FAIL | A fresh reload using the pinned dependency set failed while loading `StableDiffusionSafetyChecker`. Exact error: `TypeError: PreTrainedModel.initialize_weights.<locals>.smart_apply() missing 1 required positional argument: 'is_custom_code'`. No alternative dependency/model revision was applied. |
| Actual inference | BLOCKED | No inference call ran: required inputs were missing, and the fresh complete-pipeline load failed before inference. |
| New PNG, integrity, dimensions, and visual transfer | NOT TESTED | No new `catvton_result.png` exists from this run. No historical or mock image is presented as a new result. |
| Import/save/reopen persistence in Dolabi | BLOCKED | No verified new CatVTON output was available, and the app did not reach an interactive screen on the clean AVD. |
| Flutter analyzer | PASS | `flutter analyze` reported no issues. |
| Flutter tests | PASS | `flutter test`: 132 passed, 1 skipped; exit code 0. |
| Python worker tests | PASS | `python -m unittest discover -s tests -v`: 22 passed; exit code 0. Only missing test dependencies were installed in the local `.venv`; the complete worker lock was not installed. |
| Debug APK build | PASS | `flutter build apk --debug` completed with exit code 0. APK: [app-debug.apk](./dolabi_app/build/app/outputs/flutter-apk/app-debug.apk), 575,752,737 bytes, SHA-256 `AA71DEDA233D8B3F94F793D9117D4C748BE7788222A83125A0DC2BA1DAB7A3D9`. |
| Clean Android 17 / API 37 AVD | PASS | Used `emulator-5558` (`Dolabi_HostCrash_Isolation`); `com.dolabi.app` was absent before installation. It remained installed after an AVD reboot. The test AVD was shut down after evidence capture; Pixel `emulator-5554` remained connected and was not modified. The API 35 AVD was also not modified. |
| APK installation | PASS | Streamed install on `emulator-5558` returned `Success`. |
| MainActivity process launch | PASS | `com.dolabi.app` process and `com.dolabi.app/.MainActivity` became active. |
| Usable Dolabi UI / Try-On screen | FAIL | The clean AVD repeatedly displayed a System UI ANR. After waiting and relaunching, the app remained on the Flutter native splash screen; the Try-On screen did not appear. Screenshot: [DOLABI_CATVTON_CLEAN_AVD_STARTUP.png](./DOLABI_CATVTON_CLEAN_AVD_STARTUP.png), SHA-256 `015700635ED98520862C3DD24EF0448892FAD641DA411AD5BCF5F4E8941C6E76`. |
| Production Supabase and app source | PASS | No production Supabase settings or Flutter source files were changed. |

## Input Fingerprints from the Earlier Report

The earlier report recorded these synthetic file hashes, but those files were not present in the current Kaggle runtime and were not used for inference:

- `person.png`: `f3839b80aed4234dcea12e0aaba82e27ca0476dcda619e8c28fcb0671561e4ad`
- `garment.png`: `9605283506301a57420f198a588e36dcc53f0ce8e9d11887fdc8b223c64517f6`
- `manual_mask.png`: `3c1c112bcdd234c1c6b17325440eec6211cad206a189252569f22cb47c6dedd3`

These are historical fingerprints only, not proof that the files remain available. They cannot be used to reconstruct the images or mask.

## Blockers recorded in the historical snapshot

1. **Restore inputs:** Upload the original `person.png`, `garment.png`, and `manual_mask.png` to the active Kaggle session at `/kaggle/working/catvton_e2e/`. If they are no longer available, a new synthetic input set would be a different test and needs explicit approval.
2. **Dependency compatibility:** The approved VAE revision and all other model pins remain intact. The pinned dependency reload raises the Transformers `smart_apply` TypeError above. Proceeding requires an approved, verified compatibility change; none was made.
3. **Android UI:** The APK is installed on the separate clean API 37 AVD, but the emulator's System UI ANR and persistent Flutter splash prevented navigation to Try-On. No persistence claim is possible.

Those blockers describe the historical run. For current blockers and the exact user actions needed to proceed, see the [current execution report](./dolabi_app/docs/finalization/DOLABI_CATVTON_E2E_EXECUTION_REPORT.md). No inference, visual transfer, Dolabi import, or save/reopen success is claimed for the current run.
