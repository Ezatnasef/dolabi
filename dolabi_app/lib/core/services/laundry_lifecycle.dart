import '../../features/closet/data/wardrobe_repository.dart';
import '../../shared/models/models.dart';
import 'reminder_service.dart';

class LaundryLifecycle {
  const LaundryLifecycle({required this._repository, required this._reminders});

  final WardrobeRepository _repository;
  final ReminderService _reminders;

  static const defaultDuration = Duration(hours: 24);

  Future<ClothingItem> enterLaundry(
    ClothingItem item, {
    DateTime? startedAt,
    String? accountId,
    String? notificationTitle,
    String? notificationBody,
  }) async {
    if (item.inLaundry) {
      throw StateError('The item is already in laundry.');
    }
    final started = (startedAt ?? DateTime.now()).toUtc();
    final expected = started.add(defaultDuration).toLocal();
    final updated = item.copyWith(
      inLaundry: true,
      laundryStartedAt: started,
      expectedAvailableAt: expected,
    );
    await _repository.saveItem(updated);
    await _reminders.scheduleLaundryReminder(
      itemId: item.id,
      itemName: item.name,
      accountId: accountId,
      readyAt: expected,
      title: notificationTitle,
      body: notificationBody,
    );
    return updated;
  }

  Future<ClothingItem> markClean(ClothingItem item, {String? accountId}) async {
    if (!item.inLaundry) return item;
    final updated = item.copyWith(inLaundry: false, clearLaundry: true);
    await _repository.saveItem(updated);
    await _reminders.cancelLaundryReminder(
      itemId: item.id,
      accountId: accountId,
    );
    return updated;
  }

  Future<ClothingItem> rescheduleLaundry(
    ClothingItem item, {
    required DateTime readyAt,
    String? accountId,
    String? notificationTitle,
    String? notificationBody,
  }) async {
    if (!item.inLaundry) {
      throw StateError('Only laundry items can be rescheduled.');
    }
    final updated = item.copyWith(expectedAvailableAt: readyAt.toLocal());
    await _repository.saveItem(updated);
    await _reminders.scheduleLaundryReminder(
      itemId: item.id,
      itemName: item.name,
      accountId: accountId,
      readyAt: readyAt,
      title: notificationTitle,
      body: notificationBody,
    );
    return updated;
  }

  Future<void> reconcileNotifications({
    required List<ClothingItem> items,
    String? accountId,
    String Function(ClothingItem)? titleBuilder,
    String Function(ClothingItem)? bodyBuilder,
  }) async {
    for (final item in items) {
      if (!item.inLaundry || item.expectedAvailableAt == null) {
        await _reminders.cancelLaundryReminder(
          itemId: item.id,
          accountId: accountId,
        );
        continue;
      }
      await _reminders.scheduleLaundryReminder(
        itemId: item.id,
        itemName: item.name,
        accountId: accountId,
        readyAt: item.expectedAvailableAt!,
        title: titleBuilder?.call(item),
        body: bodyBuilder?.call(item),
      );
    }
  }
}
