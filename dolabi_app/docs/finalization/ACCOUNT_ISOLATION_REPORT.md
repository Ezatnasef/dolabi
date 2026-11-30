# Local Account Isolation Report

Generated: 2026-11-14  
Overall local-isolation status: **PASS**.  
Live account/session behavior: **BLOCKED** pending staging and device testing.

## Implementation inspected

- `SqliteWardrobeRepository.openForAccount(null)` selects the existing guest
  database name `dolabi_wardrobe.db`.
- Authenticated UUIDs are validated and mapped to
  `dolabi_wardrobe_<uuid>.db`.
- `AccountScopedApp` selects the local repository by the active Supabase user
  ID and rebuilds the repository on auth-state changes.
- Account-specific preferences are used for sync mappings, recommendation
  history, reminders, and manual Try-On result ownership.
- Guest data is not automatically copied into authenticated scopes.

## Test evidence

| Scenario | Status | Evidence |
|---|---|---|
| Create separate guest, A, and B temporary SQLite databases | PASS | `sqlite_repository_test.dart`, `guest and authenticated account databases stay isolated on disk`. |
| Insert identifiable clothing, profiles, and outfits | PASS | Same test writes distinct records to all three scopes. |
| Close and reopen all scopes | PASS | Same test reopens them from an isolated temporary directory. |
| Confirm each scope reads only its own records | PASS | Assertions verify separate clothing, profile, and outfit values after reopen. |
| Delete an account database without deleting guest data | PASS | `deleting an account database preserves guest data`. |
| Reject deleting the guest database through account cleanup API | PASS | `guest database cannot be deleted with account cleanup API`. |
| Run account isolation tests in this task | PASS | Included in `flutter test --no-pub --concurrency=1`; all 124 tests passed. |
| Real sign-out/account switch on Android with A and B | BLOCKED | No emulator/device and no staging test accounts. |
| Supabase RLS isolation between A and B | BLOCKED | Requires deployed policies and two authorized staging accounts. |

These are temporary test databases and do not touch production data. They prove
the local repository scopes, not the complete auth event lifecycle, remote
mapping, Storage ownership, or live multi-account behavior.

## Remaining risks and actions

- Test the real sign-out/sign-in lifecycle on a disposable Android installation
  using two staging accounts, pending local writes, and account-scoped
  recommendation history.
- Validate deployed RLS with cross-account read/write attempts against staging.
- Do not assign guest records to a newly authenticated account without an
  explicit user-directed migration.

No account data or database was changed by this audit.
