# Account Deletion and Final Validation Update

Generated: 2026-11-13  
Decision: **NO-GO for public release or distribution**

This update supersedes earlier release-readiness statements where the code or
validation status has changed. Local implementation and automated verification
are complete for the changes listed below. External-service and owner-controlled
release gates remain blocked.

## Completed Locally

- Added in-app account deletion with password reauthentication, remote deletion
  request, local cleanup, logout, and retryable reporting when local cleanup is
  incomplete.
- Added a Supabase `delete-account` Edge Function that validates a recent
  authenticated session, deletes the user's `wardrobe-media` objects, and only
  then deletes the Auth user.
- Hardened Try-On authorization and image ownership checks; temporary request
  images are cleaned up. The feature remains disabled by default.
- Account-scoped SQLite, preferences, recommendations, and reminder identifiers
  have local isolation coverage. These changes do not replace a real two-user
  device test.

## Verification Evidence

| Check | Result | Evidence |
|---|---|---|
| Focused account deletion / cleanup / isolation tests | PASS, 18 tests, exit 0 | [account_deletion_focused_tests.txt](../20261113_152031_APPLICATION_COMPLETION/14_REGRESSION_STABILITY/account_deletion_focused_tests.txt) |
| Full Flutter test suite | PASS, 116 tests, exit 0 | [full_flutter_tests.txt](../20261113_152031_APPLICATION_COMPLETION/14_REGRESSION_STABILITY/full_flutter_tests.txt) |
| `flutter analyze` | PASS, no issues, exit 0 | [account_deletion_analyze.txt](../20261113_152031_APPLICATION_COMPLETION/14_REGRESSION_STABILITY/account_deletion_analyze.txt) |
| API 35 updated-build installation | PARTIAL | A side-by-side QA package was installed because the existing app's debug certificate differs. Existing `com.dolabi.app` and its data were not uninstalled or overwritten. |
| API 35 clean launch | PARTIAL PASS | Direct Activity Manager launch displayed the full sign-in screen in [api35_qa_clean_start.png](../20261113_152031_APPLICATION_COMPLETION/14_REGRESSION_STABILITY/api35_qa_clean_start.png). One ANR occurred during an earlier Monkey-driven launch; [its trace summary](../20261113_152031_APPLICATION_COMPLETION/14_REGRESSION_STABILITY/api35_qa_lastanr.txt) showed the Flutter platform plugin waiting on Android's Clipboard service. The clean direct launch had no newer ANR at capture time. Broader interaction journeys were not repeated. |
| Release APK build | PASS as an unsigned build | [final_release_apk_build.txt](../20261113_152031_APPLICATION_COMPLETION/14_REGRESSION_STABILITY/final_release_apk_build.txt); package `com.dolabi.app`, version `1.0.0` / code `1` |
| Release AAB build | PASS as an unsigned build | [final_release_aab_build.txt](../20261113_152031_APPLICATION_COMPLETION/14_REGRESSION_STABILITY/final_release_aab_build.txt) |

The user previously reported successful API 35 checks for PNG/JPEG selection and
crop, force-stop/relaunch persistence, image replacement, and SQLite garment
and outfit CRUD. Those are retained as user-reported earlier QA; they were not
re-run against this updated build.

## Release Artifacts

The archived artifacts are structurally valid but **unsigned**. No
`DOLABI_UPLOAD_*` signing variables were configured, and no owner key was
available. They must not be distributed or uploaded to Google Play.
The APK signature check reports a missing JAR manifest; neither archive
contains a release-signature entry.

| Artifact | Size | SHA-256 |
|---|---:|---|
| [APK](../06_RELEASE_CANDIDATE/dolabi_release_unsigned_post_deletion_20261113.apk) | 93,121,383 bytes | `B3CC353482863B49358BF5327E0147DB8C556B33EA627F72341722488E62C421` |
| [AAB](../06_RELEASE_CANDIDATE/dolabi_release_unsigned_post_deletion_20261113.aab) | 86,970,267 bytes | `8A0B73524B95093ACA8E2D483481E9902D7EFBB6CC7E48EED9CD07072C2F4AA0` |

## Remaining Release Blockers

1. **Owner signing:** provide the owner-controlled upload/release key through the
   documented secure build environment, increment the version code, rebuild,
   and verify the resulting signatures. Do not use the Android Debug key.
2. **Supabase staging:** provision or identify a confirmed non-production
   project and test accounts. The Edge Functions were not deployed; auth,
   account deletion, RLS, storage cleanup, and sync remain unverified against a
   live service. No production service was contacted.
3. **Account deletion policy:** provide and test the public web deletion-request
   resource required alongside the in-app path.
4. **Two-account runtime:** test account A and account B on the same Android
   installation against staging and verify local and remote data isolation.
5. **See It On You:** keep disabled until a safe staging endpoint and
   explicitly cost-safe inference test are available. No inference request was
   sent and no paid request was made.
6. **Classifier:** confirm actual classifier inference in a Release Android
   build; asset packaging alone is not runtime proof.
7. **Play readiness:** complete owner/legal review for privacy policy, Data
   Safety, permissions, app access, store listing, and other Play Console
   requirements.

**Final verdict:** the code changes and automated checks pass, and the updated
app reaches its sign-in screen on API 35. Distribution remains **NO-GO** until
the external, signing, policy, and remaining runtime gates above are cleared.
