import 'dart:convert';
import 'package:http/http.dart' as http;
import 'builtin_models.dart';

/// Pure-Dart port of `ShoffreeRepository` (Movies & Series) used on Lists 1 & 3.
class ShoffreeService {
  ShoffreeService._();

  static const String _baseUrl = 'https://shoffree.cc';
  static const String _streemKey = 'b3ad5e429ee8fc4f4d0654dbd214e851';
  static const String _webUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36';

  static const List<(String, String)> movieCategories = [
    ('all', 'الكل'),
    ('arabic', 'الأفلام العربية'),
    ('english', 'الأفلام الأجنبية'),
    ('turkish', 'الأفلام التركية'),
    ('indian', 'الأفلام الهندية'),
    ('korean', 'الأفلام الكورية'),
    ('anime', 'أفلام الأنمي'),
    ('action', 'اكشن'),
    ('drama', 'دراما'),
    ('comedy', 'كوميديا'),
    ('horror', 'رعب'),
    ('thriller', 'اثارة'),
    ('romance', 'رومنسي'),
    ('sci-fi', 'خيال علمي'),
  ];

  static const List<(String, String)> seriesCategories = [
    ('all', 'الكل'),
    ('arabic', 'المسلسلات العربية'),
    ('english', 'المسلسلات الأجنبية'),
    ('turkish', 'المسلسلات التركية'),
    ('indian', 'المسلسلات الهندية'),
    ('korean', 'المسلسلات الكورية'),
    ('action', 'اكشن'),
    ('drama', 'دراما'),
    ('comedy', 'كوميديا'),
    ('horror', 'رعب'),
  ];

  static Future<String?> _get(String url, {String referer = _baseUrl}) async {
    final res = await http.get(
      Uri.parse(url),
      headers: {
        'User-Agent': _webUa,
        'Referer': referer,
        'Accept-Language': 'ar,en;q=0.9',
      },
    ).timeout(const Duration(seconds: 20));
    if (res.statusCode < 200 || res.statusCode >= 300) return null;
    return utf8.decode(res.bodyBytes);
  }

  static Future<String?> _postSources(
    String url,
    String referer,
    int serverNum,
  ) async {
    final res = await http.post(
      Uri.parse(url),
      headers: {
        'User-Agent': _webUa,
        'Referer': referer,
        'X-Requested-With': 'XMLHttpRequest',
      },
      body: {
        'key': _streemKey,
        'server': serverNum.toString(),
      },
    ).timeout(const Duration(seconds: 15));
    if (res.statusCode < 200 || res.statusCode >= 300) return null;
    return utf8.decode(res.bodyBytes);
  }

  static String _decodeEntities(String s) => s
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#039;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');

  static Future<List<BuiltinVodItem>> loadItems({
    required bool isSeries,
    String? categorySlug,
    int page = 1,
  }) async {
    final section = isSeries ? 'series' : 'movies';
    final slug = (categorySlug == null || categorySlug.isEmpty || categorySlug == 'all')
        ? ''
        : '/$categorySlug';
    final url = page <= 1 ? '$_baseUrl/$section$slug' : '$_baseUrl/$section$slug/page/$page';
    final html = await _get(url);
    if (html == null || html.isEmpty) return [];
    return _parseCards(html, isSeries: isSeries);
  }

  static List<BuiltinVodItem> _parseCards(String html, {required bool isSeries}) {
    final segment = isSeries ? 'serie' : 'movie';
    final anchorRx = RegExp(
      r'''<a[^>]+href=["'](https://shoffree\.cc/''' + segment + r'''/[^"'#?]+)["'][^>]*>(.*?)</a>''',
      caseSensitive: false,
      dotAll: true,
    );
    final dataSrcRx = RegExp(r'''data-src=["']([^"']+)["']''', caseSensitive: false);
    final srcRx = RegExp(r'''src=["'](https?://[^"']+)["']''', caseSensitive: false);
    final altRx = RegExp(r'''alt=["']([^"']+)["']''', caseSensitive: false);
    final yearRx = RegExp(r'\((\d{4})\)');

    final seen = <String>{};
    final out = <BuiltinVodItem>[];
    for (final m in anchorRx.allMatches(html)) {
      final fullUrl = (m.group(1) ?? '').trim();
      if (fullUrl.isEmpty || !seen.add(fullUrl)) continue;
      final inner = m.group(2) ?? '';
      final poster = dataSrcRx.firstMatch(inner)?.group(1)?.trim() ??
          srcRx.firstMatch(inner)?.group(1)?.trim() ??
          '';
      var title = altRx.firstMatch(inner)?.group(1)?.trim() ??
          fullUrl.split('/').last;
      title = _decodeEntities(title)
          .replaceFirst('مشاهدة وتحميل فيلم ', '')
          .replaceFirst('مشاهدة وتحميل مسلسل ', '')
          .trim();
      final year = yearRx.firstMatch(title)?.group(1) ?? '';
      out.add(BuiltinVodItem(
        id: fullUrl,
        name: title,
        poster: poster,
        year: year,
        rating: '7.5',
        isSeries: isSeries,
        source: 'shoffree',
      ));
    }
    return out;
  }

  static Future<List<BuiltinVodEpisode>> getSeriesEpisodes(String seriesUrl) async {
    final html = await _get(seriesUrl);
    if (html == null || html.isEmpty) return [];
    final epRx = RegExp(
      r'''<a[^>]+href=["'](https://shoffree\.cc/watch/[^"'#?]+)["'][^>]*>(.*?)</a>''',
      caseSensitive: false,
      dotAll: true,
    );
    final seen = <String>{};
    final out = <BuiltinVodEpisode>[];
    var idx = 1;
    for (final m in epRx.allMatches(html)) {
      final url = (m.group(1) ?? '').trim();
      if (url.isEmpty || !seen.add(url)) continue;
      final rawText = (m.group(2) ?? '').replaceAll(RegExp(r'<[^>]+>'), ' ').trim();
      final numMatch = RegExp(r'(\d+)').firstMatch(rawText);
      final epNum = int.tryParse(numMatch?.group(1) ?? '$idx') ?? idx;
      out.add(BuiltinVodEpisode(
        id: url,
        title: rawText.isEmpty ? 'الحلقة $epNum' : _decodeEntities(rawText),
        seasonNum: 1,
        episodeNum: epNum,
      ));
      idx++;
    }
    out.sort((a, b) => a.episodeNum.compareTo(b.episodeNum));
    return out;
  }

  static Future<(String, Map<String, String>)?> resolveStream(String targetUrlOrId) async {
    try {
      String? sourcesUrl;
      String? refererUrl;
      final trimmed = targetUrlOrId.trim();

      if (trimmed.startsWith('movie/') || trimmed.startsWith('serie/')) {
        sourcesUrl = '$_baseUrl/streem/sources/$trimmed';
        refererUrl = '$_baseUrl/streem/watch/$trimmed';
      } else {
        final html = await _get(trimmed);
        if (html == null) return null;
        final streemMatch = RegExp(
          r'https://shoffree\.cc/streem/watch/(serie/\d+/\d+|movie/\d+)',
          caseSensitive: false,
        ).firstMatch(html);
        final dlMatch = RegExp(
          r'https://shoffree\.cc/download/(serie/\d+/\d+|movie/\d+)',
          caseSensitive: false,
        ).firstMatch(html);
        final path = streemMatch?.group(1) ?? dlMatch?.group(1);
        if (path != null) {
          sourcesUrl = '$_baseUrl/streem/sources/$path';
          refererUrl = '$_baseUrl/streem/watch/$path';
        }
      }

      if (sourcesUrl == null || refererUrl == null) return null;

      for (var srv = 1; srv <= 4; srv++) {
        final raw = await _postSources(sourcesUrl, refererUrl, srv);
        if (raw == null || raw.isEmpty) continue;
        final decoded = jsonDecode(raw);
        final list = decoded is List
            ? decoded
            : (decoded is Map && decoded['sources'] is List
                ? decoded['sources'] as List
                : (decoded is Map && decoded['data'] is List
                    ? decoded['data'] as List
                    : []));
        String? bestUrl;
        for (final item in list) {
          if (item is! Map) continue;
          final u = (item['url'] ?? item['file'] ?? item['src'] ?? '').toString().trim();
          if (u.startsWith('http')) {
            bestUrl = u;
            if ((item['type'] ?? '').toString().toLowerCase() == 'mp4' ||
                u.toLowerCase().contains('.m3u8')) {
              break;
            }
          }
        }
        if (bestUrl != null) {
          return (bestUrl, {'User-Agent': _webUa, 'Referer': refererUrl});
        }
      }
    } catch (_) {}
    return null;
  }
}
