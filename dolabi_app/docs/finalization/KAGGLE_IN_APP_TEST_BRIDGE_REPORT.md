# Dolabi — Temporary Kaggle CatVTON In-App Test Bridge Report

**Decision:** **BLOCKED — no reliable, supported Kaggle ingress was verified.**
No bridge code was added. The production Supabase try-on flag remains disabled.
No personal images were uploaded; no credentials were read, copied, or logged;
no tunnel, paid infrastructure, or deployment was used.

## Status summary

| Verification | Status | Evidence |
|---|---|---|
| Existing app and manual workflow inspected | PASS | The app has separate temporary try-on selection, consent, manual result import, and local result storage. |
| Kaggle notebook uses the documented CatVTON source and weights | PASS | Pinned Space, CatVTON, and inpainting-base revisions are present in the notebook. |
| T4 and inference baseline in notebook source | PASS | Source asserts GPU capability `(7, 5)` and uses FP16, 768×1024, 50 steps, guidance 2.5, and seed 2026 for its primary demo. This is source inspection, not a live Kaggle run. |
| VAE matches the historical successful T4 run | FAIL | Notebook pins VAE `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44`; the recorded successful worker baseline uses `c01e0282cf0708e7fdecf07fb5f9089f5bc61c79`. Neither was changed. |
| Prior Kaggle T4 model inference | PASS (saved output) | The opened notebook shows a T4 preflight and environment/checkpoint verification, followed by `REAL INFERENCE PASS` for the public demo PNG (122.38 seconds). This is existing notebook output, not a run performed during this task. |
| Current Kaggle runtime/session verified | NOT TESTED | The authenticated notebook is open and GPU T4 x2 is selected, but the editor showed WebSocket 404/resource errors. Saved outputs also include a separate `CUDA is unavailable` failure, so they do not prove a live runtime is currently ready. |
| Supported authenticated app-job route verified | BLOCKED | Kaggle documents an experimental Jupyter Server for Colab/VS Code notebook-editor connections, not a constrained app job API. It may disconnect on inactivity. No active session was available to test. |
| Complete Dolabi → T4 CatVTON → Dolabi round trip | NOT TESTED | No job was submitted or processed. |
| Flutter tests | PASS | `flutter test --no-pub --concurrency=1`: 129 passed, 1 skipped. |
| Python worker tests | PASS | `python -m pytest -q`: 22 passed. |
| Ready for in-app bridge testing | BLOCKED | A reliable authenticated route to a live Kaggle T4 session has not been established. |

## 1. Existing architecture inspected

- [`try_on_screen.dart`](../../lib/features/try_on/presentation/try_on_screen.dart)
  keeps the selected temporary person image separate from profile-photo state,
  includes the existing consent/manual workflow, and displays/imports results.
- [`manual_try_on_workflow.dart`](../../lib/core/services/manual_try_on_workflow.dart)
  validates imported result bytes and saves them through
  `LocalTryOnResultStore`; saved results are scoped to the current account.
- [`remote_try_on_repository.dart`](../../lib/features/try_on/data/remote_try_on_repository.dart)
  is the separate Supabase-backed path. It was not changed; the production
  remote feature flag remains off.
- [`catvton_kaggle.ipynb`](../../ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb)
  currently reads either its public demo inputs or person/garment files from a
  Kaggle dataset. Its own instructions say Dolabi does not upload those files.
  It has no authenticated job endpoint, queue, polling API, or result-download
  API.
- The Python worker is a separate Supabase-oriented component, not a Kaggle
  session bridge.

## 2. Proposed architecture (not implemented)

If Kaggle provides a verifiable, supported ingress mechanism, the smallest
change would be a separate development-only Flutter provider/repository selected
by an explicit development configuration. It would:

1. Reuse existing image selection, consent, validation, progress display, and
   `LocalTryOnResultStore`; it would not route through production Supabase.
2. Talk only to an authenticated, session-scoped API with bounded job submission,
   polling, cancellation, and result retrieval.
3. Keep each job's files isolated and bounded, avoid logging image data or
   credentials, and retain the current manual Kaggle fallback.
4. Leave CatVTON revisions, weights, VAE, preprocessing, inference settings,
   profile-photo state, and the production feature flag unchanged.

This design depends on a working and supportable path from the laptop to the
active Kaggle runtime. That prerequisite was not established, so implementation
would require an unverified endpoint or tunnel and was intentionally stopped.

## 3. Kaggle feasibility and model configuration

The notebook source pins:

- CatVTON Space `24a6952918a8c6168b89ae32ad61e7e447e3987b`
- CatVTON weights `2969fcf85fe62f2036605716f0b56f0b81d01d79`
- Inpainting base `8a4288a76071f7280aedbdb3253bdb9e9d5d84bb`
- VAE `31f26fdeeb39a3216eae9bb1068c9b0a7f33d44`

Its primary demo source uses the requested 768×1024, FP16, 50-step,
guidance-2.5, seed-2026 settings and asserts the T4 GPU capability. Those
settings are not evidence that a current session can accept app jobs. The VAE
revision differs from the previously recorded successful T4 worker baseline;
this report does not select or silently substitute a revision.

Kaggle's [notebook documentation](https://www.kaggle.com/docs/notebooks#kaggle-jupyter-server)
describes an **experimental Kaggle Jupyter Server** that can connect to Colab or
VS Code using a compatible URL. The same documentation says a session can shut
down due to inactivity and the connected editor can silently disconnect. This
is a notebook-editor connection, not a documented bounded job API for a Flutter
app. Using it as an app endpoint would provide a broader notebook/kernel
connection than the requested least-privilege job interface, and its session
lifecycle is not reliable enough for the required bridge.

The user opened the private notebook in an authenticated Kaggle browser. Its
saved outputs include a T4 preflight, environment/checkpoint verification, and
a CatVTON public-demo `REAL INFERENCE PASS` that validated
`/kaggle/working/catvton_outputs/catvton_male_upper_demo.png` in 122.38 seconds.
The same saved notebook also contains a separate `CUDA is unavailable` failure.
These are historical notebook outputs and are not evidence of a current live
runtime. When inspected, the editor reported WebSocket 404/resource errors.

This is **not** a claim that every possible networking technique is prohibited;
it means no supported, reliable app-job route was established here. The browser
was authenticated, but no live running kernel was verified. No Kaggle CLI/API
credentials were used and no tunnel was configured. Runtime networking and
session expiry behavior therefore remain unverified.

## 4–5. Changes and exact files changed

Only this report was added:

- `docs/finalization/KAGGLE_IN_APP_TEST_BRIDGE_REPORT.md`

No application, worker, notebook, configuration, or feature-flag source was
changed. No bridge-specific tests were added because there is no bridge
implementation to test.

## 6. Test commands and results

- `flutter test --no-pub --concurrency=1` — **PASS**, 129 passed, 1 skipped.
- `python -m pytest -q` from `backend/catvton_worker` — **PASS**, 22 passed.
  Pytest emitted an existing `pytest-asyncio` fixture-loop-scope deprecation
  warning.
- App-to-Kaggle networking, bridge authentication, synthetic image submission,
  cancellation, timeout, inference failure, and download failure — **NOT
  TESTED**, because no bridge/session endpoint was available.
- Kaggle T4 model-only inference — **PASS in previously saved notebook output**;
  not rerun in this task and not an app-to-Kaggle round trip.
- No personal or approved test images were uploaded.

## 7. Complete round trip

**NOT TESTED.** No image was submitted from Dolabi, processed by CatVTON on a
Kaggle T4, returned to the app, displayed, or saved locally. No success claim is
made.

## 8. Limitations and requirements to resume

- A live Kaggle session must be available, with a verifiable T4 runtime.
- A documented/supported authenticated ingress path must be established without
  relying on a permanent public endpoint or an unapproved tunnel.
- The VAE revision difference must be resolved against the authoritative
  successful experiment before using the notebook for a supposedly identical
  baseline.
- Initial round-trip tests must use synthetic or explicitly approved images.
- The notebook currently requires dataset-based input selection; it is not
  configured to accept jobs from the app.

## 9. Start instructions for the existing manual path

These steps start the existing workflows; they do **not** enable an in-app
bridge:

1. Open the notebook in Kaggle, select a Tesla T4 accelerator, and run its cells
   in order. The checked-in default is `INPUT_MODE = "public_demo"`. To use
   synthetic inputs manually, place `person.png` and `garment.png` in a private
   Kaggle dataset and follow the notebook's `kaggle_dataset` input instructions.
2. In `dolabi_app`, configure the local Supabase settings as described in the
   root README, then start the Windows browser preview with:

   ```powershell
   flutter run -d chrome --dart-define-from-file=supabase.env.json
   ```

3. Use the existing manual notebook-result import flow in Dolabi. Automatic
   transfer from the app to Kaggle is unavailable.

## 10. Manual-testing readiness

- Existing manual result import and local save path: **PASS** at source/test
  level; the Flutter suite passed.
- Live manual Kaggle inference on T4: **NOT TESTED** in this environment.
- Temporary in-app Kaggle bridge: **BLOCKED / NOT READY FOR MANUAL TESTING**.

No follow-up deployment or production remote try-on changes were made.
