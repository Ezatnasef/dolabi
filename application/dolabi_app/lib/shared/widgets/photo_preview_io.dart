import 'dart:io';

import 'package:flutter/material.dart';

Widget buildPlatformPhotoPreview(
  String path, {
  required BoxFit fit,
  required Widget Function(BuildContext, Object, StackTrace?) errorBuilder,
}) => path.startsWith('http://') || path.startsWith('https://')
    ? Image.network(path, fit: fit, errorBuilder: errorBuilder)
    : File(path).existsSync()
    ? Image.file(File(path), fit: fit, errorBuilder: errorBuilder)
    : Builder(
        builder: (context) => errorBuilder(
          context,
          StateError('Photo file does not exist'),
          StackTrace.current,
        ),
      );

ImageProvider<Object>? buildPlatformPhotoProvider(String path) =>
    path.startsWith('http://') || path.startsWith('https://')
    ? NetworkImage(path)
    : File(path).existsSync()
    ? FileImage(File(path))
    : null;
