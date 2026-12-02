# Dolabi Setup and Testing Guide

## Flutter app

Use the active app directory:

```powershell
Set-Location F:\Projects\Dolabi\application\dolabi_app
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter build web
```

The debug APK is written to:

```text
build/app/outputs/flutter-apk/app-debug.apk
```

The web build completes. The SDK Wasm dry run can crash internally, so final validation should use `flutter build web --no-wasm-dry-run`. The real browser fallback intentionally reports that automatic tagging is unavailable and requires manual review; it must never fake TFLite predictions.

Without Supabase compile-time values, the app uses its local/demo data path. To configure a separate test backend, provide only a staging URL and publishable/anon key at launch:

```powershell
flutter run --dart-define=SUPABASE_URL=<staging-url> --dart-define=SUPABASE_PUBLISHABLE_KEY=<staging-publishable-key>
```

Never put a Supabase service-role key in Flutter code, command history, reports, or client configuration. No real staging values are included in this repository.

## Python CatVTON worker tests

```powershell
Set-Location F:\Projects\Dolabi\backend\python_workers\catvton_worker
python -m pytest tests -q
```

The notebook contract tests use the canonical app copy at `application/dolabi_app/ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb`.

## Android emulator

Use a dedicated QA AVD, not the user's primary Pixel AVD. A smoke test on `Dolabi_Demo_Clean_37` (API 37) reached Sign in and guest Home, and opened Closet, Add Item, Outfits, Profile, and Try-On screens. Screenshots are in `docs/finalization/screenshots/`. This verifies app startup and navigation only; it does not verify account auth, CRUD, classifier inference, or CatVTON. A transient launcher ANR occurred on cold boot, but the app became responsive after dismissal.

## Supabase

Only run migrations and the SQL RLS tests against an isolated development/staging project. The local `supabase.env.example.json` contains placeholders. The RLS pgTAP suite is `supabase/tests/try_on_jobs_rls.test.sql`; it has not been executed because the Supabase CLI and Docker are unavailable in this environment.

Current blocker verification: the authenticated account sees only `Dolabi Project` (`xlhfwkodzfefsfnenijb`), with status `INACTIVE`; project creation is denied with `Forbidden`; Docker is absent; a PostgreSQL 17 fallback package download is denied with HTTP 403. The exact required owner action is to provide or authorize an isolated staging project and its publishable URL/key, or grant a functioning Docker/PostgreSQL environment.

## CatVTON

The current integration is a manual Kaggle workflow. Use the pinned revisions in the Kaggle notebook, inspect the mask before inference, and do not treat historical/illustrative images as fresh inference evidence. The test image inputs are local and excluded from Git.

Current blocker verification: Kaggle started a Tesla T4 session and created synthetic 768x1024 Kaggle inputs, but no fresh `catvton_result.png` or `REAL CATVTON INFERENCE PASS` was produced. The session still requires successful dependency/model completion or a user-visible restart/authentication step before an inference can be validated.

## Classifier regression check

Run the focused safety tests and full app suite from `application/dolabi_app`:

```powershell
flutter test --no-pub test/unit/clothing_classifier_postprocessor_test.dart
flutter test --no-pub
flutter analyze --no-pub
```

The focused tests verify abstention for close Bottoms/Dresses outputs and preserve a clear category output. The user's trousers photos are private local diagnostics and are not checked into Git. Current direct production-model inference on those diagnostics did not produce Dresses as argmax; both top scores were Accessories below the existing `0.65` auto-tag threshold. The validation data and original training preprocessing are not available in this workspace, so do not claim a new accuracy result or retraining improvement.

## Free API and offline limitation

No public hosted inference endpoint is configured. The current Kaggle workflow requires a network connection and user action. A previously saved result can be reopened locally, but new CatVTON inference does not run on the phone. This PC's Quadro M1200 is below the CatVTON worker's Tesla T4 requirement. See [DOLABI_FREE_VIRTUAL_TRYON_API.md](./DOLABI_FREE_VIRTUAL_TRYON_API.md) for the free-host review and current blockers.

## Project closure

Use [PROJECT_CLOSURE.md](./PROJECT_CLOSURE.md) as the single source of truth for final status. The closure distinguishes source implementation, automated tests, live runtime behavior, and external integration verification.
