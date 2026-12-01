# Dolabi Final QA Report

| Area | Status | Evidence |
|---|---|---|
| Flutter analyze | PASS | Previous recorded run: no issues in the reorganized app |
| Flutter tests | PASS | Final run: 163 passed, 1 skipped |
| SQLite/outbox unit coverage | PASS | Previous recorded run covers local reopen, migrations, account isolation, and coalescing |
| Earlier debug APK install and UI flow | PASS | Isolated `Dolabi_Demo_Clean_37` emulator, API 37; prior APK reached guest home and supported local wardrobe CRUD |
| Rebuilt debug APK install | PASS | Updated APK installed on the isolated API 37 emulator; SHA-256 recorded below |
| Final rebuilt debug APK UI launch | PASS | On a cold-booted isolated API 37 emulator, the final APK rendered the actual Flutter sign-in and guest home screens |
| App ANR on final build | PASS | No Dolabi ANR recorded since the final emulator boot; a transient emulator System UI unresponsive prompt appeared and cleared after choosing Wait |
| Isolated emulator process stability | BLOCKED | The latest cold-boot command reached `Boot completed` but the emulator process later exited with code `-1073741819`; this host-side exit does not establish an app ANR, but a stable emulator session should be rechecked |
| Intermediate rebuild startup ANR | BLOCKED | Earlier intermediate APK run recorded `ANR in com.dolabi.app` at 20:46:04 waiting for `FocusEvent`; that run preceded the cold reboot and was not reproducible with the final APK |
| Guest profile and local persistence | PASS | Disposable `Demo` profile and saved garment remained after force-stop/relaunch and resuming guest mode |
| Wardrobe create, image upload, edit, search, favorite, laundry, wear, delete | PASS | One local test garment completed these UI actions; test record deleted afterward |
| Wardrobe image replacement | NOT TESTED | Initial gallery upload was tested; replacing the image on an existing item was not |
| Classifier category inference | PASS | Real TFLite inference on a dress image from the local training split applied category `Dresses` |
| Classifier color inference regression | PASS | Final APK inferred `Blue · #292933` for the tracked dark navy dress and `Dresses` in the actual item editor |
| Classifier confidence value and invalid-image handling | NOT TESTED | Confidence is not displayed in the UI and was not captured; invalid-image path was not exercised |
| Outfit recommendations and save | PASS | Recommendation cards displayed and a look appeared under Saved looks |
| Recommendation scenarios and history | NOT TESTED | Seasonal/weather combinations, repeat suppression, and history were not fully exercised |
| Missing weather data fallback | PASS | With no profile location/current weather, the home weather card displayed a neutral em dash |
| Supabase staging and two-account isolation | BLOCKED | No staging project or disposable test credentials available |
| Live private storage, account switching, and offline sync | BLOCKED | Requires staging credentials and a reachable backend; production credentials/data were not used |
| Recommendation human review | BLOCKED | 42 rows exist; human labels remain blank, so ranking accuracy cannot be claimed |
| Hosted Virtual Try-On inference | BLOCKED | No verified free, authorized programmatic endpoint; the app currently uses the documented manual Kaggle workflow |
| Virtual Try-On full image-to-result flow | NOT TESTED | No person photo was supplied and no remote inference was run; the app correctly requested a profile photo |
| APK build | PASS locally | Debug APK exists at the path and hash recorded below |
| Repository root organization | PASS | Root structure follows the approved project layout |
| Classification dataset audit | PASS | 3,781 official-split images and 3,068 augmented images audited; 0 corrupt images and 0 exact-duplicate groups |
| Official classification split | PASS | 3,068 train / 341 validation / 372 test; source images and the 341-image production holdout remain unchanged |
| Dataset augmentation outputs | PASS | 3,068 app-labeled train-only outputs; 123 accessories, 782 bottoms, 241 dresses, 184 outerwear, 198 shoes, 1,540 tops; manifest verifies 3,068 source/output SHA-256 pairs |
| Dataset source provenance | PASS | Kaggle public metadata checked 2026-12-01; MIT designation and attribution recorded; original acquisition date is not available |
| Near-duplicate review | BLOCKED | Existing source audit has 3,268 perceptual-hash candidate groups at threshold 3; manual review/quarantine is not complete |

## Isolated Android demo evidence

- Emulator: `Dolabi_Demo_Clean_37`, API 37, ADB serial `emulator-5554`.
- APK: `application/dolabi_app/build/app/outputs/flutter-apk/app-debug.apk`.
- Earlier UI-tested APK SHA-256: `DCE65DD3A78C0B2CA292C6B0E35EDFF2833DD447DBC27E89AAC4B77162AF20E5`.
- Final classifier-fix APK SHA-256: `2BC7C2BA0418B521808DC262A269471C82E1031809099BE3A4615E9475C5C12D`.
- Screenshots are retained locally under `testing/evidence/screenshots/android/`; device logs are retained locally under `testing/evidence/logs/`. Both locations are excluded from Git.
- The test garment used `ai/datasets/classification/splits/train/dress/009b3c31-fb62-45c0-be9a-37a5c238cb88.jpg`. It was added in guest mode, categorized as `Dresses`, edited, favorited, searched, toggled into and out of laundry, marked worn once, and deleted after verification.
- The app returned to sign-in after force-stop; choosing “Continue without an account” restored the `Demo` profile and local wardrobe, including the test garment before it was deleted.
- The exact classifier confidence value was not exposed in the UI. The UI applied suggested tags, which code gates at confidence `>= 0.65`; this does not provide the missing measured confidence value.
- The final APK visibly rendered Flutter UI and ran classifier inference on the isolated API 37 emulator. An intermediate install did record an app startup ANR during an emulator focus transition; after a cold reboot it was not reproduced on the final APK. The trace could not be pulled because `/data/anr` is permission-protected on this user build emulator.

## Preserved production baseline

The existing production holdout was not regenerated or modified: 341 images, 289 correct, 84.75% accuracy.

## Remaining acceptance blockers

- Staging credentials are unavailable, so live account separation, private storage, and server/offline synchronization remain blocked.
- No reliable, free, authorized, programmatically accessible Virtual Try-On endpoint has been verified. The manual Kaggle route is not an automatic in-app inference service.
- The transient System UI unresponsive prompt observed during cold boot should be rechecked on a less resource-constrained emulator; the final app itself rendered and had no ANR recorded after boot.
- Manual review/quarantine of perceptual near-duplicate candidates and full recommendation/weather scenario coverage remain outstanding.
