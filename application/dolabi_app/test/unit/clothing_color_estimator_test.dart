import 'dart:io';

import 'package:dolabi/core/services/clothing_color_estimator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  test('estimates garment color without bright neutral background bias', () {
    final source = image.Image(width: 400, height: 600);
    image.fill(source, color: image.ColorRgb8(244, 239, 223));
    for (var y = 55; y < 545; y++) {
      for (var x = 105; x < 295; x++) {
        source.setPixelRgb(x, y, 24, 28, 62);
      }
    }

    final estimate = estimateClothingColor(source);

    expect(estimate.name, 'Blue');
    expect((estimate.value >> 16) & 0xff, lessThan(80));
    expect(estimate.value & 0xff, greaterThan(40));
  });

  test('falls back to white when the crop contains only white pixels', () {
    final source = image.Image(width: 80, height: 120);
    image.fill(source, color: image.ColorRgb8(255, 255, 255));

    expect(estimateClothingColor(source).name, 'White');
  });

  test('estimates the dark blue dress in a real classification sample', () {
    final bytes = File(
      '../../ai/datasets/classification/splits/train/dress/'
      '009b3c31-fb62-45c0-be9a-37a5c238cb88.jpg',
    ).readAsBytesSync();
    final source = image.decodeImage(bytes)!;

    expect(estimateClothingColor(source).name, 'Blue');
  });
}
