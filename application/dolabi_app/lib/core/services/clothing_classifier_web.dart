import 'dart:typed_data';

import '../../shared/models/models.dart';
import 'clothing_classifier.dart';

TfliteClothingClassifier createPlatformTfliteClothingClassifier() =>
    _UnavailableWebTfliteClassifier();

class _UnavailableWebTfliteClassifier implements TfliteClothingClassifier {
  @override
  bool get isAvailable => false;

  @override
  Future<ClothingTags?> classify(
    String imagePath, {
    Uint8List? imageBytes,
  }) async => null;

  @override
  void dispose() {}
}
