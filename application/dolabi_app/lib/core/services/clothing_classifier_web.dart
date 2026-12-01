import 'dart:typed_data';

import 'package:image/image.dart' as image;

import '../../shared/models/models.dart';
import 'clothing_classifier.dart';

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
    final color = _dominantColor(decoded);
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

  _ColorSample _dominantColor(image.Image source) {
    var red = 0;
    var green = 0;
    var blue = 0;
    var count = 0;
    for (var y = 0; y < source.height; y += 8) {
      for (var x = 0; x < source.width; x += 8) {
        final pixel = source.getPixel(x, y);
        red += pixel.r.toInt();
        green += pixel.g.toInt();
        blue += pixel.b.toInt();
        count++;
      }
    }
    final r = red ~/ count;
    final g = green ~/ count;
    final b = blue ~/ count;
    final name = r > 210 && g > 210 && b > 210
        ? 'White'
        : r < 65 && g < 65 && b < 65
        ? 'Black'
        : g > r * 1.12 && g > b * 1.05
        ? 'Sage'
        : b > r * 1.15
        ? 'Blue'
        : r > b * 1.2
        ? 'Rose'
        : 'Camel';
    return _ColorSample(
      name: name,
      value: opaqueArgbFromRgb((r << 16) | (g << 8) | b),
    );
  }

  @override
  void dispose() {}
}

class _ColorSample {
  const _ColorSample({required this.name, required this.value});

  final String name;
  final int value;
}
