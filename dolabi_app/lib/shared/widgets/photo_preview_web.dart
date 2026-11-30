import 'package:flutter/material.dart';

Widget buildPlatformPhotoPreview(
  String path, {
  required BoxFit fit,
  required Widget Function(BuildContext, Object, StackTrace?) errorBuilder,
}) => Image.network(path, fit: fit, errorBuilder: errorBuilder);

ImageProvider<Object>? buildPlatformPhotoProvider(String path) =>
    NetworkImage(path);
