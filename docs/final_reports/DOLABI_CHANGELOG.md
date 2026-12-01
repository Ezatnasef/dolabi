# Dolabi Audit Changelog

## Local implementation and test changes

- Fixed `RuleBasedOutfitRecommender` layering for strong, non-hot wind while
  preserving hot-weather behavior.
- Hardened Open-Meteo response parsing for negative wind speed and
  non-integral weather codes; added missing/invalid response regression tests.
- Added deterministic candidate export for the active and experimental
  recommenders across 11 human-review scenarios.
- Added a CSV test that verifies scenario coverage and blank human relevance
  labels.
- Added a Python evaluator for P@3, R@3, NDCG@3, coverage, diversity,
  validity, and repetition; ranking metrics stay null without complete human
  labels.
- Added English LTR, Arabic RTL, and light/dark profile widget assertions at a
  phone-sized viewport.
- Added pinned pytest development dependency and test setup instructions for
  the CatVTON worker.
- Replaced native durability assumptions with an account-scoped SQLite
  `offline_sync_outbox` table, including migration, reopen, coalescing,
  account-isolation, malformed-state, and confirmed-removal coverage.
- Added account-scoped durable offline sync operations for item, outfit, plan,
  and profile mutations, with coalescing and retry semantics.
- Upgraded the audited ML and worker Pillow manifests from 11.3.0 to 13.0.0.

## Deliverables

- [DOLABI_FINAL_PROJECT_AUDIT.md](./DOLABI_FINAL_PROJECT_AUDIT.md)
- [DOLABI_RECOMMENDATION_ENGINE_FINAL_REPORT.md](./DOLABI_RECOMMENDATION_ENGINE_FINAL_REPORT.md)
- [DOLABI_RECOMMENDATION_HUMAN_REVIEW.csv](./DOLABI_RECOMMENDATION_HUMAN_REVIEW.csv)
- [DOLABI_TEST_COVERAGE_REPORT.md](./DOLABI_TEST_COVERAGE_REPORT.md)
- [DOLABI_SECURITY_AUDIT.md](./DOLABI_SECURITY_AUDIT.md)
- [DOLABI_RELEASE_READINESS.md](./DOLABI_RELEASE_READINESS.md)
- [DOLABI_REMAINING_BLOCKERS.md](./DOLABI_REMAINING_BLOCKERS.md)
- This changelog.

## Validation snapshot

- Flutter analyzer: pass, no issues.
- Flutter full suite: 160 passed, 1 skipped.
- Recommendation-focused Flutter tests: 70 passed.
- Python recommendation evaluator tests: 10 passed.
- CatVTON worker: pytest 27 passed; unittest 22 passed.
- Shipped TFLite: 289/341 = 84.75% on the fixed validation set.
- Debug APK built and debug signature verified.
- Release APK and AAB built but unsigned; no installation or distribution.

No Supabase migration, production data, secret, production model, or
user-facing release behavior was changed. No deployment, commit, push, or
store publication was performed.
