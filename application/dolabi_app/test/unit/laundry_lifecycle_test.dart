import 'package:dolabi/core/services/laundry_lifecycle.dart';
import 'package:dolabi/core/services/reminder_service.dart';
import 'package:dolabi/features/closet/data/wardrobe_repository.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MemoryWardrobeRepository repository;
  late _FakeReminderService reminders;
  late LaundryLifecycle lifecycle;

  setUp(() {
    repository = MemoryWardrobeRepository();
    reminders = _FakeReminderService();
    lifecycle = LaundryLifecycle(repository: repository, reminders: reminders);
  });

  ClothingItem item() => ClothingItem(
    id: 1,
    name: 'Blue shirt',
    category: ClothingCategory.tops,
    color: 'Blue',
    colorValue: 0xff657d9d,
    seasons: const [Season.spring],
    styles: const ['casual'],
    material: 'Cotton',
    createdAt: DateTime.utc(2026, 1, 1),
  );

  test('entering laundry sets a 24-hour expected availability', () async {
    final started = DateTime.utc(2026, 11, 29, 12);
    final entered = await lifecycle.enterLaundry(item(), startedAt: started);

    expect(entered.inLaundry, isTrue);
    expect(entered.laundryStartedAt, started);
    expect(
      entered.expectedAvailableAt,
      started.add(const Duration(hours: 24)).toLocal(),
    );
    expect(reminders.scheduled, hasLength(1));
  });

  test('mark clean restores availability and cancels notification', () async {
    final entered = await lifecycle.enterLaundry(
      item(),
      startedAt: DateTime.utc(2026, 11, 29, 12),
    );
    final cleaned = await lifecycle.markClean(entered);

    expect(cleaned.inLaundry, isFalse);
    expect(cleaned.laundryStartedAt, isNull);
    expect(cleaned.expectedAvailableAt, isNull);
    expect(cleaned.isAvailable, isTrue);
    expect(reminders.cancelled, hasLength(1));
  });

  test('expired laundry time does not mark the item clean', () async {
    final entered = await lifecycle.enterLaundry(
      item(),
      startedAt: DateTime.now().toUtc().subtract(const Duration(hours: 25)),
    );

    expect(entered.inLaundry, isTrue);
    expect(entered.laundryTimeExpired, isTrue);
    expect(entered.isAvailable, isFalse);
  });

  test('multiple laundry items receive independent notification IDs', () async {
    await lifecycle.enterLaundry(item(), startedAt: DateTime.now().toUtc());
    await lifecycle.enterLaundry(
      item().copyWith(id: 2, name: 'Black shirt'),
      startedAt: DateTime.now().toUtc(),
    );

    expect(reminders.scheduledItemIds.toSet(), {1, 2});
  });

  test('wearing a clean item does not retain stale laundry timestamps', () {
    final withStaleState = item().copyWith(
      timesWorn: 1,
      lastWornAt: DateTime.utc(2026, 11, 29),
      inLaundry: false,
      clearLaundry: true,
    );

    expect(withStaleState.laundryStartedAt, isNull);
    expect(withStaleState.expectedAvailableAt, isNull);
  });
}

class _FakeReminderService extends ReminderService {
  final scheduledItemIds = <int>[];
  final cancelled = <int>[];
  final scheduled = <Map<String, Object?>>[];

  @override
  Future<bool> scheduleLaundryReminder({
    required int itemId,
    required String itemName,
    required String? accountId,
    required DateTime readyAt,
    String? title,
    String? body,
  }) async {
    scheduledItemIds.add(itemId);
    scheduled.add({'itemId': itemId, 'readyAt': readyAt});
    return true;
  }

  @override
  Future<void> cancelLaundryReminder({
    required int itemId,
    required String? accountId,
  }) async {
    cancelled.add(itemId);
  }
}
