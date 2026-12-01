# Dolabi Security Audit

## Summary

**No substantiated exploitable vulnerability was found in the bounded static
review. This is not a production security sign-off.** No production service,
credential, user data, account, or device was accessed. The review did not
include a dependency vulnerability scan, runtime network interception,
fuzzing, Git-history scan, or live RLS/Storage verification.

| # | Severity | File | Lines | Vulnerability | Confidence |
|---|----------|------|-------|---------------|------------|
| — | — | — | — | No substantiated exploitable vulnerability found in the bounded static review. | — |

## Evidence and limits

| Area | Static evidence | Status |
|---|---|---|
| Credential-shaped values | Prior bounded scan of selected app/backend/config paths found no source credential matches. It does not cover all ignored files or history. | Partial pass |
| Supabase user ownership | Migrations bind rows to `auth.uid()`; Storage paths are user-scoped. Recommendation history has RLS. | Static only; live verification blocked |
| Account deletion | Edge Function validates caller token and performs user-scoped cleanup before Auth deletion; service-role key is read from server environment. | Static only; deployment/live test blocked |
| Legacy paid Try-On | Legacy `virtual-try-on` endpoint returns HTTP 410; no paid provider call was made. | Static pass |
| Local account separation | Temporary SQLite tests cover separate guest/account databases and cleanup boundaries. | Automated local pass |
| Android permissions | Manifest includes Internet, Camera, location, and notification permissions; merged manifest/product rationale still needs owner review. | Incomplete |
| Dependencies | No dedicated dependency vulnerability scan was executed. | Not tested |
| Runtime logs, TLS, image parsing | No complete runtime/log/fuzzing review was run. | Not tested |
| Source-control history | Workspace has no Git metadata, so tracked status/history cannot be independently established here. | Blocked |

### Data-hygiene observation

Supabase CLI `.temp` metadata was noted in the workspace review. No password,
token, or service-role key was reported in the reviewed values. Generated
metadata should remain ignored/untracked; this workspace cannot independently
confirm repository tracking or history. No cleanup or key rotation was
performed because no credential exposure was substantiated.

## Safety and required checks

- No production Supabase call or database mutation occurred.
- No APK was installed; no ADB/Appium/UIAutomator/Maestro workflow was used.
- No secrets are reproduced in this report.
- Before release, use an approved staging project and two disposable accounts
  to test RLS, Storage, Edge Function authorization, deletion, and history
  isolation. Review merged Android permissions, privacy declarations, and
  account-deletion URL with the owner. Run a dependency audit in the authorized
  project environment.

The severity table intentionally contains no issue rows because the bounded
review did not substantiate a vulnerability.
