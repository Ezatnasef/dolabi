# Dolabi

Dolabi is a bilingual Flutter wardrobe and outfit-planning application.

## Project layout

- `dolabi_app/` — Flutter application, tests, Android configuration, Supabase
  files, backend worker, assets, ML scripts, and research materials.
- `DOLABI_MASTER_TECHNICAL_DOCUMENTATION.md` — primary evidence-based technical
  reference.
- `FREE_KAGGLE_TRYON_GUIDE.md` — manual zero-cost CatVTON Kaggle workflow.
- `DOLABI_CATVTON_E2E_EXECUTION_REPORT.md` — CatVTON execution snapshot.
- `DOLABI_CATVTON_QA_20261129/` — private CatVTON QA inputs and outputs.
- `DOLABI_RELEASE_EVIDENCE_2026/` — APK and release evidence preserved locally.
- `research/catvton/2026-11-29-results/` — archived notebook and CatVTON result
  evidence moved from the previous ambiguous `New folder` name.
- `docs/evidence/android-qa/scr/` — historical Android QA screenshots, XML
  captures, database snapshots, and Gradle diagnostics.
- `docs/REPOSITORY_CLEANUP_REPORT.md` — cleanup and organization record.
- `docs/RELEASE_READINESS_REPORT.md` — current release gates.
- `docs/RESEARCH_INDEX.md` — index of preserved research artifacts.

## Flutter setup

```powershell
cd dolabi_app
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
```

Detailed application setup is available in
[`dolabi_app/README.md`](dolabi_app/README.md).

## Current validation

- Flutter analyze: passed, exit code 0.
- Flutter tests: 143 passed, 1 skipped.
- Python CatVTON worker tests: 27 passed.
- Debug APK built and signature-verified.
- Android launch: partially verified on a physical Android 13 device; import/save/reopen and notification delivery remain unverified.
- Current release status: `NO-GO FOR PRODUCTION DISTRIBUTION`.

## Enhancement status

- Laundry lifecycle, 24-hour reminders, and clean confirmation are implemented.
- Laundry items are excluded from recommendation and outfit-selection paths.
- Occasion, location, and environment context are integrated into the existing
  rule-based recommender.
- Real Android notification delivery and latest-device runtime remain blocked.

## Research and privacy

Experimental results, datasets, notebooks, model artifacts, screenshots, and
benchmark reports are retained under the repository and must not be assumed to
represent production behavior. Do not publish private Kaggle inputs or personal
photos.
