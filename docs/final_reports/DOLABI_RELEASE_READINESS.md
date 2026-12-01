# Dolabi Release Readiness

## Decision: NO-GO

The Flutter source/test suite passes the executed checks, but the project is
not ready for public production distribution. Release signing is absent, live
backend controls and device behavior are unverified, and recommendation
quality has no human labels.

## Build and package facts

| Artifact / check | Result |
|---|---|
| Application ID / version | `com.dolabi.app`, `1.0.0+1`; increment version code before distribution. |
| Debug APK | Built at `dolabi_app/build/app/outputs/flutter-apk/app-debug.apk`, 530,357,005 bytes. `apksigner` verifies the v2 signature; this is a debug artifact and was not installed. |
| Universal release APK | Built at `dolabi_app/build/app/outputs/flutter-apk/app-release.apk`, 93,547,972 bytes. Independent archive verification passed; owner signing is unavailable. |
| Release AAB | Built at `dolabi_app/build/app/outputs/bundle/release/app-release.aab`, 87,503,070 bytes. ZIP integrity passes; no owner signing metadata was found. |
| Release owner signing | BLOCKED — all four `DOLABI_UPLOAD_*` values were absent; no keystore was read or modified. |
| Device install/runtime | NOT TESTED — no installation, device, or emulator run was performed. |
| Debug/Release installation | NOT DONE by design. |

Flutter also emitted unsigned split release APKs and separate
debug-signed split artifacts. Do not distribute either the unsigned artifacts
or debug-signed outputs. Only owner-signed artifacts should be used for
release verification.

Build warnings identify upcoming Flutter support drops for Gradle 8.14.0,
Android Gradle Plugin 8.11.1, and Kotlin 2.2.20. Builds succeeded, so no broad
upgrade was made. The debug APK is unusually large at about 550.7 MiB; its contents were not
profiled to attribute the size. The universal release artifact is about
89.1 MiB. ABI split outputs are smaller, but were not installed or
runtime-validated.

## Quality status

- Analyzer: `flutter analyze --no-pub lib test` — PASS, no issues.
- Flutter tests: **160 passed, 1 skipped**.
- Recommendation-focused Flutter tests: **70 passed**.
- Python evaluator: **10 passed**; worker pytest: **27 passed**; worker
  unittest: **22 passed**.
- Shipped classifier: **84.75% (289/341)** on the frozen local validation set;
  Dresses **56.25% (18/32)**. No Android inference, latency, or memory
  measurement was made.
- CatVTON: worker unit tests pass; no clean Docker build, remote service, GPU
  inference, or commercial-use rights verified. The documented CatVTON
  license is CC BY-NC-SA 4.0, with separate base-model/dependency terms.
- Supabase: migrations and ownership logic statically reviewed; no staging
  integration, live RLS, Storage, auth, sync, or deletion test.
- Offline mode: an account-scoped durable outbox is implemented and locally tested; live reconnect/conflict behavior is not staging-verified.
- Human recommendation review: 42 candidate rows, 11 scenarios, all labels
  blank. P@3/R@3/NDCG@3 remain null.

## Release prerequisites

1. Owner signs the APK/AAB with the controlled upload key and increments the
   version code; verify signatures locally without distributing the key.
2. Provision non-production Supabase staging and verify multi-account RLS,
   Storage, sync, recommendation history, and deletion.
3. Complete physical-device/emulator runtime checks, including permissions,
   notifications, camera/gallery image flow, classifier, laundry, planner,
   and account switching. Never overwrite the existing production install.
4. Resolve offline sync policy and demonstrate recoverable behavior.
5. Complete human relevance review before any production recommender change.
6. Confirm model, CatVTON/base-model/dependency license terms, image privacy,
   retention, account-deletion URL, and Play Data Safety declarations.
7. Review permissions and dependency vulnerabilities in the release build.

No deployment, store upload, public distribution, production database
operation, or APK installation was attempted.
