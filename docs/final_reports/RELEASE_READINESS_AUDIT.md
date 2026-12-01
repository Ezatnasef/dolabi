# Release Readiness Audit (Historical Snapshot)

Generated: 2026-11-13  
Scope: read-only audit of current Android, Supabase, persistence, security, user journeys, and model packaging. No production service was contacted.

> **Superseded for account deletion, local isolation, tests, and rebuilt artifacts**
> by [ACCOUNT_DELETION_AND_FINAL_VALIDATION_20261113.md](./ACCOUNT_DELETION_AND_FINAL_VALIDATION_20261113.md).
> External-service and owner-controlled release blockers remain.

## Android Release Configuration

| Item | Finding |
|---|---|
| Application ID / version | `com.dolabi.app`, version `1.0.0` / code `1` |
| SDK | min 24, compile 37, target 36 |
| Release build type | APK and AAB build successfully |
| Signing | Both candidate artifacts are signed with `C=US, O=Android, CN=Android Debug`; this is not a production/upload signing setup |
| Manifest | Launcher activity is exported as required; plugin-merged components include exported and non-exported entries. The merged manifest was inspected. |
| Permissions | INTERNET, CAMERA, coarse/fine location, POST_NOTIFICATIONS, VIBRATE, WRITE/READ_EXTERNAL_STORAGE, READ_PHONE_STATE, and a dynamic receiver permission are present |
| Cleartext/network config | No explicit network security config was found in the inspected app configuration. No runtime network-policy test was made. |
| R8/minification | Release build completed; this is build evidence, not proof of security or Play readiness |

Evidence: [packaged manifest](../02_RELEASE_READINESS_AUDIT/packaged_manifest_permissions_20261113.txt), [artifact signatures and hashes](../06_RELEASE_CANDIDATE/release_artifacts_metadata_20261113.txt).

## Security and Supabase

- Supabase auth code supports registration, password sign-in, password reset email, current-session access, and sign-out in [auth_service.dart](../../dolabi_app/lib/core/services/auth_service.dart). Session behavior was not verified against a disposable project.
- Migrations enable RLS for profiles, clothing, outfits, outfit items, planned outfits, recommendation history, and storage. Policies bind rows to `auth.uid()`; the `wardrobe-media` bucket is declared private and its storage policy scopes paths to the authenticated user's ID.
- This is migration-code evidence only. No live RLS, storage policy, Edge Function authorization, or two-user isolation test ran.
- [virtual-try-on/index.ts](../../dolabi_app/supabase/functions/virtual-try-on/index.ts) does not explicitly validate the caller's user identity. Protection depends on the deployed Supabase Edge gateway JWT configuration, which was unavailable to verify. This is an unverified security boundary, not a confirmed exploitable vulnerability.
- A redacted scan found no matches for the selected high-risk credential patterns across 159 source/config text files. Local `supabase.env.json` contains configured URL/publishable-key fields, and a local ML experiment `.env` contains populated key-named variables. Values were not printed or copied here; the experiment `.env` is listed in its `.gitignore`. Since the workspace has no root Git repository, committed-history exposure cannot be checked. Treat the experiment values as sensitive and rotate them if they are real.
- A Supabase publishable/anon key is intended for client use and is not equivalent to a service-role secret; authorization must come from correctly enforced RLS and server-side secret handling.
- No in-app `deleteAccount` implementation was found in the inspected app source, and no public deletion-request resource was supplied or confirmed. Account creation is available, so this is a Play policy readiness issue; see [Google Play account deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en).

Evidence: [redacted credential inventory](../02_RELEASE_READINESS_AUDIT/secret_inventory_redacted_final_20261113.txt), [pattern scan summary](../02_RELEASE_READINESS_AUDIT/source_secret_pattern_scan_redacted_final_20261113.txt), and [disposable environment preflight](../03_SUPABASE_AUTH_SYNC_QA/safe_test_environment_preflight_20261113.txt).

## Persistence, Sync, and Data Safety

- SQLite schema version is 1. Tables include `clothing_items`, `outfits`, `outfit_items`, `planned_outfits`, `user_profile`, and `app_settings`; foreign keys are enabled. The inspected open path has `onCreate` but no `onUpgrade`.
- SQLite tables and the single local profile are not account-scoped. The local profile uses fixed ID 1. SharedPreferences sync mappings are keyed by entity/local or remote ID, not by user ID. In `SupabaseWardrobeRepository.getItems`, remote rows are merged with all local items and unmapped local rows are uploaded for the active account. Therefore switching accounts on one installation can expose or associate local data across accounts. Two-account runtime confirmation was blocked; treat multi-account isolation as a release blocker until fixed or disproven with a safe test.
- Local-first writes occur before remote operations, but the inspected repository has no durable retry/outbox. Authenticated reads call Supabase and can fail before returning local data; failures and conflict/retry behavior were not runtime-tested. Do not claim durable offline sync.
- Local and remote item deletes remove database rows, but the repository code does not establish a complete image-object deletion lifecycle. A removed row can leave local or remote image files orphaned. The QA fixture files were explicitly removed during test cleanup; that is not proof of normal user-flow cleanup.
- Image replacement persistence was runtime-tested on the Release candidate; see [Android runtime QA](./ANDROID_RUNTIME_REGRESSION_QA.md).
- Account deletion/data clearing and multi-account cleanup were not verified.

## Core User Journey Coverage

Automated coverage below refers to Flutter unit/widget tests, not runtime proof. The full suite passed, but only the journeys named in runtime evidence are marked runtime-tested.

| Journey | Implementation / automated coverage | Runtime evidence and status |
|---|---|---|
| Register | Auth service; `auth_screen_test.dart` | NOT VERIFIED against Supabase |
| Sign in | Auth service; auth widget test | NOT VERIFIED against Supabase |
| Password reset | Auth service | NOT VERIFIED; no safe test mailbox/project |
| Logout | Auth service | NOT VERIFIED against Supabase |
| Add wardrobe item | Closet UI/repository; closet and repository tests | PASS on API 35 Release QA |
| Edit wardrobe item | Closet UI/repository tests | PASS for image replacement; broad edit fields not exhaustively tested |
| Delete wardrobe item | Repository/widget tests | PASS for QA item; normal image object lifecycle remains a risk |
| PNG selection/crop/save | Local image/repository tests | PASS in preserved baseline QA |
| JPEG selection/crop/save | Local image/repository tests | PASS during current API 35 QA |
| Image replacement | Photo preview and repository tests | PASS after force-stop/relaunch; new JPEG displayed, old PNG not displayed |
| Outfit creation | Outfit builder/saved outfit tests | PASS for QA outfit on API 35 |
| Saved outfits | Saved outfit CRUD test | PASS for QA outfit and cleanup |
| Recommendation history | Recommendation history and recommender tests | NOT VERIFIED at runtime |
| Like/dislike and rating | Impression/recommendation widget/unit coverage | NOT VERIFIED at runtime |
| Planned outfits | Repository coverage | NOT VERIFIED at runtime |
| Reminders | No end-to-end reminder evidence | NOT VERIFIED |
| Profile | Profile widget test | NOT VERIFIED at runtime |
| Settings | Repository/localization coverage only | NOT VERIFIED at runtime |
| Arabic/English localization | ARB/generated localization and widget coverage | NOT VERIFIED on device |
| RTL behavior | Localization implementation inspected | NOT VERIFIED on device |

## AI and Model Packaging

- The Release APK contains `assets/models/dolabi_clothing_classifier.tflite` (1,112,936 bytes).
- Previous baseline evidence confirmed the model output tensor shape `[1, 6]` and the classifier fix preserves dimensions before flattening.
- Candidate packaging is PASS; candidate runtime inference is NOT VERIFIED. Release diagnostics emitted no classifier message, and the QA did not capture a real classifier result. Do not treat packaging as proof of successful inference.
- Try-On integration boundaries and its separate status are documented in [SEE_IT_ON_YOU_RUNTIME_QA.md](./SEE_IT_ON_YOU_RUNTIME_QA.md).
