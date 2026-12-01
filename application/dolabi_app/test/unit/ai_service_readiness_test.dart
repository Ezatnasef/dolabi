import 'package:dolabi/core/services/clothing_classifier.dart';
import 'package:dolabi/core/services/replicate_try_on_service.dart';
import 'package:dolabi/core/services/try_on_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('unconfigured classifier does not invent clothing tags', () async {
    final tags = await UnconfiguredClothingClassifier().classify('local.jpg');

    expect(tags, isNull);
  });

  test('unconfigured try-on never uploads or returns a fake result', () async {
    final service = UnconfiguredTryOnService();

    expect(service.isAvailable, isFalse);
    expect(
      await service.generatePreview(personImage: 'person.jpg', items: const []),
      isNull,
    );
  });

  test(
    'Replicate inference fails closed and never reaches a provider',
    () async {
      const service = ReplicateTryOnService();

      expect(service.isAvailable, isFalse);
      await expectLater(
        service.generatePreview(personImage: 'person.jpg', items: const []),
        throwsStateError,
      );
    },
  );
}
