# Android Runtime Regression QA

Generated: 2026-11-13  
Environment: preserved `Dolabi_API35_SwiftShader_QA_20261112`, Android 15/API 35, Google APIs x86_64, SwiftShader. The AVD was not wiped or deleted.

## Results

| Test | Status | Evidence |
|---|---|---|
| Install and launch Release candidate | PASS | [install record](../06_RELEASE_CANDIDATE/api35_rc_install_20261113.txt), [launch record](../06_RELEASE_CANDIDATE/api35_rc_launch_20261113.txt), screenshots in `06_RELEASE_CANDIDATE` |
| Basic navigation / local guest mode | PASS | `api35_rc_guest_home_20261113.png`, `api35_rc_guest_mode_20261113.txt` |
| Add item from PNG; crop, preview, save | PASS | `release_initial_png_crop_20261113.png`, `release_initial_png_preview_20261113.png`, `release_initial_item_saved_20261113.png` |
| Replace the item's image with JPEG | PASS | `release_replacement_jpeg_crop_20261113.png`, `release_replacement_jpeg_preview_20261113.png`, `release_replacement_saved_20261113.png` |
| Reopen item after force-stop/relaunch | PASS | [post-relaunch item screenshot](../01_ANDROID_RUNTIME_QA/release_item_details_new_image_after_relaunch_20261113.png), [relaunch record](../01_ANDROID_RUNTIME_QA/release_force_stop_relaunch_20261113.txt), [post-restart check](../01_ANDROID_RUNTIME_QA/release_post_restart_image_check_20261113.txt) |
| Old image not shown after replacement | PASS | New image shown in post-relaunch details; old image was not shown |
| Create saved outfit with QA item | PASS | `release_outfit_saved_20261113.png` |
| Delete garment without deleting outfit | PASS | `release_outfit_preserved_after_garment_delete_20261113.png`, [cleanup verification](../01_ANDROID_RUNTIME_QA/release_garment_delete_outfit_preservation_final_20261113.txt) |
| Delete QA outfit and staged QA images | PASS | [QA fixture cleanup](../01_ANDROID_RUNTIME_QA/release_qa_fixture_cleanup_20261113.txt) |
| Preserve unrelated sample records | PASS | Cleanup verification confirms unrelated sample wardrobe/outfits remained |
| App crash/ANR during candidate startup/relaunch | PASS | No Dolabi crash/ANR found in the captured app checks |
| Candidate classifier inference | NOT VERIFIED | Asset packaged, but no classifier inference result was recorded |

The app was explicitly force-stopped, relaunched, and returned to the local guest flow. Resuming guest mode showed the persisted wardrobe and the replacement JPEG. This verifies image persistence after a full process restart; it does not verify Supabase session persistence.

One Android system keyboard process (`com.google.android.inputmethod.latin`) reported an ANR in a runtime log. It was not the Dolabi process. No Dolabi startup crash or ANR was found. See `06_RELEASE_CANDIDATE\api35_rc_launch_20261113.txt`.

The AVD was safely shut down after tests; final `adb devices` showed no devices/emulators. Wi-Fi and mobile data were re-enabled before shutdown. No emulator data wipe or AVD deletion was performed.

## Automated Checks

- Full Flutter suite: 104 passed, exit code 0; [complete log](../05_AUTOMATED_TESTS/flutter_test_final_20261113_115613.log).
- Flutter analyzer: no issues, exit code 0; [complete log](../05_AUTOMATED_TESTS/flutter_analyze_final_20261113_115613.log).
- Release APK and AAB builds succeeded; logs are in `05_AUTOMATED_TESTS` and copied to `06_RELEASE_CANDIDATE`.

