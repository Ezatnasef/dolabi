# Dolabi Final QA Report

Date: 2026-12-02

## Automated checks

| Test | Status | Result |
|---|---|---|
| `flutter pub get` | PASS | Completed. |
| `flutter analyze` | PASS | No issues found in `application/dolabi_app`. |
| Workspace Problems panel | PASS | No current diagnostics returned. |
| Direct analysis of CatVTON try-on service | PASS | Previously reported missing URI/type errors are resolved. |
| `flutter test` | PASS | Final serial run: 166 passed, 1 skipped. |
| CatVTON Python worker tests | PASS | 27 passed. |
| `flutter build apk --debug` | PASS | APK created; SHA-256 is in the execution report. |
| `flutter build web` | PASS | Build completed; Wasm compatibility warnings remain for the third-party TFLite FFI dependency. |
| APK install and app startup | PASS | App reached Sign in and guest Home on the isolated API 37 AVD; see the emulator screenshots below. |

## Feature/runtime coverage

| Area | Status | Notes |
|---|---|---|
| Login/register/logout against Supabase | NOT TESTED | No test backend or credentials. |
| Local/demo app startup on device | PASS | Sign-in and guest Home rendered on `Dolabi_Demo_Clean_37` (API 37). |
| Basic screen navigation | PASS | Home, Closet, Add Item form, Outfits, Profile, and Try-On information screens opened. |
| Wardrobe CRUD, search, favorites, laundry, planner, statistics | NOT TESTED | Closet and Add Item screens were opened, but no item was saved and these flows were not exercised end-to-end. |
| Recommendation engine | PASS | Automated Flutter suite passed. Engine is rule-based; no production-user/session integration was verified. |
| Classifier inference | NOT TESTED | Model asset exists, but no fresh image inference was run. |
| Arabic/English, RTL/LTR, light/dark on device | NOT TESTED | Device UI opened, but language, direction, and theme variants were not switched and checked. |
| CatVTON inference and result save/reopen | BLOCKED | Kaggle inputs and T4 environment were verified, but no fresh result existed to import or reopen. |
| Two-account isolation / live RLS | NOT TESTED | No database environment was available. |
| Local demo two-account isolation | PASS | Unit tests isolated persisted account repositories. Real browser test confirmed User A persisted after refresh and User B could not see `Demo A Shirt`. |
| Web browser runtime | PASS | Real browser at 390x844 and 1440x900; guest setup, image upload, manual tagging fallback, save, closet search/filter/favorite/detail/edit were exercised. Reload had no console/page/failed-network errors. |

## Emulator evidence

The isolated `Dolabi_Demo_Clean_37` AVD (`emulator-5554`, Android 17 / API 37) was separate from the user's primary Pixel emulator. The installed APK SHA-256 matched the built APK. The app opened to Sign in and guest Home, and the named screens above were navigated. A transient Pixel Launcher ANR appeared during cold boot; after it was dismissed, the app responded normally. No app-level fatal or ANR was found in the inspected logcat. The Try-On screen explicitly describes the manual Kaggle handoff; opening it is not evidence of an inference.

Screenshots captured from the actual emulator:

- [Login](./screenshots/api37-login.png)
- [Guest Home](./screenshots/api37-guest-home.png)
- [Closet](./screenshots/api37-closet.png)
- [Add Item form](./screenshots/api37-add-item.png)
- [Outfits](./screenshots/api37-outfits.png)
- [Profile](./screenshots/api37-profile.png)
- [Try-On information screen](./screenshots/api37-try-on.png)

## Build notes

The Android build succeeded with forward-compatibility warnings for the current Gradle, AGP, and Kotlin versions and an SDK XML tooling-version warning. No build error was reported.

## Continuation verification

| Check | Status | Result |
|---|---|---|
| Current Flutter analysis | PASS | Final run after localization generation: no issues found; 209.8 seconds. |
| Current full Flutter suite | PASS | 170 passed, 1 skipped. |
| New classifier postprocessor tests | PASS | 4 passed, covering Bottoms/Dresses ambiguity, clear Dresses, unrelated labels, invalid output shape, and non-finite output. |
| CatVTON worker suite | PASS | 27 passed in 4.66 seconds; only the existing `pytest-asyncio` fixture-loop-scope deprecation warning was emitted. |
| Android debug APK rebuild | PASS | `flutter build apk --debug --no-pub` succeeded. APK size: 575,929,768 bytes; SHA-256: `C511134C26692307925F8423BFAC9EFEF3212695BDCBBF790AAD2DF9BC123BEC`. |
| Android emulator relaunch after rebuild | BLOCKED | `Dolabi_Demo_Clean_37` booted, but `pm path com.dolabi.app` returned `Can't find service: package`; this build was not installed/launched. |
| User-supplied trousers diagnostics | PASS — inference executed | Current model returned Accessories as argmax (0.430294 and 0.409727); both are below the 0.65 auto-tag threshold. It did not return Dresses as argmax. See the classifier error analysis. |
| Six-category independent regression dataset | NOT TESTED | The validation images and per-image manifest are absent; stored validation metrics are reported as historical data only. |
| CatVTON hosted API and fresh inference | BLOCKED / NOT TESTED | No approved compatible private host or generated output was available. |
| Save/reopen proof from fresh CatVTON output | NOT TESTED | No fresh generated output was available. |
| Android emulator/browser/offline/Arabic-light-dark regression in this continuation | NOT TESTED | Historical checks are not represented as a rerun after these changes. |

The selected Dresses value visible in the user's UI screenshot is not reproduced by the current model outputs for the corresponding supplied diagnostic crops. The current item editor already prevents automatic application below confidence 0.65 and provides a manual category dropdown; the Arabic and English guidance now explicitly directs users to choose/correct the category. A confirmed model-level correction requires source training data and a properly separated evaluation set.

## Closure update

The single-source closure report is [PROJECT_CLOSURE.md](./PROJECT_CLOSURE.md).

Flutter local closure:

- Live Chrome reached the Dolabi auth route and rendered the app; it is evidence of startup/UI rendering, not CRUD completion.
- 24 focused VS Code tests covering wardrobe, classifier, laundry, recommendations, profile, and auth passed.
- Historical real-browser QA remains evidence for local/demo wardrobe flows, but that test run did not include the latest continuation model change.

CatVTON and Supabase remain externally blocked. No old image or notebook editor state was promoted to inference proof.

## Git delivery

- Closure commit: `a01ab1fc3cb12bcd6474af863dafa19bff47b324`
- Pushed to `cleanup/autonomous-20261130`
- Local and remote HEAD match.
