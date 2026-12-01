import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as image;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../../shared/models/models.dart';
import 'clothing_classifier.dart';

TfliteClothingClassifier createPlatformTfliteClothingClassifier() =>
    _NativeTfliteClothingClassifier();

class _NativeTfliteClothingClassifier implements TfliteClothingClassifier {
  Interpreter? _interpreter;
  List<String>? _labels;

  @override
  bool get isAvailable => true;

  @override
  Future<ClothingTags?> classify(
    String imagePath, {
    Uint8List? imageBytes,
  }) async {
    try {
      final interpreter = await _loadInterpreter();
      final labels = _labels!;
      final decoded = image.decodeImage(
        imageBytes ?? await File(imagePath).readAsBytes(),
      );
      if (decoded == null) return null;
      final input = _inputTensor(interpreter, decoded);
      final outputShape = interpreter.getOutputTensor(0).shape;
      final output = _outputTensor(outputShape);
      interpreter.run(input, output);
      final prediction = _bestPrediction(_flattenTensor(output), labels);
      if (prediction == null) return null;
      final color = _dominantColor(decoded);
      return ClothingTags(
        category: _categoryForLabel(prediction.label),
        color: color.name,
        colorValue: color.value,
        seasons: _seasonsForCategory(prediction.label),
        styles: const ['casual'],
        material: '',
        confidence: prediction.confidence,
      );
    } on Object catch (error, stackTrace) {
      debugPrint('Clothing classifier unavailable: $error');
      debugPrintStack(stackTrace: stackTrace);
      return null;
    }
  }

  Future<Interpreter> _loadInterpreter() async {
    final existing = _interpreter;
    if (existing != null) return existing;
    final interpreter = await Interpreter.fromAsset(
      'assets/models/dolabi_clothing_classifier.tflite',
    );
    final labels = await rootBundle.loadString('assets/models/labels.txt');
    _interpreter = interpreter;
    _labels = labels
        .split(RegExp(r'\r?\n'))
        .map((label) => label.trim())
        .where((label) => label.isNotEmpty)
        .toList(growable: false);
    return interpreter;
  }

  List<List<List<List<double>>>> _inputTensor(
    Interpreter interpreter,
    image.Image source,
  ) {
    final input = interpreter.getInputTensor(0);
    final height = input.shape[input.shape.length - 3];
    final width = input.shape[input.shape.length - 2];
    final resized = image.copyResize(source, width: width, height: height);
    return [
      List.generate(
        height,
        (y) => List.generate(width, (x) {
          final pixel = resized.getPixel(x, y);
          return [pixel.r.toDouble(), pixel.g.toDouble(), pixel.b.toDouble()];
        }),
      ),
    ];
  }

  Object _outputTensor(List<int> shape) {
    if (shape.length == 1) return List<double>.filled(shape.first, 0);
    return List<dynamic>.generate(
      shape.first,
      (_) => _outputTensor(shape.sublist(1)),
      growable: false,
    );
  }

  List<double> _flattenTensor(Object tensor) {
    if (tensor is List<double>) return tensor;
    if (tensor is List) {
      return tensor
          .cast<Object>()
          .expand(_flattenTensor)
          .toList(growable: false);
    }
    throw StateError('Unexpected classifier output tensor value: $tensor');
  }

  _Prediction? _bestPrediction(List<double> output, List<String> labels) {
    if (output.isEmpty || labels.isEmpty) return null;
    var bestIndex = 0;
    for (var index = 1; index < output.length; index++) {
      if (output[index] > output[bestIndex]) bestIndex = index;
    }
    if (bestIndex >= labels.length) return null;
    return _Prediction(
      label: labels[bestIndex],
      confidence: output[bestIndex].clamp(0, 1),
    );
  }

  ClothingCategory _categoryForLabel(String label) {
    return switch (label.toLowerCase()) {
      'tops' ||
      't-shirt' ||
      'tshirt' ||
      'تيشيرت' ||
      'shirt' ||
      'قميص' => ClothingCategory.tops,
      'bottoms' ||
      'pants' ||
      'trousers' ||
      'بنطلون' => ClothingCategory.bottoms,
      'dresses' || 'dress' || 'فستان' => ClothingCategory.dresses,
      'outerwear' || 'jacket' || 'جاكيت' => ClothingCategory.outerwear,
      'shoes' || 'shoe' || 'حذاء' => ClothingCategory.shoes,
      'bag' || 'حقيبة' => ClothingCategory.bags,
      'accessories' ||
      'accessory' ||
      'hat' ||
      'إكسسوار' => ClothingCategory.accessories,
      _ => ClothingCategory.accessories,
    };
  }

  List<Season> _seasonsForCategory(String label) {
    return switch (_categoryForLabel(label)) {
      ClothingCategory.outerwear => const [Season.autumn, Season.winter],
      ClothingCategory.shoes ||
      ClothingCategory.bags ||
      ClothingCategory.accessories => const [
        Season.spring,
        Season.summer,
        Season.autumn,
        Season.winter,
      ],
      _ => const [Season.spring, Season.summer, Season.autumn],
    };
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
  void dispose() => _interpreter?.close();
}

class _Prediction {
  const _Prediction({required this.label, required this.confidence});

  final String label;
  final double confidence;
}

class _ColorSample {
  const _ColorSample({required this.name, required this.value});

  final String name;
  final int value;
}
