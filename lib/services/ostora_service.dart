import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../core/app_vault.dart';
import '../core/crypto_utils.dart';
import 'builtin_models.dart';

/// Pure-Dart port of Ostora API v6.2 (`OstoraCrypto` + `OstoraRepository`), powering List 3.
class OstoraService {
  OstoraService._();

  static const String displayName = 'باقة | عالمنا بلص 3';
  static const String mainServerId = '1';
  static const String _apiUa =
      'Mozilla/5.0 (Android 15; Mobile; rv:145.0) Gecko/145.0 Firefox/145.0';
  static const String _defaultStreamUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/151.0.0.0 Safari/537.36';

  static final Uint8List _keyBytes = CryptoUtils.hexToBytes(
    '4E5C6D1A8B3FE8137A3B9DF26A9C4DE195267B8E6F6C0B4E1C3AE1D27F2B4E6F',
  );
  static final Uint8List _ivBytes = CryptoUtils.hexToBytes(
    'A9C21F8D7E6B4A9DB12E4F9D5C1A7B8E',
  );

  static List<BuiltinCategory>? _initialCatsCache;
  static final Map<String, BuiltinCategoryPage> _pageCache = {};

  static String get _baseUrl {
    final b = AppVault.get('OSTORA_BASE_URL');
    return b.endsWith('/') ? b.substring(0, b.length - 1) : b;
  }

  static String? decryptPayload(String rawBody) {
    final trimmed = rawBody.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) return trimmed;
    try {
      final enc = CryptoUtils.safeBase64Decode(trimmed);
      final dec = CryptoUtils.aesCbcDecrypt(enc, _keyBytes, _ivBytes);
      return utf8.decode(dec);
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> _fetchJson(String path) async {
    final clean = path.startsWith('/') ? path : '/$path';
    final url = '$_baseUrl$clean';
    Object? lastErr;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final res = await http.get(
          Uri.parse(url),
          headers: {
            'id': AppVault.get('OSTORA_HEADER_ID'),
            'User-Agent': _apiUa,
          },
        ).timeout(const Duration(seconds: 15));
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw Exception('HTTP ${res.statusCode}');
        }
        final dec = decryptPayload(utf8.decode(res.bodyBytes));
        if (dec == null) throw Exception('فشل فك تشفير استجابة الأسطورة');
        return jsonDecode(dec) as Map<String, dynamic>;
      } catch (e) {
        lastErr = e;
      }
    }
    throw lastErr ?? Exception('خطأ اتصال بالسيرفر');
  }

  static Future<List<BuiltinCategory>> getInitialCategories({
    bool force = false,
  }) async {
    if (!force && _initialCatsCache != null && _initialCatsCache!.isNotEmpty) {
      return _initialCatsCache!;
    }
    try {
      final mainJson = await _fetchJson('/main?page=1');
      final data = mainJson['data'];
      final items = data is List
          ? data
          : (data is Map && data['items'] is List ? data['items'] as List : []);
      final out = <BuiltinCategory>[];
      for (final item in items) {
        if (item is! Map) continue;
        final id = (item['id'] ?? '').toString().trim();
        final name = (item['name'] ?? '').toString().trim();
        if (id.isEmpty || name.isEmpty) continue;
        final hasSource = (item['source'] ?? '').toString().trim().isNotEmpty;
        out.add(BuiltinCategory(
          id: id,
          name: name,
          logo: (item['image'] ?? '').toString().trim(),
          isFolder: !hasSource,
        ));
      }
      if (out.isNotEmpty) {
        _initialCatsCache = out;
        return out;
      }
    } catch (_) {}

    final page = await getCategoryPage(mainServerId, force: force);
    if (page.subCategories.isNotEmpty) {
      _initialCatsCache = page.subCategories;
    }
    return page.subCategories;
  }

  static Future<BuiltinCategoryPage> getCategoryPage(
    String catId, {
    int page = 1,
    bool force = false,
  }) async {
    final key = '${catId}_$page';
    if (!force && _pageCache.containsKey(key)) return _pageCache[key]!;

    final json = await _fetchJson('/category/$catId?page=$page');
    final data = json['data'];
    if (data is! Map) throw Exception('بيانات الفئة غير متوفرة');
    final type = (data['type'] ?? '').toString().trim().toLowerCase();
    final items = data['items'] is List ? data['items'] as List : [];

    final subCats = <BuiltinCategory>[];
    final channels = <BuiltinChannel>[];
    for (final item in items) {
      if (item is! Map) continue;
      final id = (item['id'] ?? '').toString().trim();
      final name = (item['name'] ?? '').toString().trim();
      if (id.isEmpty || name.isEmpty) continue;
      final rawSource = (item['source'] ?? '').toString().trim();
      if (rawSource.isEmpty || type == 'category') {
        subCats.add(BuiltinCategory(
          id: id,
          name: name,
          logo: (item['image'] ?? '').toString().trim(),
          isSubCategory: true,
          isFolder: true,
        ));
      } else {
        channels.add(BuiltinChannel(
          id: id,
          name: name,
          logo: (item['image'] ?? '').toString().trim(),
          categoryId: catId,
          rawSource: rawSource,
          rawAgent: (item['agent'] ?? '').toString().trim(),
        ));
      }
    }

    final result = BuiltinCategoryPage(subCategories: subCats, channels: channels);
    _pageCache[key] = result;
    return result;
  }

  static String _stripInvisible(String s) =>
      s.replaceAll(RegExp(r'[\u2066-\u2069\u200B-\u200F\uFEFF]'), '').trim();

  static Future<List<BuiltinStreamSource>> resolveChannelSources(
    BuiltinChannel channel,
  ) async {
    var raw = (channel.rawSource ?? '').trim();
    if (raw.isEmpty) throw Exception('لا يوجد رابط بث متاح لهذه القناة');

    if (raw.contains('<F>')) {
      raw = raw.substring(raw.lastIndexOf('<F>') + 3).trim();
    }
    if (raw.toLowerCase().startsWith('urlvplayer://')) {
      raw = raw.substring('urlvplayer://'.length).trim();
    }

    String? referer;
    if (raw.contains('<<R>>')) {
      final parts = raw.split('<<R>>');
      raw = parts[0].trim();
      if (parts.length > 1) {
        final r = _stripInvisible(parts[1]);
        if (r.isNotEmpty) referer = r;
      }
    }

    String? drmScheme;
    String? drmLicense;
    if (raw.contains('###')) {
      final parts = raw.split('###');
      raw = parts[0].trim();
      final keyPair = parts.length > 1 ? parts[1].trim() : '';
      if (keyPair.contains(':')) {
        final idx = keyPair.indexOf(':');
        final k = keyPair.substring(0, idx).trim();
        final kid = keyPair.substring(idx + 1).trim();
        if (k.isNotEmpty && kid.isNotEmpty) {
          drmScheme = 'clearkey';
          drmLicense = '$kid:$k';
        }
      }
    }

    final cleaned = _stripInvisible(raw);
    final match = RegExp(r'https?://[^\s]+', caseSensitive: false).firstMatch(cleaned);
    final url = match?.group(0)?.trim();
    if (url == null || url.isEmpty) {
      throw Exception('رابط البث غير صالح');
    }

    final headers = <String, String>{
      'User-Agent': _stripInvisible(channel.rawAgent ?? '').isNotEmpty
          ? _stripInvisible(channel.rawAgent!)
          : _defaultStreamUa,
      'Referer': ?referer,
    };

    return [
      BuiltinStreamSource(
        label: 'البث الرئيسي',
        url: url,
        headers: headers,
        drmScheme: drmScheme,
        drmLicense: drmLicense,
      ),
    ];
  }
}
