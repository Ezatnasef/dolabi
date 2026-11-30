# Repository Cleanup Report

**Audit date:** 2026-11-29
**Git status:** Git was unavailable at the repository root and nested
`dolabi_app`; no branch, staged files, or baseline diff could be inspected.
Changes were therefore limited to unambiguous moves, cache cleanup, formatting,
and documentation.

## Inventory

The repository contains two major work areas:

- `dolabi_app/` — Flutter application and associated backend/ML/research assets.
- Root evidence areas — CatVTON QA, release evidence, Android QA captures,
  reports, notebooks, and historical snapshots.

Large directories are intentionally retained:

- `dolabi_app/build/` — includes generated APK and build evidence.
- `dolabi_app/.venv/` — Python environment.
- `dolabi_app/ml/` — research scripts, datasets, benchmarks, caches, and models.
- `DOLABI_RELEASE_EVIDENCE_2026/` — APK and runtime evidence.
- `DOLABI_CATVTON_QA_20261129/` — private CatVTON QA inputs.
- `docs/evidence/android-qa/scr/` — Android QA artifacts.

## Moves

| Old path | New path | Reason |
|---|---|---|
| `New folder/` | `research/catvton/2026-11-29-results/` | Clear CatVTON notebook/report/image archive received a meaningful path |
| `scr/` | `docs/evidence/android-qa/scr/` | Android QA screenshots, XML, databases, and diagnostics organized as evidence |

No duplicate copies were created.

## Removed items

| Path | Reason |
|---|---|
| `.pytest_cache/` | Reproducible pytest cache |
| `dolabi_app/.pytest_cache/` | Reproducible pytest cache |
| `dolabi_app/.run-tmp/` | Temporary run scratch directory |
| `dolabi_app/.validation-tmp/` | Temporary validation scratch directory |
| `dolabi_app/.dart_tool/` | Reproducible Flutter package/build cache |

No notebooks, datasets, images, masks, model files, APKs, migrations,
screenshots, benchmarks, reports, or experiment directories were removed.

## Formatting-only source changes

`dart format` reported and formatted eight files:

- `lib/core/services/clothing_classifier.dart`
- `lib/core/services/outfit_ranking_eligibility_policy.dart`
- `lib/features/closet/data/supabase_storage_uploader_io.dart`
- `lib/features/closet/data/supabase_storage_uploader_web.dart`
- `lib/features/try_on/data/remote_try_on_job.dart`
- `lib/features/try_on/data/remote_try_on_repository.dart`
- `lib/shared/widgets/photo_preview.dart`
- `test/unit/outfit_ranking_eligibility_policy_test.dart`

These were formatting changes; no feature behavior was intentionally changed.
Post-format Flutter analysis and tests passed.

## Manual review

- `.venv/` and `dolabi_app/.venv/` are preserved because they may contain a
  usable local Python environment, but they are reproducible caches.
- `dolabi_app/build/` is preserved because it contains APK evidence and build
  artifacts.
- `coverage/` is preserved as test evidence.
- Ambiguous experimental directories remain under `dolabi_app/ml/` and were not
  moved or deleted.

## Broken-reference review

No repository-wide reference rewrite was required by the two evidence-folder
moves because no code or documentation references pointed to their old names.
