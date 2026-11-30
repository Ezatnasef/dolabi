# Laundry, Recommendation Context, and Reliability Implementation Report

## Status

Release status remains `NO-GO FOR PRODUCTION DISTRIBUTION`.

## Repository areas changed

- `lib/shared/models/models.dart`
- `lib/core/services/laundry_lifecycle.dart`
- `lib/core/services/reminder_service.dart`
- `lib/core/services/outfit_recommender.dart`
- `lib/features/outfits/domain/recommendation_rules.dart`
- `lib/features/closet/data/wardrobe_repository.dart`
- `lib/features/closet/data/supabase_wardrobe_repository.dart`
- `lib/features/closet/presentation/closet_screen.dart`
- `lib/features/closet/presentation/item_detail_screen.dart`
- `lib/features/laundry/presentation/laundry_screen.dart`
- `lib/features/outfits/presentation/outfits_screen.dart`
- `lib/features/planner/presentation/planner_screen.dart`
- `lib/providers/app_providers.dart`
- `lib/l10n/app_en.arb`
- `lib/l10n/app_ar.arb`
- `supabase/migrations/20261129190000_laundry_lifecycle.sql`
- New and updated unit tests

## Laundry lifecycle

Implemented:

- `inLaundry` remains the existing business flag.
- `laundryStartedAt` and `expectedAvailableAt` are stored locally and remotely.
- Entering laundry sets the default 24-hour expected availability.
- Mark clean clears both timestamps and cancels the item reminder.
- Expired laundry time remains unavailable until explicit clean confirmation.
- Bulk and individual clean actions use the same lifecycle service.

## Notifications

Implemented in source:

- Unique item/account notification IDs.
- 24-hour scheduling.
- Cancellation on mark-clean.
- Restart reconciliation.
- Arabic and English notification strings.
- Permission-denied handling inherited from the reminder service.

Real Android notification delivery remains not runtime-verified because no
device or emulator was available.

## Recommender context

Implemented:

- `RecommendationContext`.
- `RecommendationLocation` values.
- `OutfitEnvironment` values.
- Location/environment style preferences in the existing rule-based engine.
- Central laundry eligibility through `ClothingItem.isAvailable`.

The recommender remains rule-based.

## Unavailable outfit protection

Implemented source guards:

- Recommender excludes laundry items.
- Outfit builder filters laundry items.
- Builder save revalidates selected items.
- Outfit wear revalidates the outfit.
- Planner plans revalidate the selected outfit.
- Saved outfit cards show a laundry-unavailable explanation.

## Validation

Executed:

- `flutter analyze --no-pub`: PASS, exit 0.
- `flutter test --no-pub`: PASS, 143 passed, 1 skipped.
- `python -m pytest -q` in `dolabi_app/backend/catvton_worker`: 27 passed.
- `flutter build apk --debug --no-pub`: PASS, exit 0.

Final debug APK:

- Size: 575794075 bytes.
- SHA-256: `8f14471af297a2b74f0ff891911ab97e7e3ecb44401e7bff8b00d8fb45dd46f6`.
- Android v2 signature: verified.

Not executed:

- Android runtime launch.
- Notification delivery.
- Physical mark-clean and restart persistence test.
