import 'package:dolabi/shared/widgets/photo_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses a network image provider for a remote photo URL', () {
    const url = 'https://example.test/try-on-result.png';
    final preview = buildPhotoPreview(
      url,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    );

    expect(preview, isA<Image>());
    final image = preview as Image;
    expect(image.image, isA<NetworkImage>());
    expect((image.image as NetworkImage).url, url);
  });
}
