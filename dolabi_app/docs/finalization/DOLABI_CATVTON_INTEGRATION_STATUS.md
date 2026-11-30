# Dolabi CatVTON Integration Status

**Goal:** A reproducible, zero-monthly-cost way to exercise the existing
CatVTON workflow from Dolabi, without representing Kaggle as an automatic
service.

## Baseline before this task

- Dolabi already had a manual Kaggle workflow: temporary person-photo
  selection, upper-body garment selection, consent, image preparation, Kaggle
  instructions, result import/preview, and local result storage.
- The temporary person-photo path is distinct from the profile-photo field.
- The selected garment was represented by wardrobe chips but did not have a
  full-size preview on the Try On screen.
- Image validation recognized PNG/JPEG/WebP and imposed 20 MiB / 40 million
  pixel limits, but the pixel check occurred after full image decoding.
- The web share path depended on filesystem-backed temporary files and had no
  download fallback for browsers without the Web Share API.
- The remote Supabase try-on feature flag defaulted to `false`.
- Historical Kaggle outputs exist, but no current inference or app-to-Kaggle
  round trip was established. The two VAE revisions were unresolved.

## Changes made

- Enforced the 40-million-pixel limit in the format-specific decoder before
  full pixel decoding; normalized malformed/oversized input to a safe
  `FormatException`.
- Updated English and Arabic validation text to include the pixel limit.
- Added localized person and selected-garment preview labels and display of
  the selected garment photo.
- Added an in-memory browser share-package path; Flutter Web can invoke
  `share_plus` with a download fallback when the browser share API is
  unavailable. Native platforms continue using temporary files.
- A dismissed share sheet leaves the job waiting and reports cancellation;
  native temporary share files are removed when the share operation ends.
- Added synthetic image tests for PNG/JPEG/WebP, oversized pixel dimensions,
  web share data without local filesystem access, and phone-sized person /
  garment preview UI.

No Kaggle notebook, CatVTON model revision, weights, VAE, preprocessing,
inference setting, Python worker, Supabase function/migration, or production
feature flag was changed. No real personal image or credential was used.

## Verification status

| Area | Status | Evidence |
|---|---|---|
| PNG/JPEG/WebP validation | PASS | Focused Flutter tests use encoded synthetic samples for all three formats. |
| 20 MiB / 40 million pixel input bounds | PASS | Unit tests reject oversized bytes and an over-limit PNG header before pixel allocation. |
| Selected person and garment previews | PASS | Widget test uses synthetic PNGs at 360×800 and checks both labels and the selected garment image path. The profile path remains unchanged in provider state. |
| Browser share-package preparation | PASS | Unit test creates the in-memory file list and verifies bytes without a temporary directory. |
| Browser download fallback at runtime | NOT TESTED | Source and package integration are present; no browser share/download action was run. |
| Local result storage | PASS (existing unit coverage) | Existing tests verify confirmed import, local persistence, account isolation, and web image storage. |
| Fresh T4 preflight / inference | BLOCKED | No live Kaggle kernel was verified or run. |
| Controlled VAE comparison | BLOCKED | Not run with matched inputs/settings. |
| Supported external Kaggle job API | NOT VERIFIED | No authenticated, stable Kaggle job-submit/poll/result endpoint was established; see the linked bridge report. |
| Full app → CatVTON on T4 → app round trip | BLOCKED | No result was submitted from Dolabi, returned, displayed, and saved after a current inference. |
| Production Supabase remote path | PASS (unchanged) | Feature flag still defaults to false; no Supabase code/configuration was changed. |
| Quadro M1200 inference | NOT TESTED | No compatibility/VRAM test; it was not used for inference. |
| Localization generation and ARB parity | PASS | `flutter gen-l10n` succeeded; English/Arabic ARB files have 345 matching message keys and matching placeholder metadata. |
| Flutter analyzer | PASS | `flutter analyze --no-pub lib test` completed with no issues. |
| Flutter test suite | PASS | `flutter test --no-pub --concurrency=1`: 132 passed, 1 skipped; exit code 0. |
| Debug APK | PASS | `flutter build apk --debug --no-pub` completed successfully. |
| Flutter Web build | PASS | `flutter build web --no-pub` completed successfully. |
| Local Web server startup | PASS | `flutter run -d web-server --web-hostname 127.0.0.1 --web-port 7358` served the app; HTTP probe returned 200. |
| Browser rendering / share-download interaction | NOT TESTED | Playwright browser launch was blocked because its Chromium executable is not installed; no browser or download behavior is claimed as verified. |
| Python worker pytest/unittest | PASS | Both suites report 22 passed; this verifies worker tests, not CatVTON GPU inference. |

### Final validation notes

- Flutter Web compiled and its local development server returned HTTP 200. A
  browser-level check was attempted but could not start because the configured
  Playwright Chromium executable was missing; no browser download/share action
  was tested.
- APK build output included future-compatibility warnings for the current
  Gradle / Android Gradle Plugin / Kotlin versions. They did not fail the
  build and were not changed as part of this task.
- A WebAssembly dry-run reported `dart:ffi` incompatibilities from
  `tflite_flutter`; the standard Flutter Web build succeeded, and no
  WebAssembly build is claimed.

## Kaggle networking decision

**NOT VERIFIED / NOT FEASIBLE for an app-job API on the evidence available.**
The official [Kaggle API documentation](https://www.kaggle.com/docs/api) and
previously reviewed notebook/Jupyter Server documentation do not establish a
least-privilege authenticated endpoint for Flutter to submit images, poll
bounded job states, cancel, and retrieve results from an active notebook
kernel. Editor/kernel connectivity and a temporary free accelerator are not
a persistent service. No tunnel or undocumented protocol was used.

The current zero-cost path is therefore manual: Dolabi prepares the inputs and
notebook, the user runs CatVTON in Kaggle, then imports the generated PNG.

## Security and privacy

- Consent is required before preparing the person/garment share package.
- The browser path keeps share bytes in memory and downloads only after the
  user invokes sharing; there is no automatic upload.
- Native temporary share files are removed after the share operation, with
  stale-package cleanup retained for interrupted app sessions.
- Validation caps compressed bytes and checks image pixels before full decode.
- Temporary job images remain separate from profile-photo state.
- The existing local result store and its account isolation are preserved.
- No service-role key, Kaggle token, tunnel token, or API credential was read,
  added, logged, or committed in this work.
- The existing security audit's unrelated remote-path findings F-01 and F-02
  remain documented in
  [`CATVTON_INTEGRATION_SECURITY_AUDIT.md`](CATVTON_INTEGRATION_SECURITY_AUDIT.md);
  they were not modified because this task does not change remote storage,
  account deletion, or worker upload grants.

## Exact files changed

Application, tests, localization, and reports:

- `lib/core/services/manual_try_on_workflow.dart`
- `lib/features/try_on/presentation/try_on_screen.dart`
- `lib/l10n/app_en.arb`
- `lib/l10n/app_ar.arb`
- `lib/core/l10n/generated/app_localizations.dart`
- `lib/core/l10n/generated/app_localizations_en.dart`
- `lib/core/l10n/generated/app_localizations_ar.dart`
- `test/unit/manual_try_on_workflow_test.dart`
- `test/widget/try_on_screen_test.dart`
- `docs/finalization/CATVTON_REPRODUCIBILITY_REPORT.md`
- `docs/finalization/DOLABI_CATVTON_MANUAL_TESTING_GUIDE.md`
- `docs/finalization/DOLABI_CATVTON_INTEGRATION_STATUS.md`

The prior
[`KAGGLE_IN_APP_TEST_BRIDGE_REPORT.md`](KAGGLE_IN_APP_TEST_BRIDGE_REPORT.md)
remains the source for the earlier Kaggle/Jupyter feasibility investigation.

## Zero-cost limits and future requirements

This is ready for **manual workflow testing with synthetic or approved
images**, subject to Kaggle availability. It is not ready for automated
in-app Kaggle inference or a full end-to-end CatVTON acceptance claim.

A future independent backend requires a verifiable authenticated inference
service, bounded job and storage isolation, secure result return, operational
cleanup, and reliable GPU availability. An always-available GPU service cannot
be promised under a strict $0/month budget. Do not enable the production
feature flag or provision paid resources as part of this status.

