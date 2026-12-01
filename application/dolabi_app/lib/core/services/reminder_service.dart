import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

class ReminderService {
  ReminderService() : _plugin = FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  var _initialized = false;

  static int notificationIdForDate(DateTime date, String? accountId) {
    final dateKey =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    final key = '${accountId ?? 'guest'}:$dateKey';
    var hash = 0x811c9dc5;
    for (final codeUnit in key.codeUnits) {
      hash = ((hash ^ codeUnit) * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }

  static int notificationIdForLaundry(int itemId, String? accountId) {
    final key = '${accountId ?? 'guest'}:laundry:$itemId';
    var hash = 0x811c9dc5;
    for (final codeUnit in key.codeUnits) {
      hash = ((hash ^ codeUnit) * 0x01000193) & 0xffffffff;
    }
    return (hash & 0x7fffffff) | 0x40000000;
  }

  Future<void> _initialize() async {
    if (_initialized) return;
    timezone_data.initializeTimeZones();
    const initialization = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _plugin.initialize(settings: initialization);
    _initialized = true;
  }

  Future<bool> scheduleOutfitReminder({
    required int id,
    required DateTime outfitDate,
    required String title,
    required String body,
  }) async {
    final permission = await Permission.notification.request();
    if (!permission.isGranted) return false;
    await _initialize();

    final reminder = DateTime(
      outfitDate.year,
      outfitDate.month,
      outfitDate.day - 1,
      19,
    );
    if (reminder.isBefore(DateTime.now())) return false;
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: timezone.TZDateTime.from(reminder, timezone.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'outfit_reminders',
          'Outfit reminders',
          channelDescription: 'Reminders for outfits planned in Dolabi',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
    return true;
  }

  Future<void> cancel(int id) async {
    await _initialize();
    await _plugin.cancel(id: id);
  }

  Future<bool> scheduleLaundryReminder({
    required int itemId,
    required String itemName,
    required String? accountId,
    required DateTime readyAt,
    String? title,
    String? body,
  }) async {
    final permission = await Permission.notification.request();
    if (!permission.isGranted) return false;
    await _initialize();
    if (!readyAt.toUtc().isAfter(DateTime.now().toUtc())) return false;
    final id = notificationIdForLaundry(itemId, accountId);
    await _plugin.zonedSchedule(
      id: id,
      title: title ?? 'Dolabi - Laundry',
      body:
          body ??
          '$itemName is expected to be ready. Confirm that washing and drying are complete.',
      scheduledDate: timezone.TZDateTime.from(readyAt.toUtc(), timezone.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'laundry_ready',
          'Laundry readiness',
          channelDescription:
              'Notifications when a wardrobe item is expected to be ready',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
    return true;
  }

  Future<void> cancelLaundryReminder({
    required int itemId,
    required String? accountId,
  }) async {
    await cancel(notificationIdForLaundry(itemId, accountId));
  }
}
