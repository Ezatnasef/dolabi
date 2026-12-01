import 'package:dolabi/core/services/clothing_classifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sampled RGB colors are converted to opaque ARGB', () {
    expect(opaqueArgbFromRgb(0x00c4d6da), 0xffc4d6da);
  });
}
