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

class ClothingPostprocessor {
  const ClothingPostprocessor();

  String? resolveBottomDressAmbiguity({
    required List<String> labels,
    required List<double> probabilities,
  }) {
    if (labels.isEmpty ||
        labels.length != probabilities.length ||
        probabilities.any((probability) => !probability.isFinite)) {
      return null;
    }
    final ranked = List.generate(probabilities.length, (index) => index)
      ..sort(
        (left, right) => probabilities[right].compareTo(probabilities[left]),
      );
    if (ranked.length < 2) return null;
    final first = labels[ranked[0]].toLowerCase();
    final second = labels[ranked[1]].toLowerCase();
    const bottomLabels = {'bottoms', 'pants', 'trousers', 'بنطلون'};
    const dressLabels = {'dresses', 'dress', 'فستان'};
    final ambiguous =
        (bottomLabels.contains(first) && dressLabels.contains(second)) ||
        (dressLabels.contains(first) && bottomLabels.contains(second));
    final margin =
        (probabilities[ranked[0]] - probabilities[ranked[1]]).abs();
    return ambiguous && margin < 0.12 ? null : labels[ranked[0]];
  }
}

int opaqueArgbFromRgb(int rgb) => 0xff000000 | (rgb & 0x00ffffff);
