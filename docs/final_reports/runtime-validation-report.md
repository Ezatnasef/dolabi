# Runtime Validation Report

**Generated:** 2026-11-13  
**Target:** `F:\Projects\Dolabi\dolabi_app`  
**Test design artifact:** No approved implementation plan/testing strategy was available in the workspace; device test scope and staging acceptance credentials were therefore not invented.

## Summary

| Step | Status | Exit code | Details |
|---|---|---:|---|
| Startup (Android API 35) | FAIL / BLOCKED | 1 | Existing AVD start initially failed because Flutter selected the C-drive SDK, which does not contain API 35. With `F:\Android\Sdk`, a read-only emulator process starts, but `emulator-5554` remains ADB-offline and cannot install the app. |
| Startup (Chrome) | PARTIAL | Not recorded | First attempt failed from C: temp-space exhaustion. F:-temp retry reached the run prompt; the process was stopped after DTD failed to register the app. No connected UI was inspected. |
| Unit/widget tests | PASS | 0 | Serial canonical suite: 108 passed. |
| Android device journeys | UNVERIFIED | n/a | No connected device; no install, sign-in, account switch, image, outfit, planner, or notification flow was exercised. |
| Live backend integration | UNVERIFIED | n/a | No disposable Supabase staging environment or credentials provided; no backend request was made. |
| External Try-On inference | BLOCKED | n/a | Paid inference was not authorized; Release service defaults unavailable. |

**Overall:** NEEDS SIGN-OFF / NOT READY. The automated test suite and local Release builds pass, but runtime account isolation and critical device journeys remain unverified.

## Environment

- Flutter 3.47.9; Dart 3.13.7.
- Android SDK with API 35 system image on `F:\Android\Sdk`; C: SDK lacks that image.
- Node.js 20.20.0.
- Android ADB listed `emulator-5554` as `offline`; no physical device was connected.
- No authenticated staging database, no deployment, and no paid AI invocation.

## Evidence and gaps

- Automated suite: `14_REGRESSION_STABILITY/flutter_test_full_serial.txt`.
- Chrome startup failures/partial result: `14_REGRESSION_STABILITY/web_startup_first_attempt.txt` and `web_startup_retry.txt`.
- Hot-restart attempt: `14_REGRESSION_STABILITY/hot_restart_attempt.txt`.
- Android emulator: `14_REGRESSION_STABILITY/api35_emulator_status.txt` and emulator logs.
- Account isolation unit tests validate local SQLite database and recommendation-history key separation only. They do not prove device-level two-account behavior or live remote RLS.
