# Security Audit

## Findings

| Severity | Area | Status | Evidence/remediation |
|---|---|---|---|
| HIGH | Supabase live RLS | BLOCKED | SQL policies exist; staging deployment and runtime verification unavailable |
| HIGH | Production signing | BLOCKED | Debug APK only; no owner-controlled release key |
| MEDIUM | CatVTON external upload | IMPLEMENTED_WITH_BOUNDARY | Manual Kaggle flow requires explicit user upload; no automatic public upload |
| MEDIUM | Worker secret handling | SOURCE IMPLEMENTED | Secret is read from environment and not printed |
| MEDIUM | Notification permissions | SOURCE IMPLEMENTED | Permission and scheduling failure handling exist; device delivery not verified |
| LOW | Debug artifact | KNOWN | APK is debug-signed and must not be distributed as production |

## Secret handling

No secrets were added or printed by this audit. Supabase environment values are
compile-time variables for the Flutter app and environment variables for the
worker.
