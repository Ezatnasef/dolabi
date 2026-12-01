# Release Candidate Report

Generated: 2026-11-13  
Package: `com.dolabi.app`  
Version: `1.0.0` / version code `1`

## Build Results

| Artifact | Status | Size | SHA-256 |
|---|---|---:|---|
| [dolabi_release_rc_20261113_115948.apk](../06_RELEASE_CANDIDATE/dolabi_release_rc_20261113_115948.apk) | PASS: built and installed | 92,818,283 bytes | `D33056F3ABF42AC3B57AF7B6D9EF39A3B161CCBAB64AACB772AD9513AB40D217` |
| [dolabi_release_rc_20261113_115948.aab](../06_RELEASE_CANDIDATE/dolabi_release_rc_20261113_115948.aab) | PASS: built and verified | 86,838,923 bytes | `CAB01D60C7A25F7ECAB6EA9F748DCEFCD7063977541DBD6BAD623A8410B5700B` |

Build logs: [APK build](../06_RELEASE_CANDIDATE/flutter_build_release_apk_20261113_115948.log), [AAB build](../06_RELEASE_CANDIDATE/flutter_build_release_aab_20261113_115948.log), and [artifact verification](../06_RELEASE_CANDIDATE/release_artifacts_metadata_20261113.txt).

Both artifacts are signed with the Android debug certificate (`C=US, O=Android, CN=Android Debug`). The AAB signature verifies cryptographically, but its signer is self-signed/debug. Neither artifact is suitable for public Play submission. No signing configuration or credentials were changed or generated.

## Validation

- Full Flutter tests: 104 passed, exit code 0.
- `flutter analyze`: no issues, exit code 0.
- Release APK installed and launched on the preserved API 35 SwiftShader AVD.
- Basic navigation and local guest flow succeeded.
- PNG create and JPEG replacement flow succeeded; replacement persisted after force-stop/relaunch.
- Candidate APK contains `assets/models/dolabi_clothing_classifier.tflite` (1,112,936 bytes). Actual candidate classifier inference was not recorded.
- See It On You initial UI/disclosure was checked. No upload or inference request was submitted.
- No Dolabi startup crash/ANR was found. One system keyboard ANR was logged separately and did not originate from the Dolabi process.

The saved `android/local.properties` was restored byte-for-byte; see [restore evidence](../06_RELEASE_CANDIDATE/local_properties_restore_20261113_115948.txt). The AVD was shut down without wiping or deleting it.

## Release Gate

This is a **debug-signed internal QA candidate**, not a production-ready release. Before release, build with the owner-controlled upload/release signing configuration, verify the signing lineage, increment version code, rebuild APK/AAB, and repeat validation.

