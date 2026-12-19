import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/app_vault.dart';
import '../core/crypto_utils.dart';
import 'builtin_models.dart';
import 'elahmad_service.dart';

/// Pure-Dart port of Ayman TV (`AymanTvRepository`), powering List 2
/// with automatic fallback to `ElahmadService`.
class AymanService {
  AymanService._();

  static const String displayName = 'باقة | عالمنا بلص 2';
  static const String _defaultStreamUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
  static const String _fbPrefix = 'ed_fb::';

  static List<BuiltinCategory>? _catsCache;
  static DateTime? _catsTs;
  static final Map<String, String> _catUrlById = {};
  static final Map<String, List<BuiltinChannel>> _channelsCache = {};
  static final Map<String, BuiltinCategory> _fbCats = {};

  static String get _baseUrl {
    final b = AppVault.get('AYMAN_API_BASE_URL');
    return b.endsWith('/') ? b.substring(0, b.length - 1) : b;
  }

  static String _encryptApi(String plain) {
    final key = utf8.encode(AppVault.get('AYMAN_XOR_KEY'));
    return base64Encode(CryptoUtils.xorBytes(utf8.encode(plain), key))
        .replaceAll('=', '');
  }

  static String _decryptApi(String enc) {
    final key = utf8.encode(AppVault.get('AYMAN_XOR_KEY'));
    final raw = CryptoUtils.safeBase64Decode(enc);
    return utf8.decode(CryptoUtils.xorBytes(raw, key));
  }

  static Future<String> _apiGet(String pathOrUrl) async {
    final url = pathOrUrl.startsWith('http')
        ? pathOrUrl
        : pathOrUrl.startsWith('/')
            ? '$_baseUrl$pathOrUrl'
            : '$_baseUrl/$pathOrUrl';
    final ts = DateTime.now().millisecondsSinceEpoch.toString();
    final sha1 = AppVault.get('AYMAN_CERT_SHA1');
    final pkg = AppVault.get('AYMAN_PKG_NAME');
    final authRaw = '${ts}_${sha1}_${ts}_AYMANE TV';

    final res = await http.get(
      Uri.parse(url),
      headers: {
        'User-Agent': AppVault.get('AGHMDEV_API_UA'),
        'Referer': AppVault.get('AGHMDEV_REFERER'),
        'auth': _encryptApi(authRaw),
        'app-id': _encryptApi(pkg),
        'app-key': _encryptApi(ts),
        'x-dev': 'AGHMOUR_DEV',
      },
    ).timeout(const Duration(seconds: 18));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}');
    }
    final body = utf8.decode(res.bodyBytes).trim();
    if (body.isEmpty) throw Exception('استجابة فارغة من السيرفر');
    if (body.startsWith('[')) return body;
    final decoded = jsonDecode(body);
    final encData = (decoded is Map ? (decoded['data'] ?? '') : '').toString().trim();
    if (encData.isEmpty) throw Exception('بيانات السيرفر غير صالحة');
    return _decryptApi(encData);
  }

  static Future<List<BuiltinCategory>> getCategories({bool force = false}) async {
    if (!force &&
        _catsCache != null &&
        _catsTs != null &&
        DateTime.now().difference(_catsTs!).inMinutes < 5) {
      return _catsCache!;
    }
    try {
      final arr = jsonDecode(await _apiGet('/get/?from=categories')) as List;
      final rows = <(double, Map)>[];
      for (final item in arr) {
        if (item is! Map) continue;
        if (item['show']?.toString().toLowerCase() == 'false') continue;
        final pos = double.tryParse((item['position'] ?? '').toString()) ?? 9999;
        rows.add((pos, item));
      }
      rows.sort((a, b) => a.$1.compareTo(b.$1));

      final out = <BuiltinCategory>[];
      for (var i = 0; i < rows.length; i++) {
        final obj = rows[i].$2;
        final id = (obj['id'] ?? '').toString().trim().isEmpty
            ? 'ayman_cat_$i'
            : obj['id'].toString().trim();
        final title = (obj['title'] ?? obj['name'] ?? obj['key'] ?? '').toString().trim();
        final logo = (obj['logo'] ?? '').toString().trim();
        var url = (obj['url'] ?? '').toString().trim();
        if (url.isEmpty) {
          final key = (obj['key'] ?? '').toString().trim();
          if (key.isNotEmpty) {
            url = '/get/?from=channels&cat=categories&parent=$key';
          }
        }
        if (title.isNotEmpty && url.isNotEmpty) {
          _catUrlById[id] = url;
          out.add(BuiltinCategory(id: id, name: title, logo: logo, url: url));
        }
      }
      if (out.isNotEmpty) {
        _catsCache = out;
        _catsTs = DateTime.now();
        return out;
      }
    } catch (_) {}

    // Fallback to Elahmad chain
    final fb = await ElahmadService.getCategories(force: force);
    final mapped = fb.map((c) {
      final id = '$_fbPrefix${c.id}';
      _fbCats[id] = c;
      return BuiltinCategory(id: id, name: c.name, logo: c.logo, url: c.url);
    }).toList();
    if (mapped.isNotEmpty) {
      _catsCache = mapped;
      _catsTs = DateTime.now();
    }
    return mapped;
  }

  static Future<List<BuiltinChannel>> getChannels(
    String categoryId, {
    bool force = false,
  }) async {
    if (!force && _channelsCache.containsKey(categoryId)) {
      return _channelsCache[categoryId]!;
    }
    if (categoryId.startsWith(_fbPrefix)) {
      final cat = _fbCats[categoryId];
      if (cat == null) return [];
      final page = await ElahmadService.getCategoryContent(cat, force: force);
      _channelsCache[categoryId] = page.channels;
      return page.channels;
    }

    final url = _catUrlById[categoryId];
    if (url == null || url.isEmpty) return [];
    final arr = jsonDecode(await _apiGet(url)) as List;
    final rows = <(double, Map)>[];
    for (final item in arr) {
      if (item is! Map) continue;
      if (item['show']?.toString().toLowerCase() == 'false') continue;
      final pos = double.tryParse((item['position'] ?? '').toString()) ?? 9999;
      rows.add((pos, item));
    }
    rows.sort((a, b) => a.$1.compareTo(b.$1));

    final out = <BuiltinChannel>[];
    for (var i = 0; i < rows.length; i++) {
      final obj = rows[i].$2;
      final name = (obj['title'] ?? obj['name'] ?? obj['key'] ?? '').toString().trim();
      if (name.isEmpty) continue;
      final logo = (obj['logo'] ?? '').toString().trim();
      final sources = _parseSources(obj);
      out.add(BuiltinChannel(
        id: 'ayman_${categoryId}_$i',
        name: name,
        logo: logo,
        categoryId: categoryId,
        presetSources: sources,
      ));
    }
    _channelsCache[categoryId] = out;
    return out;
  }

  static List<BuiltinStreamSource> _parseSources(Map raw) {
    dynamic servers = raw['servers'];
    if (servers is String && servers.trim().startsWith('[')) {
      try {
        servers = jsonDecode(servers.trim());
      } catch (_) {}
    }
    final out = <BuiltinStreamSource>[];
    if (servers is List && servers.isNotEmpty) {
      for (var i = 0; i < servers.length; i++) {
        final s = servers[i];
        if (s is Map) {
          final src = _buildSource(s, i);
          if (src != null) out.add(src);
        }
      }
    } else {
      final src = _buildSource(raw, 0);
      if (src != null) out.add(src);
    }
    return out;
  }

  static BuiltinStreamSource? _buildSource(Map obj, int idx) {
    final url = (obj['url'] ?? '').toString().trim();
    if (!url.toLowerCase().startsWith('http')) return null;

    final headers = <String, String>{};
    final hdrStr = (obj['headers'] ?? '').toString().trim();
    if (hdrStr.startsWith('{')) {
      try {
        final h = jsonDecode(hdrStr);
        if (h is Map) {
          h.forEach((k, v) {
            final ck = k.toString().trim();
            final cv = v.toString().trim();
            if (ck.isNotEmpty && cv.isNotEmpty) headers[ck] = cv;
          });
        }
      } catch (_) {}
    }
    final ref = (obj['Referer'] ?? obj['referer'] ?? '').toString().trim();
    if (ref.isNotEmpty &&
        !headers.keys.any((k) => k.toLowerCase() == 'referer')) {
      headers['Referer'] = ref;
    }
    final ua = (obj['userAgent'] ?? obj['user_agent'] ?? '').toString().trim();
    if (ua.isNotEmpty) {
      headers['User-Agent'] = ua;
    } else if (!headers.keys.any((k) => k.toLowerCase() == 'user-agent')) {
      headers['User-Agent'] = _defaultStreamUa;
    }

    final label = (obj['name'] ?? '').toString().trim();
    return BuiltinStreamSource(
      label: label.isEmpty ? 'جودة ${idx + 1}' : label,
      url: url,
      headers: headers,
      drmScheme: (obj['scheme'] ?? '').toString().trim().isEmpty
          ? null
          : obj['scheme'].toString().trim(),
      drmLicense: (obj['license'] ?? '').toString().trim().isEmpty
          ? null
          : obj['license'].toString().trim(),
    );
  }
}
