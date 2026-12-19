import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/models.dart';

class WeatherService {
  WeatherService._();

  static WeatherInfo _cached = const WeatherInfo(
    city: 'الحلة',
    currentTemp: '28°C',
    tomorrowTemp: '29°C',
    isSunny: true,
  );

  static WeatherInfo get cached => _cached;

  /// Uses HTTPS endpoints so it works smoothly under iOS App Transport Security.
  static Future<WeatherInfo> fetchLiveWeather() async {
    try {
      var city = 'الحلة';
      var lat = 32.4637;
      var lon = 44.4306;

      try {
        final geoRes = await http
            .get(Uri.parse('https://ipwho.is/'))
            .timeout(const Duration(seconds: 5));
        if (geoRes.statusCode == 200) {
          final geo = jsonDecode(geoRes.body);
          if (geo is Map<String, dynamic> && geo['success'] == true) {
            final c = (geo['city'] ?? '').toString().trim();
            if (c.isNotEmpty) city = c;
            lat = (geo['latitude'] as num?)?.toDouble() ?? lat;
            lon = (geo['longitude'] as num?)?.toDouble() ?? lon;
          }
        }
      } catch (_) {}

      final wUrl =
          'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current=temperature_2m,weather_code&daily=temperature_2m_max&timezone=auto';
      final wRes = await http
          .get(Uri.parse(wUrl))
          .timeout(const Duration(seconds: 6));

      if (wRes.statusCode == 200) {
        final json = jsonDecode(wRes.body);
        final current = json['current'];
        final daily = json['daily'];
        if (current is Map<String, dynamic>) {
          final temp = (current['temperature_2m'] as num?)?.round() ?? 28;
          final code = (current['weather_code'] as num?)?.toInt() ?? 0;
          var tom = temp + 1;
          if (daily is Map && daily['temperature_2m_max'] is List) {
            final arr = daily['temperature_2m_max'] as List;
            if (arr.length > 1 && arr[1] is num) {
              tom = (arr[1] as num).round();
            }
          }
          _cached = WeatherInfo(
            city: city,
            currentTemp: '$temp°C',
            tomorrowTemp: '$tom°C',
            isSunny: code <= 2,
          );
        }
      }
    } catch (_) {}
    return _cached;
  }
}
