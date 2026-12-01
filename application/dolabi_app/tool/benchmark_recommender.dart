import 'dart:convert';
import 'dart:io';

import 'package:dolabi/core/services/outfit_recommender.dart';
import 'package:dolabi/shared/models/models.dart';

const _occasions = <Occasion>[
  Occasion.casual,
  Occasion.university,
  Occasion.work,
  Occasion.business,
  Occasion.wedding,
  Occasion.party,
  Occasion.sport,
  Occasion.travel,
];

const _weather = <(String, double, double)>[
  ('Clear', 31, 33),
  ('Clear', 22, 23),
  ('Clear', 12, 9),
  ('Rain', 17, 15),
];

Future<void> main(List<String> arguments) async {
  final output = arguments.isEmpty
      ? 'ml/benchmark-data/reports/dolabi-baseline-runtime.json'
      : arguments.first;
  final items = _fixtureItems();
  final recommender = RuleBasedOutfitRecommender();
  final measurements = <double>[];
  final scenarios = <Map<String, Object?>>[];

  for (final occasion in _occasions) {
    for (final weather in _weather) {
      final context = WeatherInfo(
        city: 'benchmark',
        temperature: weather.$2,
        feelsLike: weather.$3,
        condition: weather.$1,
        windSpeed: 10,
        forecast: const [],
      );
      await recommender.recommend(
        items: items,
        weather: context,
        occasion: occasion,
        stylePreferences: const [],
      );
      final stopwatch = Stopwatch()..start();
      final results = await recommender.recommend(
        items: items,
        weather: context,
        occasion: occasion,
        stylePreferences: const [],
      );
      stopwatch.stop();
      final latencyMs = stopwatch.elapsedMicroseconds / 1000;
      measurements.add(latencyMs);
      scenarios.add({
        'occasion': occasion.name,
        'weather': weather.$1,
        'feels_like_c': weather.$3,
        'latency_ms': latencyMs,
        'suggestions': results.map((outfit) => outfit.itemIds).toList(),
      });
    }
  }

  measurements.sort();
  final report = <String, Object?>{
    'model': 'Dolabi RuleBasedOutfitRecommender production implementation',
    'source': 'lib/core/services/outfit_recommender.dart',
    'dataset': 'Deterministic metadata fixture; not user wardrobe data',
    'quality_metrics': {
      'precision_at_3': null,
      'recall_at_3': null,
      'ndcg_at_3': null,
      'hit_rate_at_3': null,
      'mrr': null,
      'outfit_compatibility_accuracy': null,
      'top3_acceptance_rate': null,
      'repetition_rate': null,
      'reason':
          'Human-reviewed labels and real user feedback are not yet available.',
    },
    'runtime': {
      'scenarios': measurements.length,
      'mean_latency_ms':
          measurements.reduce((a, b) => a + b) / measurements.length,
      'p95_latency_ms': measurements[(measurements.length * 0.95).ceil() - 1],
      'model_size_bytes': 0,
      'memory_usage_bytes': null,
      'notes': 'Rule-based Dart service; timings include its fixed 450 ms async delay.',
    },
    'scenario_measurements': scenarios,
  };
  final file = File(output);
  await file.parent.create(recursive: true);
  await file.writeAsString(
    '${const JsonEncoder.withIndent('  ').convert(report)}\n',
  );
  stdout.writeln('Baseline runtime report written to ${file.path}');
}

List<ClothingItem> _fixtureItems() {
  final categories = <ClothingCategory>[
    ClothingCategory.tops,
    ClothingCategory.tops,
    ClothingCategory.tops,
    ClothingCategory.bottoms,
    ClothingCategory.bottoms,
    ClothingCategory.bottoms,
    ClothingCategory.dresses,
    ClothingCategory.dresses,
    ClothingCategory.dresses,
    ClothingCategory.shoes,
    ClothingCategory.shoes,
    ClothingCategory.shoes,
    ClothingCategory.outerwear,
    ClothingCategory.outerwear,
    ClothingCategory.accessories,
    ClothingCategory.accessories,
  ];
  return [
    for (var index = 0; index < categories.length; index++)
      ClothingItem(
        id: index + 1,
        name: 'fixture-${index + 1}',
        category: categories[index],
        color: 'unknown',
        colorValue: 0,
        seasons: const [],
        styles: const [],
        material: 'unknown',
        createdAt: DateTime.utc(2026, 1, 1),
      ),
  ];
}
