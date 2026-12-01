# Android Release Configuration Audit

Date: 2026-11-13  
Status: configuration inspected; candidate build/install tested; production readiness not established.

- Package: `com.dolabi.app`; version `1.0.0` / code `1`.
- min SDK 24, compile SDK 37, target SDK 36.
- Release APK and AAB build. Both use the Android Debug self-signed certificate and are not Play-release signed.
- Packaged permissions: INTERNET, CAMERA, ACCESS_COARSE_LOCATION, ACCESS_FINE_LOCATION, POST_NOTIFICATIONS, VIBRATE, WRITE_EXTERNAL_STORAGE, READ_EXTERNAL_STORAGE, READ_PHONE_STATE, and the app dynamic receiver permission.
- Launcher activity is exported. Other exported flags are plugin/app components as shown in the merged-manifest evidence; each must remain justified.
- No explicit app network-security config was identified in the inspected configuration. No runtime cleartext-policy test was made.
- Release candidate installed and launched on API 35. This is not a Play submission test.

Evidence: [packaged manifest](./packaged_manifest_permissions_20261113.txt), [artifact metadata/signature](../06_RELEASE_CANDIDATE/release_artifacts_metadata_20261113.txt), [RC report](../08_FINAL_REPORTS/RELEASE_CANDIDATE_REPORT.md).

