import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/app_vault.dart';
import 'builtin_models.dart';

/// Pure-Dart port of `WecimaRepository` (Movies & Series strictly separated)
/// used for General TV (List 4) VOD catalog.
class WecimaService {
  WecimaService._();

  static const String _ua = 'okhttp/4.12.0';
  static const String _sig = '0de08ec6cd0526dcc699041ed8e6dfb3';
  static const String _chk = 'cebe2159';
  static const String _deviceId = '3b29c9ef4e872d8a';
  static const String _deviceName = 'Samsung SM-S901B';

  static List<(String, String)>? _rawCatsCache;
  static DateTime? _rawCatsAt;

  static String get _baseUrl => AppVault.get('WECIMA_API_URL');

  static Future<String?> _get(String url) async {
    final res = await http.get(
      Uri.parse(url),
      headers: {
        'User-Agent': _ua,
        'X-App-Key': AppVault.get('WECIMA_APP_KEY'),
        'X-App-Sig': _sig,
        'X-App-Chk': _chk,
        'X-Device-ID': _deviceId,
        'X-Device-Name': _deviceName,
      },
    ).timeout(const Duration(seconds: 20));
    if (res.statusCode < 200 || res.statusCode >= 300) return null;
    return utf8.decode(res.bodyBytes);
  }

  static Future<List<(String, String)>> _fetchCats() async {
    if (_rawCatsCache != null &&
        _rawCatsAt != null &&
        DateTime.now().difference(_rawCatsAt!).inMinutes < 10) {
      return _rawCatsCache!;
    }
    try {
      final raw = await _get('$_baseUrl?action=categories');
      if (raw == null || raw.isEmpty) return [];
      final arr = jsonDecode(raw);
      final out = <(String, String)>[];
      if (arr is List) {
        for (final o in arr) {
          if (o is! Map) continue;
          final slug = (o['slug'] ?? '').toString().trim();
          final name = (o['name'] ?? '').toString().trim();
          if (slug.isNotEmpty && name.isNotEmpty) out.add((slug, name));
        }
      }
      if (out.isNotEmpty) {
        _rawCatsCache = out;
        _rawCatsAt = DateTime.now();
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  static bool _isSeriesCat(String name) =>
      name.contains('مسلسلات') || name.contains('رمضان') || name.contains('برامج');

  static Future<List<(String, String)>> getMovieCategories() async {
    final cats = (await _fetchCats()).where((e) => !_isSeriesCat(e.$2)).toList();
    return [('all', 'الكل'), ...cats];
  }

  static Future<List<(String, String)>> getSeriesCategories() async {
    final cats = (await _fetchCats()).where((e) => _isSeriesCat(e.$2)).toList();
    return [('all', 'الكل'), ...cats];
  }

  static String _postsUrl(String? slug, String type, int page) {
    if (slug == null || slug.isEmpty || slug == 'all') {
      return '$_baseUrl?action=posts&page=$page&per_page=20&type=$type';
    }
    final safe = slug.contains('%') ? slug : Uri.encodeQueryComponent(slug);
    return '$_baseUrl?action=posts&page=$page&per_page=20&category=$safe';
  }

  static Future<List<BuiltinVodItem>> loadItems({
    required bool isSeries,
    String? categorySlug,
    int page = 1,
  }) async {
    final raw = await _get(_postsUrl(categorySlug, isSeries ? 'series' : 'movies', page));
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    final arr = decoded is List
        ? decoded
        : (decoded is Map && decoded['posts'] is List ? decoded['posts'] as List : []);
    final out = <BuiltinVodItem>[];
    final seen = <String>{};

    for (final p in arr) {
      if (p is! Map) continue;
      final meta = p['meta'] is Map ? p['meta'] as Map : const {};
      final id = isSeries
          ? (p['series_slug'] ?? p['season_slug'] ?? p['slug'] ?? p['id'] ?? '').toString().trim()
          : (p['realid'] ?? p['id'] ?? '').toString().trim();
      final name = isSeries
          ? (p['series_name'] ?? p['title'] ?? '').toString().trim()
          : (p['title'] ?? '').toString().trim();
      if (id.isEmpty || name.isEmpty || !seen.add(id)) continue;
      out.add(BuiltinVodItem(
        id: id,
        name: name,
        poster: (p['thumbnail'] ?? '').toString().trim(),
        rating: (meta['imdbRating'] ?? '').toString().trim(),
        plot: (meta['story'] ?? '').toString().trim(),
        isSeries: isSeries,
        source: 'wecima',
      ));
    }
    return out;
  }

  static Future<List<BuiltinVodEpisode>> getSeriesEpisodes(String seriesSlug) async {
    final enc = Uri.encodeQueryComponent(seriesSlug);
    final raw = await _get('$_baseUrl?action=posts&season_slug=$enc&page=1&per_page=100');
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    final arr = decoded is List
        ? decoded
        : (decoded is Map && decoded['posts'] is List ? decoded['posts'] as List : []);
    final out = <BuiltinVodEpisode>[];
    for (var i = 0; i < arr.length; i++) {
      final p = arr[i];
      if (p is! Map) continue;
      final meta = p['meta'] is Map ? p['meta'] as Map : const {};
      final epId = (p['realid'] ?? p['id'] ?? '').toString().trim();
      if (epId.isEmpty) continue;
      final numInt = int.tryParse((meta['number'] ?? '${i + 1}').toString()) ?? (i + 1);
      out.add(BuiltinVodEpisode(
        id: epId,
        title: (p['title'] ?? 'الحلقة $numInt').toString().trim(),
        seasonNum: 1,
        episodeNum: numInt,
        poster: (p['thumbnail'] ?? '').toString().trim(),
      ));
    }
    out.sort((a, b) => a.episodeNum.compareTo(b.episodeNum));
    return out;
  }

  static Future<(String, Map<String, String>)?> resolveStream(String realId) async {
    try {
      final raw = await _get('$_baseUrl?action=stream&realid=$realId');
      if (raw == null || raw.isEmpty) return null;
      final obj = jsonDecode(raw);
      if (obj is! Map) return null;
      final url = (obj['url'] ?? '').toString().trim();
      if (!url.startsWith('http')) return null;
      final ua = (obj['user_agent'] ?? '').toString().trim();
      return (url, {if (ua.isNotEmpty) 'User-Agent': ua});
    } catch (_) {
      return null;
    }
  }
}
