import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as image;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../../shared/models/models.dart';
import 'clothing_classifier.dart';
import 'clothing_color_estimator.dart';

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
      final color = estimateClothingColor(decoded);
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
    if (output.isEmpty || output.length != labels.length) return null;
    const postprocessor = ClothingPostprocessor();
    final resolved = postprocessor.resolveBottomDressAmbiguity(
      labels: labels,
      probabilities: output,
    );
    if (resolved == null) return null;
    final bestIndex = labels.indexOf(resolved);
    if (bestIndex < 0) return null;
    return _Prediction(
      label: resolved,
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

  @override
  void dispose() => _interpreter?.close();
}

class _Prediction {
  const _Prediction({required this.label, required this.confidence});

  final String label;
  final double confidence;
}
