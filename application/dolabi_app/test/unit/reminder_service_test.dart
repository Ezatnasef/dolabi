import 'package:dolabi/core/services/reminder_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reminder IDs are stable and isolated across account scopes', () {
    final date = DateTime(2026, 12, 1);
    const accountA = 'a1111111-1111-4111-8111-111111111111';
    const accountB = 'b2222222-2222-4222-8222-222222222222';

    final accountAId = ReminderService.notificationIdForDate(date, accountA);
    final accountBId = ReminderService.notificationIdForDate(date, accountB);

    expect(
      accountAId,
      isNot(ReminderService.notificationIdForDate(date, null)),
    );
    expect(accountAId, isNot(accountBId));
    expect(
      accountAId,
      ReminderService.notificationIdForDate(
        DateTime(2026, 12, 1, 23, 59),
        accountA,
      ),
    );
    expect(accountAId, inInclusiveRange(0, 0x7fffffff));
  });
}
