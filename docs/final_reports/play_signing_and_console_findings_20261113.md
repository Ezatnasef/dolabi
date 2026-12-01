# Play Signing and Console Findings

Date: 2026-11-13

- Application ID: `com.dolabi.app`.
- Version: `1.0.0` / code `1`.
- Target API: 36; compile SDK: 37; minimum SDK: 24.
- APK and AAB build, but both use the Android Debug self-signed certificate. Not suitable for Play submission.
- No production/upload key was created, read, or changed.
- No Play Console submission or account access was performed.
- App access instructions/test credentials, content rating, listing icon/screenshots, privacy policy URL, Data Safety answers, and permission declarations remain to be prepared/confirmed.

Evidence: [candidate artifact metadata](../06_RELEASE_CANDIDATE/release_artifacts_metadata_20261113.txt); [Play API policy snapshot](./play_target_api_requirement_20261113.txt).
