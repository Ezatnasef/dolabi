import 'dart:typed_data';

import '../../shared/models/models.dart';
import 'clothing_classifier_io.dart'
    if (dart.library.html) 'clothing_classifier_web.dart';

abstract interface class ClothingClassifier {
  bool get isAvailable;

  Future<ClothingTags?> classify(String imagePath, {Uint8List? imageBytes});
}

abstract interface class TfliteClothingClassifier implements ClothingClassifier {
  void dispose();
}

class UnconfiguredClothingClassifier implements ClothingClassifier {
  @override
  bool get isAvailable => false;

  @override
  Future<ClothingTags?> classify(String imagePath, {Uint8List? imageBytes}) async =>
      null;
}

TfliteClothingClassifier createTfliteClothingClassifier() =>
    createPlatformTfliteClothingClassifier();

const minConfidenceForAutomaticTags = 0.65;

int opaqueArgbFromRgb(int rgb) => 0xff000000 | (rgb & 0x00ffffff);
