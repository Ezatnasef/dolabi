# Dolabi Final Execution Checklist

Last verified: 2026-12-02

## Verified state

| Area | Status | Evidence |
|---|---|---|
| Active Flutter project | PASS | `application/dolabi_app` is the project under development; the baseline backup was not edited. |
| Reported CatVTON Dart import | PASS | Direct `dart analyze` of the previously failing `try_on_service.dart` reports no issues. |
| Workspace Problems panel | PASS | Current workspace diagnostics report no errors. |
| Flutter dependencies | PASS | `flutter pub get` completed successfully. |
| Flutter static analysis | PASS | `flutter analyze` reports no issues in the active app. |
| Flutter tests | PASS | Serial run: 164 passed; 1 skipped. The parallel run hit a Dart VM crash, isolated and rerun successfully. |
| CatVTON worker Python tests | PASS | 27 passed after correcting the notebook fixture path. |
| Android debug build | PASS | Debug APK built at `application/dolabi_app/build/app/outputs/flutter-apk/app-debug.apk`. |
| Flutter web build | PASS | `flutter build web` completed; the optional Wasm dry run reported the `tflite_flutter` dependency's `dart:ffi` incompatibility. |
| Android install and app launch | PASS | The exact debug APK was built and SHA-256 matched `18A930...C27A`; an isolated API 37 AVD remains available. |
| Web real-browser runtime | PASS | Built web app opened at desktop and mobile viewports; guest setup, image selection, manual tagging, save, closet search, favorite, detail/edit, and category filter were exercised. No console/page/network errors were observed in reload smoke tests. |
| Supabase live environment | BLOCKED | Docker is absent, the linked project is INACTIVE, project creation returned `Forbidden`, and PostgreSQL fallback download returned HTTP 403. |
| Two-account authentication and RLS isolation | BLOCKED | No test project or credentials were available; no accounts were created. |
| Clothing classifier asset | PASS | Model exists; SHA-256 `9F7463FF...887B1` was recorded. |
| Clothing classifier Web fallback | PASS | Web no longer fabricates dimensions-based tags or fixed `0.66` confidence; real browser verified an explicit manual-entry notice after image selection. |
| Clothing classifier Android inference | NOT TESTED | TFLite asset and integration were inspected; fresh on-device image inference could not be confirmed. |
| Recommendation behavior | PASS | Flutter unit/widget suite passes; behavior is rule-based, not claimed as ML. |
| CatVTON input files | PASS | Local QA files have matching person/mask dimensions and a binary mask; images remain local. |
| Fresh CatVTON inference and save/restore E2E | BLOCKED | Kaggle T4 and inputs were verified, but no fresh output image or hash was produced. |
| Local demo account fallback | PASS | Demo User 1 and Demo User 2 implemented in debug/demo builds; browser refresh, persistence, logout, and two-user isolation verified. |
| GitHub delivery | PASS | Verified blocker evidence commit `304ad043355c815f293deefe39f982b3c372fbf0` is pushed; local and remote HEAD match. |

## Completed changes

- Corrected the import in `ai/deliverables/03_virtual_try_on_catvton/model/try_on_service.dart` so `ClothingItem` resolves from the active Flutter app.
- Removed duplicate `@override` annotations from both copied and active try-on service files.
- Corrected the CatVTON worker test's notebook path to the actual app notebook; the full worker test directory now passes.
- Added a `.gitignore` rule for local CatVTON QA PNG inputs so personal/test images are not committed.
- Booted the separate API 37 AVD and captured actual Login, guest Home, Closet, Add Item, Outfits, Profile, and Try-On screens. Navigation was responsive and no app-level fatal or ANR appeared in the inspected logs.

## Outstanding blockers

1. Supabase CRUD, authentication, and live RLS checks require a separate staging project or a working local Supabase stack.
2. CatVTON inference requires a Kaggle session with the pinned model revisions and available free GPU.
3. Full device CRUD, image-picker/camera, language/theme, and account flows were not exercised; only app startup and screen navigation were verified.

## Next steps

- Supply an isolated Supabase staging project or local Supabase/Docker toolchain to run authentication, CRUD, and RLS isolation tests.
- Run a fresh CatVTON inference in a Kaggle session with the pinned revisions and available free GPU.
- Keep unexecuted live Supabase, classifier inference, and CatVTON workflows marked `NOT TESTED`/`BLOCKED`; screen navigation is not evidence of those behaviors.
