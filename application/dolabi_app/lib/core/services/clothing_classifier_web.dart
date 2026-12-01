import 'dart:typed_data';

import 'package:image/image.dart' as image;

import '../../shared/models/models.dart';
import 'clothing_classifier.dart';
import 'clothing_color_estimator.dart';

TfliteClothingClassifier createPlatformTfliteClothingClassifier() =>
    _WebTfliteClothingClassifier();

class _WebTfliteClothingClassifier implements TfliteClothingClassifier {
  @override
  bool get isAvailable => true;

  @override
  Future<ClothingTags?> classify(
    String imagePath, {
    Uint8List? imageBytes,
  }) async {
    if (imageBytes == null) return null;
    final decoded = image.decodeImage(imageBytes);
    if (decoded == null) return null;
    final category = decoded.height > decoded.width * 1.35
        ? ClothingCategory.dresses
        : decoded.width > decoded.height * 1.25
        ? ClothingCategory.bottoms
        : ClothingCategory.tops;
    final color = estimateClothingColor(decoded);
    return ClothingTags(
      category: category,
      color: color.name,
      colorValue: color.value,
      seasons: category == ClothingCategory.dresses
          ? const [Season.spring, Season.summer, Season.autumn]
          : const [Season.spring, Season.summer, Season.autumn],
      styles: const ['casual'],
      material: '',
      confidence: 0.66,
    );
  }

  @override
  void dispose() {}
}
