# Account Deletion and Privacy Report

Generated: 2026-11-14  
Local deletion implementation: **PASS**.  
End-to-end deletion and public web request resource: **BLOCKED**.

## Implementation reviewed

- The Flutter service reauthenticates with the current account password.
- It requires the remote `delete-account` function to explicitly confirm
  deletion before local cleanup starts.
- Local cleanup records pending work, removes account-scoped images,
  recommendation/Try-On/sync preferences, reminders, and the account SQLite
  database; incomplete cleanup is surfaced and retried at startup.
- The server-side function validates the bearer token and recent
  authentication, removes files under the user's private Storage prefix, and
  only then deletes the Auth user.
- Service-role credentials are read from server environment variables, not
  Flutter source.
- Unit tests cover remote failure preserving local data and cleanup/retry
  behavior; the full Flutter suite passed 124 tests.

## Status matrix

| Requirement | Status | Evidence / remaining limitation |
|---|---|---|
| In-app deletion request and confirmation UI | PASS | Existing profile/deletion UI and widget/service coverage; no device journey in this run. |
| Password reauthentication | PASS | Gateway checks reauthenticated user ID; no live auth session test. |
| Do not clear local account before remote confirmation | PASS | Deletion service awaits the remote `deleted: true` response before cleanup. |
| Server-side Auth deletion and Storage cleanup | BLOCKED | Function source exists but has not been deployed or run in staging. |
| Local account data cleanup and retry | PASS | Cleaner tests cover cleanup; device filesystem/notification behavior not runtime-verified. |
| Idempotent end-to-end deletion | NOT TESTED | No deployed service call or retry against a staging account. |
| Protection against deleting another user's data | PASS | Function resolves the user from a validated token; live cross-user test blocked. |
| Public web deletion-request resource | BLOCKED | No public URL was supplied or verified. Do not invent one. |
| Privacy policy and Data Safety disclosures | BLOCKED | No owner-approved public policy/Play declarations verified. |
| Image retention and Kaggle transfer disclosures | BLOCKED | Requires owner/legal review and real provider retention terms. |

## Privacy and platform notes

- Dolabi does not automatically upload wardrobe photos to Kaggle.
- Manual Kaggle transfer is an explicit user action; the user must delete
  Kaggle inputs and outputs themselves.
- The Android manifest requests INTERNET, CAMERA, coarse/fine location, and
  notifications. The app removes legacy storage and phone-state permissions
  from its main manifest, but the merged release manifest and Play declarations
  still need a device/build-specific permission review.
- No personal images, external inference service, production account, or live
  deletion operation was used in this audit.

## Required owner actions

Provide an authorized disposable Supabase staging project and test user, deploy
the function only to staging, complete the deletion/retry/Storage tests, and
publish an owner-approved public deletion-request page and privacy policy.
