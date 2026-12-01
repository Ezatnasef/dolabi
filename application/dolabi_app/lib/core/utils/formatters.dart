import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../../shared/models/models.dart';

String formatTemperature(double value, TemperatureUnit unit) {
  final temperature = unit == TemperatureUnit.celsius
      ? value.round()
      : (value * 9 / 5 + 32).round();
  return '$temperature°';
}

String weatherConditionLabel(AppLocalizations strings, String condition) =>
    switch (condition.toLowerCase()) {
      final value when value.contains('rain') => strings.rainy,
      final value when value.contains('drizzle') => strings.drizzle,
      final value when value.contains('snow') => strings.snowy,
      final value when value.contains('storm') => strings.thunderstorm,
      final value when value.contains('fog') => strings.foggy,
      final value when value.contains('sun') => strings.sunny,
      final value when value.contains('cloud') => strings.cloudy,
      final value when value.contains('breez') || value.contains('wind') =>
        strings.breezy,
      _ => condition,
    };

IconData weatherIcon(String condition) {
  final value = condition.toLowerCase();
  if (value.contains('rain') || value.contains('drizzle')) {
    return Icons.umbrella_outlined;
  }
  if (value.contains('snow')) return Icons.ac_unit_rounded;
  if (value.contains('storm')) return Icons.thunderstorm_outlined;
  if (value.contains('fog')) return Icons.foggy;
  if (value.contains('cloud')) return Icons.cloud_outlined;
  return Icons.wb_sunny_outlined;
}
