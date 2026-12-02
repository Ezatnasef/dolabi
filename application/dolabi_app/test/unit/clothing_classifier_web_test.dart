import 'dart:typed_data';

import 'package:dolabi/core/services/clothing_classifier_web.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('web platform reports classification as unavailable', () async {
    final classifier = createPlatformTfliteClothingClassifier();
    addTearDown(classifier.dispose);

    expect(classifier.isAvailable, isFalse);
    expect(
      await classifier.classify(
        'unused',
        imageBytes: Uint8List.fromList([0, 1, 2]),
      ),
      isNull,
    );
  });
}
