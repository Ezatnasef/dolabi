# Dolabi Final Acceptance Report

**Branch:** `cleanup/autonomous-20261130`

**Final status: NO-GO / production distribution blocked**

**Graduation demo state: CONDITIONAL GO for local source and dataset demo.**

## Implemented locally

- Root clutter was removed; prohibited old application/evidence folders no
  longer exist at root. The authoritative application is
  `application/dolabi_app`.
- Prepared official clothing split under `ai/datasets/classification/splits`:
  3068 train, 341 validation, 372 test, 3781 valid total.
- Added real audit, split, source-to-app mapping, and near-duplicate scripts.

- Account-scoped durable SQLite native outbox implemented in each account's
  local SQLite database; SharedPreferences is retained only as a Web/memory
  fallback and as sync mapping/photo cache storage.
- Queue operations coalesce by account and entity; deletes supersede stale
  upserts and upserts supersede stale deletes.
- Corrupt queue entries are ignored; valid operations are retried and removed
  only after a successful flush.
- Authenticated wardrobe, outfit, plan, and profile reads fall back to local
  SQLite data on network failure.
- Network write failures queue item, outfit, plan, and profile mutations.
- `SupabaseWardrobeRepository` now exposes account-scoped retry behavior rather
  than losing failed remote mutations.
- Strong-wind recommendation behavior and invalid weather parsing are covered
  by regression tests.
- English LTR, Arabic RTL, and light/dark profile widget checks were added.
- Six obsolete, unreferenced duplicate root reports were removed after confirming
  that canonical reports and live READMEs do not depend on their names.
- Reproducible `.dart_tool`, pytest caches, and targeted Dart/Python caches were
  removed. The virtual environment, build evidence, datasets, model artifacts,
  APK evidence, and retained historical documentation were not removed.
- `Pillow==11.3.0` was replaced by `Pillow==13.0.0` in the ML and CatVTON
  worker dependency manifests after a dependency audit found known
  vulnerabilities. The audited ML requirements now report no known
  vulnerabilities.

## Verification

| Check | Result |
|---|---|
| `flutter pub get` | PASS |
| `flutter analyze --no-pub lib test` | PASS, no issues |
| Full Flutter suite | PASS, 160 passed, 1 skipped |
| Outbox + SQLite targeted suite | PASS, 19 passed |
| Python recommendation evaluator tests | PASS, 10 passed |
| CatVTON worker pytest | PASS, 27 passed |
| CatVTON worker unittest | PASS, 22 passed |
| Debug APK build | PASS, rebuilt; debug-signature v2 verifies |
| Release APK build | PASS, rebuilt from a clean sequential build; independent `unzip -t` reports no errors |
| Release APK archive | 93,547,972 bytes; SHA-256 `1492d8c5e1810301e7aa2d262f5317fd48c4dd4c3822d9d98bbb95eeb121fb15`; independent archive verification passed; owner signing unavailable |
| Release AAB build | PASS, 87,503,070 bytes; SHA-256 `d0d1d63597d5e378cc43f86eade88537d8060b2c140bd5965f326e222f640c86`; owner signing unavailable |

The outbox and repository changes were analyzed and targeted tests passed, but
live Supabase behavior was not tested. Staging credentials and a staging
database are absent.

## Recommendation decision

Production remains `RuleBasedOutfitRecommender`. Experimental candidate
generation, compatibility scoring, and evidence eligibility remain detached.
The 42-row human-review CSV has 11 scenarios and all 42 relevance fields blank.
No P@3, R@3, or NDCG@3 metric is reported as a human benchmark.

## Cleanup

- Recovery point: new branch `cleanup/autonomous-20261130`.
- Existing user changes were preserved.
- Deleted files: 6 obsolete root reports; 3 pytest/Dart cache locations.
- Source files deleted: 0.
- Consolidated documentation: 6 duplicate root reports removed and superseded
  by canonical DOLABI reports.
- Verified reproducible cache reclamation: `.dart_tool` 850,470,158 bytes;
  app and worker pytest caches 8,686 bytes. The six removed duplicate reports
  occupied 6,204 bytes. Verified minimum measured reclamation: 850,485,048
  bytes. This excludes cache and build artifacts that were cleaned and rebuilt,
  virtual-environment contents, and datasets/model evidence.

## External blockers

- Android emulator system image was unavailable; isolated emulator install and
  APK UI launch are NOT TESTED.
- Live Supabase staging and two disposable accounts are unavailable.

- Owner-controlled release signing credentials.
- Authorized Supabase staging project and two disposable accounts.
- Live RLS, Storage, sync, auth, deletion, and account isolation verification.
- Disposable physical Android/emulator runtime and notification delivery.
- Human relevance labels for recommendation ranking.
- Owner/privacy/licensing/legal approvals for CatVTON, Play Store declarations,
  and public account deletion.
- Virtual Try-On remote integration remains deferred: the remote feature flag
  and provider are not production-verified, and the manual Kaggle route remains
  the only externally demonstrated workflow.

No Supabase migration, production data, secret, APK installation, app
publication, or paid inference was performed.
