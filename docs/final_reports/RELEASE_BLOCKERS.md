# Release Blockers

The release candidate is **not ready to publish**. None of the following items should be inferred as passed from a successful build or unit test.

## Critical release blockers

1. **Android two-account runtime isolation — BLOCKED**
   - The existing API 35 AVD was launched read-only from `F:\Android\Sdk`; ADB reported `emulator-5554 offline`.
   - No app installation, two-account journey, restart test, or device screenshot was obtained.
   - The mandatory account A/account B local and remote proof remains outstanding.
2. **Disposable Supabase staging and deployed RLS — UNVERIFIED**
   - No staging project or authorized staging credentials were available.
   - Migration source contains per-user policies, but live database and storage policies, account switching, auth, sync, and storage ownership were not tested.
   - No migration, function, or production service was contacted.
3. **Account deletion — NOT IMPLEMENTED**
   - The app does not have a verified secure backend deletion flow for Auth, relational data, storage objects, local files, sync mappings, and session invalidation.
   - Do not claim in-app or backend account deletion works.
4. **Public account-deletion request page — NOT LIVE**
   - No public URL was verified. Owner-controlled domain/hosting and exact support/contact details are needed before publication.
5. **Release signing — BLOCKED**
   - Fresh APK/AAB are unsigned. The owner upload keystore and its four secret environment values were not supplied.
   - Do not replace them with a Debug key, generate a signing identity, or publish these artifacts.
6. **Real virtual Try-On — BLOCKED**
   - Paid Replicate inference was not authorized or invoked. The feature fails closed by default behind `DOLABI_ENABLE_PAID_TRY_ON`.
7. **Final Release device validation — BLOCKED**
   - The Release APK was built and its metadata/assets inspected but could not be installed on a connected Android device.
8. **Store, privacy, and legal approvals — REQUIRED**
   - Privacy policy, uploaded-image retention/deletion disclosures, AI processing, Data Safety answers, content rating, app access instructions, and listing assets require owner/legal confirmation.

## Additional unverified behavior

- Durable offline sync, retry/outbox, and conflict resolution are not proven; do not describe the current behavior as durable offline synchronization.
- Release TFLite inference is not proven. APK/AAB asset packaging alone is not model-runtime QA.
- Android notifications, camera/permission denial, location, localization/RTL, ANRs, memory use, and restart journeys were not exercised on a connected final APK.
- The legacy unscoped database remains guest-only; no ambiguous legacy records are silently assigned to an authenticated account.

