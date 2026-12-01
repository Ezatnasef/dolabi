# Source Changelog

The workspace has no root Git repository, so this is a file-based change inventory, not a Git diff. The complete pre-change snapshot was retained and verified before edits.

## Account isolation and lifecycle

- `dolabi_app/lib/main.dart`
  - Added an auth-state-driven app bootstrap that opens and retains one local repository per guest/account identity.
  - Kept `dolabi_wardrobe.db` as guest-only legacy data and prevented demo seeding for authenticated accounts.
  - Recreates the Riverpod provider scope when the authenticated identity changes and loads that identity's local settings.
- `dolabi_app/lib/features/closet/data/wardrobe_repository.dart`
  - Added UUID-validated account database names and per-account SQLite file opening; kept the prior database name for guest mode.
- `dolabi_app/lib/features/closet/data/supabase_wardrobe_repository.dart`
  - Binds each repository instance to a specific auth UUID and uses identity-scoped local-to-remote mappings and media paths.
- `dolabi_app/lib/core/services/recommendation_history_service.dart`
  - Separates guest and account recommendation histories and refuses remote writes when the active Supabase identity differs from the scope.
- `dolabi_app/lib/providers/app_providers.dart`
  - Provides the active account identity to account-scoped services.
- `dolabi_app/lib/features/auth/presentation/auth_screen.dart`
  - Avoids reading the previous guest profile after a successful authenticated sign-in.
- `dolabi_app/lib/features/profile/presentation/profile_screen.dart`
  - Sign-out no longer deletes local records or images; each identity's database remains available on later sign-in.
- `dolabi_app/lib/l10n/app_en.arb`, `dolabi_app/lib/l10n/app_ar.arb`, and generated localization sources
  - Clarifies that each account's data is separated and retained on-device.

## Release and privacy safeguards

- `dolabi_app/android/app/build.gradle.kts`
  - Release signing now uses only all four owner-provided `DOLABI_UPLOAD_*` environment values. Without them, the APK/AAB are unsigned; partial configuration fails the build.
- `dolabi_app/android/app/src/main/AndroidManifest.xml`
  - Removes legacy storage and phone-state permissions merged by a dependency, while retaining permissions used by documented app features.
- `dolabi_app/lib/core/services/replicate_try_on_service.dart`
  - Paid inference is unavailable by default and fails closed unless `DOLABI_ENABLE_PAID_TRY_ON` is explicitly enabled.

## Regression coverage

- `dolabi_app/test/unit/sqlite_repository_test.dart`
  - Added guest/account A/account B database persistence and isolation checks, including outfits/profile data and UUID path validation.
- `dolabi_app/test/unit/recommendation_history_test.dart`
  - Added guest/account history separation coverage.
- `dolabi_app/test/unit/ai_service_readiness_test.dart`
  - Added a fail-closed paid Try-On readiness test.

## Data transition

Legacy unscoped SQLite and preference data is not automatically attributed to an authenticated user. The old SQLite database remains available in guest mode; old unscoped sync mappings are ignored. No destructive data migration was run.

