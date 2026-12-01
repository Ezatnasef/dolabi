import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dolabi/core/services/recommendation_history_service.dart';

void main() {
  test(
    'tracks repeated looks and rejects them after the repetition limit',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final history = RecommendationHistoryService(
        preferences: preferences,
        client: null,
      );

      for (var index = 0; index < 3; index++) {
        await history.recordShown(
          itemIds: const [1, 2, 3],
          occasion: 'casual',
          reason: 'mild',
        );
      }

      expect(history.repetitionCount('1,2,3'), 3);
      expect(history.shouldAvoid('1,2,3'), isTrue);
    },
  );

  test('does not avoid a look before the third impression', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final history = RecommendationHistoryService(
      preferences: preferences,
      client: null,
    );

    for (var index = 0; index < 2; index++) {
      await history.recordShown(
        itemIds: const [7, 8],
        occasion: 'casual',
        reason: 'mild',
      );
    }

    expect(history.repetitionCount('7,8'), 2);
    expect(history.shouldAvoid('7,8'), isFalse);
  });

  test('preserves rating and rejects invalid ratings', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final history = RecommendationHistoryService(
      preferences: preferences,
      client: null,
    );

    await history.recordShown(
      itemIds: const [4, 5],
      occasion: 'work',
      reason: 'cool',
    );
    await history.recordFeedback(
      const [4, 5],
      RecommendationFeedback.liked,
      rating: 5,
    );

    expect(history.entries.single.rating, 5);
    expect(history.entries.single.feedback, RecommendationFeedback.liked);
    expect(
      () => history.recordFeedback(
        const [4, 5],
        RecommendationFeedback.liked,
        rating: 6,
      ),
      throwsArgumentError,
    );
  });

  test('keeps guest and account recommendation histories separate', () async {
    SharedPreferences.setMockInitialValues({
      'dolabi_recommendation_history': <String>[],
    });
    final preferences = await SharedPreferences.getInstance();
    final guest = RecommendationHistoryService(
      preferences: preferences,
      client: null,
    );
    final accountA = RecommendationHistoryService(
      preferences: preferences,
      client: null,
      accountId: 'a1111111-1111-4111-8111-111111111111',
    );
    final accountB = RecommendationHistoryService(
      preferences: preferences,
      client: null,
      accountId: 'b2222222-2222-4222-8222-222222222222',
    );

    await guest.recordShown(itemIds: const [1], occasion: 'guest', reason: '');
    await accountA.recordShown(
      itemIds: const [2],
      occasion: 'account-a',
      reason: '',
    );
    await accountB.recordShown(
      itemIds: const [3],
      occasion: 'account-b',
      reason: '',
    );

    expect(guest.entries.single.itemIds, [1]);
    expect(accountA.entries.single.itemIds, [2]);
    expect(accountB.entries.single.itemIds, [3]);
  });
}
