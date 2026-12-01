# Dolabi Remaining Blockers

Release remains **NO-GO** until the applicable blockers below are closed with
reproducible evidence.

## Critical release blockers

1. **Unsigned release artifacts.** The release APK and AAB build, but owner
   signing credentials were not supplied and neither release artifact is
   signed. The owner must securely provide the signing environment, increment
   version code, and verify signatures. Do not send key material in chat.
2. **No safe Supabase staging verification.** Need an approved disposable
   project, two test accounts, and test inbox for deployed RLS, Storage,
   account deletion, Auth lifecycle, sync, and recommendation-history
   isolation. No production service was contacted.
3. **Offline sync reliability gap.** Authenticated reads can require the remote
   path. An account-scoped durable outbox has now been implemented and locally
   tested, but live reconnect/conflict behavior and a staging-proven conflict
   policy remain unverified.
4. **No device journey.** Authentication, image permissions, classifier,
   recommendation, laundry, planner, reminders/notifications, and account
   switching need verification on a disposable device or emulator. None was
   installed or tested here.
5. **No human recommendation labels.** The review CSV has 42 output rows for
   11 scenarios and blank labels. Human relevance review is required before
   adopting experimental ranking or claiming quality metrics.

## High-priority unresolved items

- Shipped classifier accuracy is 84.75% overall and 56.25% for Dresses on the
  fixed 341-image set. The production model remains unchanged; no Android
  inference latency/memory or broader independent evaluation is available.
- The active recommendation engine does not use recorded likes/ratings in
  ranking, and its explanation fields are coarse. Compatibility weights are
  provisional and not calibrated by user relevance.
- Occasion/pattern and item-level warmth, rain resistance, wind resistance,
  formality, and seasonal evidence are incomplete. Do not treat all outerwear
  as rainproof/windproof.
- CatVTON real inference and the worker's clean Docker/GPU path remain
  unverified. CatVTON's documented CC BY-NC-SA 4.0 terms are non-commercial;
  separate base-model and dependency terms need review. No commercial-use
  claim is supported.
- Android notification delivery and permission handling need device tests.
- Privacy policy, public deletion-request page, Play Data Safety declarations,
  and merged permission rationale need owner approval.
- Dependency vulnerability scanning and complete runtime logging/TLS review
  were not performed.

## Validation caveats

- `flutter analyze --no-pub lib test` passed; a full-root analyzer result is
  not claimed.
- Debug, release APK, and release AAB builds succeeded, but the release outputs
  are unsigned. No build was installed.
- One Flutter test was skipped; current suite outcome is 160 passed, 1 skipped.
- `integration_test/` is present and empty; it was not removed or modified.
- The workspace lacks Git metadata, so repository history and a complete
  tracked/untracked diff cannot be verified.

## Approval needed

Owner approval is needed for use of a staging Supabase project/test identities,
release signing, the product's offline conflict policy, any production
recommender behavior change, any commercial/hosted Try-On plan, and legal
privacy/license declarations. No such external or production action was taken.
