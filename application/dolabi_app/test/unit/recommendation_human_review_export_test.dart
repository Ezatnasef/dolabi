import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/export_recommendation_human_review.dart' as exporter;

void main() {
  test(
    'exports real engine candidates for all review scenarios with blank labels',
    () async {
      const outputPath = '../DOLABI_RECOMMENDATION_HUMAN_REVIEW.csv';
      await exporter.main(const [outputPath]);

      final lines = File(outputPath).readAsLinesSync();
      expect(lines, isNotEmpty);
      final header = _parseCsvLine(lines.first);
      final scenarioIndex = header.indexOf('scenario_id');
      final relevanceIndex = header.indexOf('human_relevance_0_3');
      expect(scenarioIndex, greaterThanOrEqualTo(0));
      expect(relevanceIndex, greaterThanOrEqualTo(0));

      final rows = lines.skip(1).map(_parseCsvLine).toList();
      expect(
        rows.map((row) => row[scenarioIndex]).toSet(),
        containsAll([
          'hot_casual_day',
          'cold_business_day',
          'moderate_strong_wind',
          'rainy_university_day',
          'indoor_wedding',
          'no_weather_data',
          'limited_wardrobe',
          'large_wardrobe',
          'laundry_heavy_wardrobe',
          'favorite_heavy_wardrobe',
          'repeated_recommendation_history',
        ]),
      );
      expect(rows.every((row) => row[relevanceIndex].isEmpty), isTrue);
    },
  );
}

List<String> _parseCsvLine(String line) {
  final fields = <String>[];
  var index = 0;
  while (index < line.length) {
    if (line[index] != '"') {
      throw FormatException('Expected a quoted CSV field at index $index.');
    }
    index++;
    final value = StringBuffer();
    var closed = false;
    while (index < line.length) {
      if (line[index] == '"' &&
          index + 1 < line.length &&
          line[index + 1] == '"') {
        value.write('"');
        index += 2;
      } else if (line[index] == '"') {
        index++;
        closed = true;
        break;
      } else {
        value.write(line[index]);
        index++;
      }
    }
    if (!closed) throw const FormatException('Unclosed quoted CSV field.');
    fields.add(value.toString());
    if (index < line.length) {
      if (line[index] != ',') {
        throw FormatException('Expected a comma at index $index.');
      }
      index++;
    }
  }
  return fields;
}
