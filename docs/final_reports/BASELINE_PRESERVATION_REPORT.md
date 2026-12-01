# Baseline Preservation Report

Generated: 2026-11-13  
Project: `F:\Projects\Dolabi`  
Flutter app: `F:\Projects\Dolabi\dolabi_app`

## Result

| Check | Status | Evidence |
|---|---|---|
| Project backup created before release work | PASS | `00_BASELINE\project_backup_20261113_101945` |
| Source inventory counts match | PASS | 93,579 files in both source and backup |
| Backup has no missing/extra files | PASS | 0 missing and 0 extra |
| Backup byte-for-byte size parity | FAIL | One nested `.git\config` differs by 35 bytes |
| Zero-byte source files copied | PASS | All 979 zero-byte source files are also zero-byte in the preserved snapshot |
| Original API 35 evidence copied, not moved | PASS | 218 files / 93,913,999 bytes; originals retained |
| Usable screenshots in the original evidence | PASS with limitation | Nine zero-byte placeholders were preserved but not treated as screenshots |
| Root Git status/diff available | NOT VERIFIED | No `.git` repository at `F:\Projects\Dolabi` |

The project copy excluded only reproducible build/cache directories (`build`, `.dart_tool`, `.gradle`, `.kotlin`) and the evidence folder itself. The backup copy completed with no failed files. The one inventory discrepancy is `dolabi_app\ml\source\clothing-dataset-small\.git\config`: source inventory 418 bytes, backup 453 bytes. This is a nested dataset Git metadata file; it was not overwritten or repaired. The backup therefore is complete by file count but is not byte-identical.

The original source inventory records 979 zero-byte files, all under `dolabi_app`; the preserved snapshot contains the same 979 zero-byte files. They are part of the original project snapshot, not missing copy results. The nine additional zero-byte PNG placeholders are in the copied prior QA evidence and are separately listed below.

Supporting evidence: [backup integrity check](../00_BASELINE/backup_integrity_check.txt), [mismatch detail](../00_BASELINE/backup_inventory_mismatch_detail_20261113.txt), [source inventory](../00_BASELINE/project_source_inventory_20261113.tsv), and [copy log](../00_BASELINE/backup_robocopy_20261113_101945.log).
The empty prior screenshot placeholders are listed in [zero_byte_baseline_screenshot_placeholders_20261113.txt](../00_BASELINE/zero_byte_baseline_screenshot_placeholders_20261113.txt); they were preserved without modification.

## Preserved Android QA Baseline

- Original APK: [app-debug-baseline.apk](../00_BASELINE/app-debug-baseline.apk), 529,893,724 bytes, SHA-256 `B149337760FB044C1BE4232FB0776C40AB4A3B248817B3F554355B198D21E38B`.
- Original successful API 35 evidence: [api35_original](../00_BASELINE/api35_original/), copied without moving originals.
- Previous baseline results: 100 Flutter tests passed, `flutter analyze` clean, and APK build succeeded.
- No standalone QA report was present in the prior evidence directory. A clearly labeled reconstructed summary from retained logs/screenshots is [baseline_qa_summary_reconstructed_20261113.md](../00_BASELINE/baseline_qa_summary_reconstructed_20261113.md).
- The prior classifier fix in `lib/.../clothing_classifier_io.dart` was preserved. It retains the output tensor dimensions for inference and flattens the output after inference to handle the model output shape `[1, 6]`.
- Preserved AVD configuration and launch/runtime logs are in `00_BASELINE\api35_original`.

## Release-Task Source Changes

There is no root Git repository, so Git status/diff cannot be claimed. A source hash comparison against the pre-change backup found 11 changed files and 2 new test files; see [source hash diff](../02_RELEASE_READINESS_AUDIT/source_hash_diff_20261113.txt).

| File | Why it changed |
|---|---|
| `lib/shared/widgets/photo_preview_io.dart` | Correctly preview remote/local photo references in the IO photo widget. |
| `lib/features/profile/data/backup_service.dart` | Resolve imported backup image references/paths consistently. |
| `lib/features/closet/data/wardrobe_repository.dart` | Align repository deletion behavior so deleting a garment does not delete its saved outfit. |
| `lib/features/try_on/presentation/try_on_screen.dart` | Handle Try-On result save/share behavior and show clear image-sharing/retention disclosure. |
| `lib/l10n/app_ar.arb` | Add Arabic privacy and image-sharing disclosure text. |
| `lib/l10n/app_en.arb` | Add English privacy and image-sharing disclosure text. |
| `lib/core/l10n/generated/app_localizations.dart` | Regenerated localization API for the added disclosure strings. |
| `lib/core/l10n/generated/app_localizations_ar.dart` | Regenerated Arabic localization strings. |
| `lib/core/l10n/generated/app_localizations_en.dart` | Regenerated English localization strings. |
| `test/unit/repository_test.dart` | Cover garment deletion/outfit preservation behavior. |
| `test/unit/sqlite_repository_test.dart` | Cover the same deletion behavior in SQLite repository tests. |
| `test/unit/backup_service_test.dart` (new) | Verify backup image reference/path handling. |
| `test/unit/photo_preview_test.dart` (new) | Verify photo preview behavior for local/remote photo references. |

No model was modified or retrained. The pre-existing classifier fix was not changed during this release-readiness work.
