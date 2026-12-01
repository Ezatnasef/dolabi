# SQLite and Persistence Audit

Date: 2026-11-13

- Local database schema version: 1.
- Tables inspected: clothing items, outfits, outfit-item relations, planned outfits, one local user profile, and app settings.
- Foreign keys are enabled. Deleting a clothing row cascades its outfit-item join rows; it does not delete the outfit itself.
- The SQLite open path has schema creation but no `onUpgrade` handler. Future schema evolution requires a migration strategy.
- Local tables and the single profile row are not user-scoped; account changes on one installation can share local state.
- Supabase synchronization writes local data before remote writes. No durable retry/outbox was found; network failure/reconciliation and conflict resolution were not verified.
- Database-row deletion does not itself prove local photo or remote storage-object deletion. No complete image-retention lifecycle was established.
- Image replacement was runtime-verified after force-stop/relaunch; see [runtime QA](../08_FINAL_REPORTS/ANDROID_RUNTIME_REGRESSION_QA.md).

Primary source: [wardrobe_repository.dart](../../dolabi_app/lib/features/closet/data/wardrobe_repository.dart), [supabase_wardrobe_repository.dart](../../dolabi_app/lib/features/closet/data/supabase_wardrobe_repository.dart).

