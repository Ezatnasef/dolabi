# Android Release Report

Generated: 2026-11-14  
Release readiness: **NO-GO**.

## Configuration reviewed

- Application ID: `com.dolabi.app`.
- Version: `1.0.0+1`; increment the version code before distribution.
- Minimum SDK: 24; compile SDK: 37; target SDK: 36.
- Gradle wrapper: 8.14.0; Android Gradle Plugin: 8.11.1; Kotlin Gradle Plugin:
  2.2.20.
- Release signing uses the owner-supplied `DOLABI_UPLOAD_*` environment values
  only when all required values are present. None were set during this audit.
- Manifest includes INTERNET, CAMERA, coarse/fine location, and notification
  permissions; removes READ/WRITE_EXTERNAL_STORAGE and READ_PHONE_STATE from
  the app declaration. Merged plugin manifest review and permission rationale
  still require a release build/Play review.

## Build and runtime status

| Check | Status | Evidence |
|---|---|---|
| Debug APK | PASS | `flutter build apk --debug --no-pub` completed and produced a 530,250,603-byte APK. `apksigner verify --verbose` passed (v2); ZIP integrity passed and the TFLite, CatVTON, and IDM-VTON assets are present. |
| Release APK | NOT TESTED | Not started; owner signing variables are absent. |
| Release AAB | NOT TESTED | Not started; owner signing variables are absent. |
| Release signature | BLOCKED | No owner-controlled upload key available. Never distribute a debug/unsigned artifact. |
| Connected device/emulator | BLOCKED | `adb devices -l` returned no devices. |
| Install, launch, CRUD, classifier, planner, account switching, Try-On import | NOT TESTED | No safe runtime target was connected. |
| API 35 historical smoke evidence | PASS | 2026-11-13 report records a clean sign-in screen on a side-by-side QA package; broad journeys were not repeated. |

Flutter printed compatibility warnings during the current build attempt: its
support for Gradle 8.14.0, AGP 8.11.1, and Kotlin 2.2.20 is expected to be
dropped in a future release. These warnings do not by themselves prove the
build fails. Android SDK tooling also warned that it encountered SDK XML v4
while understanding up to v3.

The debug APK build logged an `llvm-strip` section-table error for
`armeabi-v7a/libflutter.so` but still completed with exit 0. The archive is
valid and signed, but its unusually large size and native-library warning
require runtime verification before using it as release evidence. No emulator
was available, so install/launch behavior remains untested. The retry used JDK
20 and a temporary 2 GiB Gradle heap; the original Flutter JDK and 8 GiB
Gradle heap settings were restored afterward.

## Owner actions

1. Provide the owner-controlled upload key through a secure build environment;
   do not send passwords or keystore files in chat.
2. Increment the version code and build/sign APK/AAB using the owner's key.
3. Verify artifact signatures and install on a separate disposable device or
   emulator. Do not uninstall or overwrite the user's existing app to bypass a
   signing mismatch.
4. Complete runtime checks for guest mode, image selection/classification,
   wardrobe CRUD, recommendations, planner, offline behavior, account
   switching, and Try-On result import.

See the [final decision](./FINAL_GO_NO_GO_REPORT.md).
