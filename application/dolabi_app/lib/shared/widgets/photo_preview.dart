import 'package:flutter/material.dart';

import 'photo_preview_io.dart'
    if (dart.library.html) 'photo_preview_web.dart';

Widget buildPhotoPreview(
  String path, {
  required BoxFit fit,
  required Widget Function(BuildContext, Object, StackTrace?) errorBuilder,
}) => buildPlatformPhotoPreview(
  path,
  fit: fit,
  errorBuilder: errorBuilder,
);

ImageProvider<Object>? buildPhotoProvider(String path) =>
    buildPlatformPhotoProvider(path);
