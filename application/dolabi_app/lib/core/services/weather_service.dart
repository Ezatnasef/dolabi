import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../shared/models/models.dart';

abstract interface class WeatherService {
  Future<WeatherInfo> getWeather(String city);
}

class WeatherServiceException implements Exception {
  const WeatherServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class OpenMeteoWeatherService implements WeatherService {
  OpenMeteoWeatherService({http.Client? client})
    : _client = client ?? http.Client();

  static const _timeout = Duration(seconds: 15);
  final http.Client _client;

  void close() => _client.close();

  @override
  Future<WeatherInfo> getWeather(String city) async {
    final query = city.trim();
    if (query.isEmpty) {
      throw const WeatherServiceException(
        'Add a city in your profile to load local weather.',
      );
    }

    final location = await _fetchJson(
      Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': query,
        'count': '1',
        'language': 'en',
        'format': 'json',
      }),
    );
    final locations = location['results'];
    if (locations != null && locations is! List<Object?>) {
      throw const WeatherServiceException(
        'Weather service returned an invalid response.',
      );
    }
    final results = locations as List<Object?>? ?? const [];
    if (results.isEmpty) {
      throw WeatherServiceException('No weather location found for "$query".');
    }
    final place = _requiredMap(results.first);
    final latitude = _requiredNumber(place, 'latitude');
    final longitude = _requiredNumber(place, 'longitude');
    if (latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw const WeatherServiceException(
        'Weather service returned an invalid response.',
      );
    }

    final forecast = await _fetchJson(
      Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
        'current':
            'temperature_2m,apparent_temperature,weather_code,wind_speed_10m',
        'daily': 'weather_code,temperature_2m_max',
        'forecast_days': '5',
        'temperature_unit': 'celsius',
        'wind_speed_unit': 'kmh',
        'timezone': 'auto',
      }),
    );
    final current = _requiredMap(forecast['current']);
    final daily = _requiredMap(forecast['daily']);
    final dates = _requiredList(daily['time']);
    final temperatures = _requiredList(daily['temperature_2m_max']);
    final codes = _requiredList(daily['weather_code']);
    if (dates.isEmpty ||
        dates.length != temperatures.length ||
        dates.length != codes.length) {
      throw const WeatherServiceException(
        'Weather service returned an invalid response.',
      );
    }
    final days = <ForecastDay>[];
    for (var index = 0; index < dates.length; index++) {
      final date = dates[index];
      if (date is! String) {
        throw const WeatherServiceException(
          'Weather service returned an invalid response.',
        );
      }
      DateTime parsedDate;
      try {
        parsedDate = DateTime.parse(date);
      } on FormatException {
        throw const WeatherServiceException(
          'Weather service returned an invalid response.',
        );
      }
      days.add(
        ForecastDay(
          date: parsedDate,
          temperature: _requiredListNumber(temperatures[index]),
            condition: _condition(_requiredInteger(codes[index])),
        ),
      );
    }
    if (days.isEmpty) {
      throw const WeatherServiceException(
        'The weather service returned an empty forecast.',
      );
    }

    final windSpeed = _requiredNumber(current, 'wind_speed_10m');
    if (windSpeed < 0) {
      throw const WeatherServiceException(
        'Weather service returned an invalid response.',
      );
    }

    return WeatherInfo(
      city: query,
      temperature: _requiredNumber(current, 'temperature_2m'),
      feelsLike: _requiredNumber(current, 'apparent_temperature'),
      condition: _condition(_requiredInteger(current['weather_code'])),
      windSpeed: windSpeed,
      forecast: days,
    );
  }

  static Map<String, Object?> _requiredMap(Object? value) {
    if (value is Map<String, Object?>) return value;
    throw const WeatherServiceException(
      'Weather service returned an invalid response.',
    );
  }

  static List<Object?> _requiredList(Object? value) {
    if (value is List<Object?>) return value;
    throw const WeatherServiceException(
      'Weather service returned an invalid response.',
    );
  }

  static double _requiredNumber(Map<String, Object?> source, String key) =>
      _requiredListNumber(source[key]);

  static int _requiredInteger(Object? value) {
    final number = _requiredListNumber(value);
    if (number != number.roundToDouble()) {
      throw const WeatherServiceException(
        'Weather service returned an invalid response.',
      );
    }
    return number.toInt();
  }

  static double _requiredListNumber(Object? value) {
    if (value is num && value.isFinite) return value.toDouble();
    throw const WeatherServiceException(
      'Weather service returned an invalid response.',
    );
  }

  Future<Map<String, Object?>> _fetchJson(Uri uri) async {
    try {
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        throw WeatherServiceException(
          'Weather service request failed (${response.statusCode}).',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, Object?>) {
        throw const WeatherServiceException(
          'Weather service returned an invalid response.',
        );
      }
      return decoded;
    } on TimeoutException {
      throw const WeatherServiceException(
        'Weather service timed out. Check your internet connection.',
      );
    } on FormatException {
      throw const WeatherServiceException(
        'Weather service returned an invalid response.',
      );
    }
  }

  static String _condition(int code) => switch (code) {
    0 => 'Sunny',
    1 => 'Mainly sunny',
    2 => 'Partly cloudy',
    3 => 'Cloudy',
    45 || 48 => 'Foggy',
    51 || 53 || 55 || 56 || 57 => 'Drizzle',
    61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => 'Rain',
    71 || 73 || 75 || 77 || 85 || 86 => 'Snow',
    95 || 96 || 99 => 'Thunderstorm',
    _ => 'Cloudy',
  };
}
