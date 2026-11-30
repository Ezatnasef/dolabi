# Security Audit

Generated: 2026-11-14  
Static source review: **BLOCKED** for a complete production security sign-off.  
Production security readiness: **BLOCKED** by unverified live controls.

## Evidence and findings

| Area | Status | Evidence / severity |
|---|---|---|
| Inline credential patterns in app/backend source | PASS | Scanned 74 files under `lib`, `supabase`, `android`, and `web`; zero candidate matches. This does not inspect Git history or ignored local configuration. |
| Secret handling in deletion function | PASS | Service-role key is read from Edge Function environment; no key value printed or copied. |
| Supabase row authorization | PASS | Policies bind owned rows to `auth.uid()` and storage paths to that user. Live enforcement is BLOCKED. |
| Delete-account authorization | PASS | Function validates bearer token with Supabase Auth and checks recent `iat` before user-scoped Storage cleanup and Auth deletion. Deployment and live tests are BLOCKED. |
| Legacy Try-On paid boundary | PASS | Function returns HTTP 410; no external inference request was made. |
| Local account separation | PASS | Temporary SQLite tests separate guest, account A, and account B. Runtime account switching remains BLOCKED. |
| Logging/privacy | NOT TESTED | No credential values were emitted by this audit; broad runtime log review was not performed. |
| Network security and TLS policy | NOT TESTED | No runtime interception/network policy test. |
| Image parsing/path handling | NOT TESTED | No dedicated fuzzing/security test was run. |
| Dependency vulnerability scan | NOT TESTED | No dependency audit tool was run; no packages were changed. |
| Android permission minimization | BLOCKED | Main manifest removes legacy storage/phone-state permissions; CAMERA/location/notifications still need product justification and merged-manifest review. |
| Git secret/history scan | BLOCKED | Workspace root has no Git repository metadata. |
| Live RLS/storage authorization | BLOCKED | No authorized staging instance. |

## Important limitations

- The zero-match scan covers a selected set of source/config directories and
  common credential-shaped patterns only. It is not proof that no secret
  exists elsewhere.
- Previous redacted project evidence noted local Supabase configuration and an
  ML experiment `.env`; their values are intentionally not reproduced here.
  Local configuration must remain untracked and any real secret must be
  rotated if it was exposed.
- No production endpoint, data, user account, or credential was accessed.
- No confirmed exploitable vulnerability was established in this review.

## Required actions

Provision authorized staging to verify actual RLS, Storage, Edge Function JWT
configuration, and deletion. The owner should review the merged Android
permissions, privacy policy, and Google Play Data Safety declarations. Run a
free dependency vulnerability scan in the authorized project environment
before release.
