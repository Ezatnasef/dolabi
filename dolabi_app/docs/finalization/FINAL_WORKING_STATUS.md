# Dolabi Final Working Status

Generated: 2026-11-14  
Final verdict: **PARTIALLY WORKING**.

This is the latest consolidated status; other reports in this folder are
snapshots from earlier test runs.

Dolabi passes its current Flutter source/test analysis and automated suite, a
Web debug build, and a signed debug APK build. The Web debug app rendered its
authentication screen. Android runtime journeys and CatVTON inference were not
completed. In particular, there is no real CatVTON result image, so the
end-to-end Virtual Try-On feature is **NOT YET WORKING**.

No paid service, production backend, user data, or personal image was used.
The CatVTON workflow remains user-controlled; the app does not automatically
upload personal photos.

## A. Application status

| Area | Status | Evidence and limits |
|---|---|---|
| Flutter Web startup | WORKING | `flutter run -d web-server --web-hostname 127.0.0.1 --web-port 7358 --no-pub` served the app at `http://127.0.0.1:7358`. The Flutter widget inspector showed `AuthScreen`; after restart, Dart runtime-error inspection reported none. This proves startup/rendering only, not the user journeys. |
| Web initial route | PARTIALLY WORKING | The browser initially logged a Flutter route fallback for `/onboarding` (“Could not navigate to initial route”); the app fell back to `/` and later resolved to `/auth`. A full refresh/deep-link matrix was not tested. |
| Android debug build | WORKING | `flutter build apk --debug --no-pub` produced the APK. APK signature, ZIP CRC, package/version metadata, and required assets were verified below. |
| Android install/startup | BLOCKED | No physical device was connected. The disposable API 37 AVD's `system_server` terminated and Package Manager was unavailable; `adb install -r` failed. No uninstall or signing-conflict bypass was attempted. |
| Guest access and local data isolation | TESTED | Automated tests cover separate guest/account local scopes and persistence. The Web/Android guest UI journey was not completed in this run. |
| Login, registration, password reset, logout, account switching | BLOCKED | No authorized Supabase staging project, test account, or inbox was available; no successful live authentication is claimed. |
| Wardrobe CRUD and local persistence | TESTED | Existing automated repository/widget tests passed in the full Flutter suite. Actual device image-picker and restart journeys were not run. |
| Search, filtering, sorting, grid/list, favorites, laundry, bulk actions | NOT TESTED | No full runtime interaction matrix was completed. |
| Outfit recommendations and saved outfits | TESTED | Existing recommendation, eligibility, scoring, builder, saved-outfit, and feedback tests passed. Recommendation ranking code was not changed. |
| Planner, planned outfits, wear history, and statistics | NOT TESTED | No complete runtime journey was executed. |
| Reminders | TESTED | Automated service coverage is included in the test suite; Android permission and notification delivery were not verified. |
| Profile and settings | PARTIALLY WORKING | Profile/localization widget coverage exists, and the Web authentication view rendered. Complete profile editing, persisted theme/language changes, and account lifecycle were not exercised. |
| Arabic, English, and RTL | PARTIALLY WORKING | Arabic and English text rendered in the Web authentication view and existing localization tests passed. The view showed mixed-language text; a complete bilingual/RTL visual review was not done. |
| Manual Try-On selection/import/save/discard | PARTIALLY WORKING | Validation, account ownership, and save/delete behavior are covered by automated tests. The browser-specific IndexedDB test did not complete on Chrome, and no real inference output was available for import. |
| Shipped TFLite classifier | NOT TESTED | The packaged model is 1,112,936 bytes, SHA-256 `9F7463FF991CC8FD88CF6B5583E06518BBFABC437C7241B0031E1B0B79C887B1`; its existing report records 289/341 (84.75%) and labels `tops`, `bottoms`, `dresses`, `outerwear`, `shoes`, `accessories`. The evaluation was not rerun, and no new prediction or on-device latency/memory measurement was made. |
| Supabase remote data and account deletion | BLOCKED | Source and local tests exist, but remote auth, RLS, Storage, Edge Function deployment, and deletion were not tested against staging. |
| Offline synchronization | PARTIALLY WORKING | Local functionality exists. The inspected synchronization path does not establish a durable outbox/retry guarantee; no live offline recovery test was run. |

## B. CatVTON status

**Overall: NOT YET WORKING.** Notebook syntax and configuration are verified;
no Kaggle kernel, checkpoint download, model load, inference, or generated PNG
was produced.

| CatVTON stage | Status | Evidence |
|---|---|---|
| Notebook validity | TESTED | `ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb` parses as JSON: 14 cells, 9 Python code cells; all 9 compile. |
| Pinned implementation | TESTED | Author Space `zhengchong/CatVTON`, revision `24a6952918a8c6168b89ae32ad61e7e447e3987b`. The linked GitHub repository returned 404 during prior inspection, so the notebook uses the author's pinned Space source. |
| CatVTON checkpoint | TESTED | `zhengchong/CatVTON`, revision `2969fcf85fe62f2036605716f0b56f0b81d01d79`, `mix-48k-1024/attention`. No checkpoint was downloaded in this run. |
| Base model / VAE / mask dependency | TESTED | Inpainting base `stable-diffusion-v1-5/stable-diffusion-inpainting` revision `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb`; VAE `stabilityai/sd-vae-ft-mse` revision `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44`; Detectron2 revision `247691a1c292654867deb35cabb27f18d75a1363`. |
| Dependency configuration | TESTED | Notebook pins `accelerate==1.10.1`, `diffusers==0.35.2`, `transformers==4.57.1`, `huggingface_hub==0.36.0`, `safetensors==0.6.2`, `opencv-python-headless==4.11.0.86`, `fvcore==0.1.5.post20221221`, `omegaconf==2.3.0`, `pycocotools==2.0.10`, `iopath==0.1.10`, `yacs==0.1.8`, `termcolor==2.5.0`, `tabulate==0.9.0`, and `cloudpickle==3.1.1`. It checks `numpy<2`, preserves the Kaggle-provided PyTorch version, and pins Detectron2. Installation was not run. |
| License | TESTED | CatVTON code/checkpoint terms are CC BY-NC-SA 4.0; the inpainting base has separate CreativeML OpenRAIL-M terms. Commercial-use rights are not asserted. |
| Kaggle access | BLOCKED | Prior recovery evidence records the blank/loading editor, 403/reCAPTCHA and Jupyter WebSocket 404. This machine has no Kaggle CLI or `C:\Users\Nasef\.kaggle\kaggle.json`; no authenticated kernel was started. |
| GPU/CUDA/disk preflight | NOT TESTED | The notebook is configured for a single T4 and FP16, not BF16. No Kaggle GPU preflight ran in this task. A prior feasibility note describes a 16 GiB free-disk gate; it is not a current runtime measurement. |
| Dependency installation / checkpoint integrity / model loading | NOT TESTED | No runtime session or weights were available. |
| Peak GPU memory / inference time | NOT TESTED | No inference was run; there are no measured values. |
| Person/garment input and mask generation | NOT TESTED | No sample pair was processed. |
| Real inference and valid PNG | BLOCKED | No generated image exists. There is no output image path, dimensions, file size, or visual result to report. |
| Flutter import of actual CatVTON output | NOT TESTED | Unit tests exercise image validation and result storage with test bytes, not a CatVTON-generated result. |
| End-to-end Try-On | BLOCKED | Requires an attended Kaggle sign-in, a successful free GPU preflight and inference, and subsequent manual import of that real output. |

Expected notebook output directory: `/kaggle/working/catvton_outputs`. It
contains no result from this run. The app's manual workflow does not send
photos automatically. A user choosing Kaggle must explicitly upload the
selected inputs and should remove them from Kaggle afterward. The documented
selected checkpoint payload is about 5.98 GB with automatic upper-body masks
or 5.19 GB with an explicitly supplied mask; these are configured file sizes,
not download measurements from this run.

## C. Testing evidence

| Command/check | Result | Evidence |
|---|---|---|
| `flutter analyze --no-pub lib test` | PASS, exit 0 | `No issues found!`; 120.7 seconds. This is the scoped source/test analysis, not a successful full-root analyzer run. |
| `flutter test --no-pub --concurrency=1` | PASS, exit 0 | Flutter runner ended `+126 ~1: All tests passed!` (126 passed, 1 skipped). |
| `flutter build web --debug` | PASS, exit 0 | Successful build from this mission; Wasm compatibility output warned about `dart:ffi` in the TFLite dependency. |
| `flutter run -d web-server --web-hostname 127.0.0.1 --web-port 7358 --no-pub` | PARTIAL runtime pass | Server started and served the authentication UI. Browser automation could not complete a Guest tap; the Flutter Driver extension is not enabled. |
| CatVTON notebook JSON/Python syntax check | PASS, exit 0 | JSON valid; 14 cells; all 9 Python code cells compiled. No inference is implied. |
| `flutter build apk --debug --no-pub` | PASS, exit 0 | Produced `build/app/outputs/flutter-apk/app-debug.apk`. Build output included Gradle/AGP/Kotlin future-compatibility warnings and an `llvm-strip` warning for `armeabi-v7a/libflutter.so`. |
| `apksigner verify --verbose <app-debug.apk>` | PASS, exit 0 | Verified using APK Signature Scheme v2; one signer. This is a debug artifact, not an owner-signed release. |
| APK ZIP integrity and assets | PASS | `zipfile.ZipFile.testzip()` returned `None`; TFLite model and CatVTON notebook were present. APK size: 575,712,459 bytes. |
| APK manifest | PASS | Application ID `com.dolabi.app`; version name `1.0.0`; version code `1`. |
| Chrome IndexedDB-specific test | NOT VERIFIED | VM execution skips the browser-only path. A Chrome/DDC-targeted attempt did not finish during DDC setup and was stopped; browser persistence is not claimed. |
| Android install/runtime | BLOCKED | `adb devices -l` showed no available device. On the attempted disposable AVD, `system_server` exited, Package Manager was unavailable, and `adb install -r` failed. |
| Classifier inference | NOT TESTED | No Android runtime or new model prediction was captured. |
| Kaggle GPU/inference | NOT TESTED | No Kaggle kernel was started. |

The current debug Web server is available at `http://127.0.0.1:7358/`.
The browser initially reported that `/onboarding` was not a registered
initial Flutter route and fell back to `/`; GoRouter subsequently displayed
`/auth`. After hot restart, Dart runtime-error inspection found no runtime
errors. No Guest, wardrobe, or Try-On journey is claimed from that screen.

## D. Android and Web status

### Android

- Debug APK exists at `build/app/outputs/flutter-apk/app-debug.apk`.
- APK archive CRC, v2 signature, package ID, version, TFLite model, and
  CatVTON notebook inclusion were verified.
- The APK was **not installed or launched**. The API 37 disposable AVD's
  `system_server` stopped and `cmd` reported that the `package` service could
  not be found. `adb install -r` failed. No existing app was uninstalled.
- Release APK/AAB signing is not ready: no owner-controlled upload key was
  available. Version code remains `1`.

### Web

- `flutter build web --debug` succeeded and the debug server rendered the
  authentication screen.
- The Flutter widget tree contained the authentication UI; the Dart runtime
  error tool reported no current errors after restart.
- The first load logged an initial-route fallback for `/onboarding`. No
  browser refresh, guest navigation, wardrobe CRUD, Try-On import, or complete
  responsive/mobile viewport matrix was verified.
- The browser-only IndexedDB implementation builds and has automated
  contract/unit coverage; actual Chrome persistence remains unverified.

## E. Changed, added, and generated files

The workspace has no Git metadata, so a machine-generated complete diff is
unavailable. The following is the known file inventory from the completion
work and its recorded changes. No files are known to have been removed.

### Application and Web Try-On changes

| File | Change |
|---|---|
| `README.md` | Corrected the paid-inference and manual CatVTON guidance and distinguished classifier evaluation figures. |
| `pubspec.yaml` | Added direct `web` dependency for browser IndexedDB support. |
| `pubspec.lock` | Updated dependency resolution for `web`. |
| `lib/core/services/web_try_on_image_store_contract.dart` | Added the browser image-store contract. |
| `lib/core/services/web_try_on_image_store_stub.dart` | Added non-Web implementation stub. |
| `lib/core/services/web_try_on_image_store.dart` | Added platform-selecting image-store entry point. |
| `lib/core/services/web_try_on_image_store_web.dart` | Added IndexedDB-backed Web image storage. |
| `lib/core/services/manual_try_on_workflow.dart` | Added account-scoped Web result save/read/delete behavior and image validation integration. |
| `lib/core/services/account_local_data_cleaner.dart` | Added cleanup of the deleting account's Web Try-On images. |
| `lib/features/try_on/presentation/try_on_screen.dart` | Added saved Web-image preview and `blob:`/`data:` import handling. |
| `test/unit/manual_try_on_workflow_test.dart` | Added/updated Web result persistence and account-isolation coverage. |
| `test/unit/account_local_data_cleaner_test.dart` | Added Web-image ownership/cleanup coverage. |
| `test/web_try_on_image_store_test.dart` | Added browser IndexedDB test; actual Chrome run is not verified. |

### Finalization reports

- `docs/finalization/BASELINE_REPORT.md` — project baseline and evidence.
- `docs/finalization/CORE_FEATURES_AUDIT.md` — feature status matrix.
- `docs/finalization/ACCOUNT_ISOLATION_REPORT.md` — local scope/isolation evidence.
- `docs/finalization/SUPABASE_RLS_REPORT.md` — static policy findings and live-test limits.
- `docs/finalization/OFFLINE_SYNC_REPORT.md` — offline/synchronization limits.
- `docs/finalization/ACCOUNT_DELETION_PRIVACY_REPORT.md` — deletion/privacy evidence.
- `docs/finalization/CLASSIFIER_RELEASE_REPORT.md` — shipped model identity and evaluation.
- `docs/finalization/CATVTON_VERIFICATION_REPORT.md` — notebook and inference status.
- `docs/finalization/ANDROID_RELEASE_REPORT.md` — build, signing, and runtime status.
- `docs/finalization/SECURITY_AUDIT.md` — bounded static security findings.
- `docs/finalization/FULL_REGRESSION_REPORT.md` — regression tests and journey matrix.
- `docs/finalization/FINAL_GO_NO_GO_REPORT.md` — prior release decision.
- `docs/finalization/FINAL_WORKING_STATUS.md` — this consolidated status report.

### Generated build artifact

- `build/app/outputs/flutter-apk/app-debug.apk` — debug APK generated for
  verification; not a production-signed release.

The CatVTON notebook, model weights, recommendation ranking logic, production
database, and credentials were not changed during this verification pass.

## F. Remaining blockers and exact next actions

1. **Real CatVTON inference and result import**
   - Blocked by: no authenticated Kaggle session; local Kaggle CLI and
     credentials file are absent, and previous browser recovery encountered
     403/reCAPTCHA and Jupyter WebSocket failures.
   - Already implemented: pinned notebook, T4/FP16 preflight, checkpoint
     integrity checks, input/mask/inference/output validation, and manual
     Flutter import/storage workflow.
   - Next action: in an attended browser, sign into Kaggle and resolve its
     verification; launch an eligible free T4 kernel; run preflight first;
     then run the notebook using legally usable, non-sensitive test images.
     Import and inspect the actual generated PNG in Dolabi. No success can be
     claimed before that full run.

2. **Android runtime**
   - Blocked by: no connected device and the attempted disposable AVD lost
     `system_server`/Package Manager.
   - Already implemented: debug APK builds and its archive, signature, manifest,
     and required assets are verified.
   - Next action: use a stable separate disposable emulator/device, install
     without uninstalling the user's existing application, then run startup,
     Guest, image picker, persistence, and Try-On import journeys.

3. **Live authentication, sync, and remote account deletion**
   - Blocked by: no authorized non-production Supabase staging environment or
     test accounts.
   - Already implemented: local account separation, local deletion cleanup,
     auth and remote service code, migrations, and automated local tests.
   - Next action: provide an owner-authorized staging project, two test
     accounts, and a test inbox; test only in staging. Do not run destructive
     production operations.

4. **Production Android release**
   - Blocked by: owner-controlled signing credentials are not present, and
     version code is still `1`.
   - Already implemented: conditional release-signing configuration and a
     verified debug APK.
   - Next action: increment the version code and sign/build APK/AAB in an
     owner-controlled secure environment. Do not send signing secrets in chat.

5. **Browser-only IndexedDB persistence**
   - Blocked by: the Chrome/DDC test did not complete; VM tests skip the
     browser-specific execution.
   - Already implemented: IndexedDB storage, account scoping, cleanup, and
     automated test coverage.
   - Next action: run `test/web_try_on_image_store_test.dart` on a working
     Chrome/DDC test target and verify save/read/delete across a page reload.

6. **Classifier runtime**
   - Blocked by: no Android runtime target.
   - Already implemented: packaged production TFLite asset and existing
     validation metadata.
   - Next action: on a supported disposable Android device, load the shipped
     model, record real predictions and latency/memory, and compare only against
     the existing fixed evaluation protocol. Do not replace the model without
     measured improvement.

## G. Final verdict

**PARTIALLY WORKING.**

Flutter analysis, automated tests, Web debug build/startup, and debug APK
integrity checks passed. The current evidence does not establish all Android
journeys, live Supabase behavior, on-device classifier execution, browser
IndexedDB persistence, or a real CatVTON result. In accordance with the
required evidence standard, CatVTON is **NOT YET WORKING**, and the project
cannot be called fully working or release-ready.
