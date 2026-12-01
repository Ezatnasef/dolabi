import 'dart:convert';

import 'package:dolabi/core/services/weather_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('loads current weather and a five-day forecast for the city', () async {
    final service = OpenMeteoWeatherService(
      client: MockClient((request) async {
        if (request.url.host == 'geocoding-api.open-meteo.com') {
          expect(request.url.queryParameters['name'], 'Cairo');
          return _jsonResponse({
            'results': [
              {'latitude': 30.04, 'longitude': 31.24},
            ],
          });
        }
        expect(request.url.host, 'api.open-meteo.com');
        expect(request.url.queryParameters['latitude'], '30.04');
        return _jsonResponse({
          'current': {
            'temperature_2m': 28.5,
            'apparent_temperature': 30.0,
            'weather_code': 61,
            'wind_speed_10m': 12.0,
          },
          'daily': {
            'time': ['2026-11-01', '2026-11-02'],
            'temperature_2m_max': [29.0, 27.0],
            'weather_code': [61, 2],
          },
        });
      }),
    );
    addTearDown(service.close);

    final weather = await service.getWeather(' Cairo ');

    expect(weather.city, 'Cairo');
    expect(weather.temperature, 28.5);
    expect(weather.feelsLike, 30);
    expect(weather.condition, 'Rain');
    expect(weather.windSpeed, 12);
    expect(weather.forecast, hasLength(2));
    expect(weather.forecast.first.condition, 'Rain');
    expect(weather.forecast.last.condition, 'Partly cloudy');
  });

  test('reports when the city cannot be found', () async {
    final service = OpenMeteoWeatherService(
      client: MockClient((_) async => _jsonResponse({'results': []})),
    );
    addTearDown(service.close);

    await expectLater(
      service.getWeather('Nowhere'),
      throwsA(isA<WeatherServiceException>()),
    );
  });

  test('rejects incomplete weather responses', () async {
    final service = _serviceWithCurrent({
      'temperature_2m': 20,
      'weather_code': 2,
      'wind_speed_10m': 8,
    });
    addTearDown(service.close);

    await expectLater(
      service.getWeather('Cairo'),
      throwsA(isA<WeatherServiceException>()),
    );
  });

  test('rejects negative wind speeds and fractional weather codes', () async {
    for (final current in [
      {
        'temperature_2m': 20,
        'apparent_temperature': 20,
        'weather_code': 2,
        'wind_speed_10m': -1,
      },
      {
        'temperature_2m': 20,
        'apparent_temperature': 20,
        'weather_code': 2.5,
        'wind_speed_10m': 8,
      },
    ]) {
      final service = _serviceWithCurrent(current);
      addTearDown(service.close);

      await expectLater(
        service.getWeather('Cairo'),
        throwsA(isA<WeatherServiceException>()),
      );
    }
  });
}

http.Response _jsonResponse(Map<String, Object?> body) =>
    http.Response(jsonEncode(body), 200);

OpenMeteoWeatherService _serviceWithCurrent(Map<String, Object?> current) =>
    OpenMeteoWeatherService(
      client: MockClient((request) async {
        if (request.url.host == 'geocoding-api.open-meteo.com') {
          return _jsonResponse({
            'results': [
              {'latitude': 30.04, 'longitude': 31.24},
            ],
          });
        }
        return _jsonResponse({
          'current': current,
          'daily': {
            'time': ['2026-11-01'],
            'temperature_2m_max': [24],
            'weather_code': [2],
          },
        });
      }),
    );
