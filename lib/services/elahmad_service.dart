import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../core/app_vault.dart';
import '../core/crypto_utils.dart';
import 'builtin_models.dart';

/// Pure-Dart port of Elahmad TV v3.2 (`ElahmadCrypto` + `ElahmadRepository`), powering List 5.
class ElahmadService {
  ElahmadService._();

  static const String displayName = 'باقة | عالمنا بلص 5';
  static const String _defaultStreamUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  static String? _activeBase;
  static List<BuiltinCategory>? _catsCache;
  static DateTime? _catsTs;
  static final Map<String, BuiltinCategoryPage> _contentCache = {};

  static String _trimSlash(String s) =>
      s.endsWith('/') ? s.substring(0, s.length - 1) : s;

  static String _lxd0Encrypt(String plain) {
    final key = utf8.encode(AppVault.get('ELAHMAD_KEY_LXD0'));
    final xored = CryptoUtils.xorBytes(utf8.encode(plain), key);
    return base64Encode(xored).replaceAll('=', '');
  }

  static String? decryptPayload(String? rawPayload) {
    if (rawPayload == null || rawPayload.trim().isEmpty) return null;
    var trimmed = rawPayload.trim();
    if (trimmed.startsWith('[')) return trimmed;
    if (trimmed.startsWith('{')) {
      try {
        final obj = jsonDecode(trimmed);
        if (obj is Map && obj['data'] != null) {
          final inner = obj['data'].toString().trim();
          if (inner.isNotEmpty) trimmed = inner;
        }
      } catch (_) {}
      if (trimmed.startsWith('[') || trimmed.startsWith('{')) return trimmed;
    }
    if (trimmed.startsWith('"') && trimmed.endsWith('"') && trimmed.length >= 2) {
      try {
        final arr = jsonDecode('[$trimmed]');
        if (arr is List && arr.isNotEmpty) trimmed = arr.first.toString().trim();
      } catch (_) {
        trimmed = trimmed.substring(1, trimmed.length - 1).replaceAll(r'\/', '/').trim();
      }
    }
    if (trimmed.startsWith('[') ||
        trimmed.startsWith('{') ||
        trimmed.startsWith('#EXTM3U')) {
      return trimmed;
    }

    final legacy = _tryDecode(trimmed, AppVault.get('ELAHMAD_KEY_LEGACY'));
    if (_looksReadable(legacy)) return legacy;

    final lxd0 = _tryDecode(trimmed, AppVault.get('ELAHMAD_KEY_LXD0'));
    if (_looksReadable(lxd0)) return lxd0;

    if (legacy.isNotEmpty) return legacy;
    if (lxd0.isNotEmpty) return lxd0;
    return null;
  }

  static String _tryDecode(String input, String keyStr) {
    try {
      final bytes = CryptoUtils.safeBase64Decode(input);
      final out = CryptoUtils.xorBytes(bytes, utf8.encode(keyStr));
      return utf8.decode(Uint8List.fromList(out));
    } catch (_) {
      return '';
    }
  }

  static bool _looksReadable(String text) {
    final t = text.trim().replaceFirst('\uFEFF', '');
    return t.startsWith('[') ||
        t.startsWith('{') ||
        t.startsWith('#EXTM3U') ||
        t.startsWith('<');
  }

  static Map<String, String> _buildAuthHeaders() {
    final ts = DateTime.now().millisecondsSinceEpoch.toString();
    final sha1 = AppVault.get('ELAHMAD_CERT_SHA1');
    final apkSize = AppVault.get('ELAHMAD_APK_SIZE');
    final pkg = AppVault.get('ELAHMAD_PKG_NAME');
    final rawToken = '${ts}_${sha1}_$ts.${apkSize}_Elahmad';
    final xToken = CryptoUtils.bytesToHexUpper(utf8.encode(_lxd0Encrypt(rawToken)));
    return {
      'x-token': xToken,
      'x-aghmdev-token': xToken,
      'app-id': _lxd0Encrypt(pkg),
      'app-key': _lxd0Encrypt(ts),
      'x-dev': 'AGH_DEV',
      'User-Agent': AppVault.get('AGHMDEV_API_UA'),
      'Referer': AppVault.get('AGHMDEV_REFERER'),
      'Accept': 'application/json',
    };
  }

  static Future<List<dynamic>> _fetchArray(
    String endpoint, {
    Map<String, String> params = const {},
  }) async {
    final candidates = <String>{
      ?_activeBase,
      _trimSlash(AppVault.get('ELAHMAD_API_BASE_URL')),
      _trimSlash(AppVault.get('ELAHMAD_FALLBACK_URL')),
    }.toList();

    Object? lastErr;
    for (final base in candidates) {
      try {
        final uri = Uri.parse('$base/$endpoint')
            .replace(queryParameters: params.isEmpty ? null : params);
        final res = await http
            .get(uri, headers: _buildAuthHeaders())
            .timeout(const Duration(seconds: 15));
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw Exception('HTTP ${res.statusCode}');
        }
        final raw = utf8.decode(res.bodyBytes).trim();
        if (raw.isEmpty) return [];
        final plain = decryptPayload(raw)?.trim() ?? '';
        if (plain.isEmpty) throw Exception('فشل فك تشفير استجابة Elahmad');
        _activeBase = base;
        final decoded = jsonDecode(plain);
        if (decoded is List) return decoded;
        if (decoded is Map) {
          if (decoded['data'] is List) return decoded['data'] as List;
          return [decoded];
        }
        return [];
      } catch (e) {
        lastErr = e;
      }
    }
    throw lastErr ?? Exception('تعذر الاتصال بسيرفر Elahmad');
  }

  static Future<List<BuiltinCategory>> getCategories({bool force = false}) async {
    if (!force &&
        _catsCache != null &&
        _catsTs != null &&
        DateTime.now().difference(_catsTs!).inMinutes < 5) {
      return _catsCache!;
    }
    final arr = await _fetchArray('categories.php');
    final out = <BuiltinCategory>[];
    for (final item in arr) {
      if (item is! Map) continue;
      final show = item['show'];
      final visible = show == true || show?.toString().toLowerCase() == 'true';
      if (!visible) continue;
      final key = (item['key'] ?? '').toString().trim();
      final title = (item['title'] ?? '').toString().trim();
      if (key.isEmpty || title.isEmpty) continue;
      out.add(BuiltinCategory(
        id: key,
        name: title,
        logo: (item['logo'] ?? '').toString().trim(),
        url: (item['url'] ?? '').toString().trim(),
        type: (item['type'] ?? 'cat').toString().trim(),
      ));
    }
    if (out.isNotEmpty) {
      _catsCache = out;
      _catsTs = DateTime.now();
    }
    return out;
  }

  static Future<BuiltinCategoryPage> getCategoryContent(
    BuiltinCategory category, {
    bool force = false,
  }) async {
    final parentKey = category.isSubCategory
        ? (_extractParent(category.url) ?? category.id)
        : category.id;
    final key = '${category.isSubCategory ? 'sub' : 'main'}_$parentKey';
    if (!force && _contentCache.containsKey(key)) return _contentCache[key]!;

    List<dynamic> arr;
    if (category.isSubCategory) {
      arr = await _fetchArray('other_channels.php', params: {'parent': parentKey});
    } else {
      try {
        arr = await _fetchArray('channels.php', params: {'parent': parentKey});
      } catch (_) {
        arr = [];
      }
      if (arr.isEmpty) {
        arr = await _fetchArray('other_channels.php', params: {'parent': parentKey});
      }
    }

    final subCats = <BuiltinCategory>[];
    final channels = <BuiltinChannel>[];
    var idx = 0;
    for (final item in arr) {
      if (item is! Map) continue;
      final itype = (item['type'] ?? 'channel').toString().trim().toLowerCase();
      final title = (item['title'] ?? '').toString().trim();
      if (title.isEmpty) continue;
      if (itype == 'cat') {
        final rawUrl = (item['url'] ?? '').toString().trim();
        final subKey = _extractParent(rawUrl) ?? (item['key'] ?? '').toString().trim();
        if (subKey.isNotEmpty) {
          subCats.add(BuiltinCategory(
            id: subKey,
            name: title,
            logo: (item['logo'] ?? '').toString().trim(),
            url: rawUrl,
            isSubCategory: true,
          ));
        }
      } else {
        final sources = _parseServers(item);
        final directUrl = (item['url'] ?? '').toString().trim();
        if (sources.isEmpty &&
            directUrl.startsWith('http') &&
            !directUrl.startsWith('http://localhost')) {
          sources.add(BuiltinStreamSource(
            label: 'البث الرئيسي',
            url: directUrl,
            headers: const {'User-Agent': _defaultStreamUa},
          ));
        }
        channels.add(BuiltinChannel(
          id: '${parentKey}_${(item['key'] ?? title).toString()}_${idx++}',
          name: title,
          logo: (item['logo'] ?? '').toString().trim(),
          categoryId: parentKey,
          presetSources: sources,
        ));
      }
    }

    final page = BuiltinCategoryPage(subCategories: subCats, channels: channels);
    if (subCats.isNotEmpty || channels.isNotEmpty) {
      _contentCache[key] = page;
    }
    return page;
  }

  static String? _extractParent(String url) {
    final m = RegExp(r'parent=([^&]+)').firstMatch(url);
    return m?.group(1)?.trim();
  }

  static List<BuiltinStreamSource> _parseServers(Map item) {
    dynamic raw = item['servers'];
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        raw = jsonDecode(raw.trim());
      } catch (_) {
        return [];
      }
    }
    if (raw is! List) return [];
    final out = <BuiltinStreamSource>[];
    for (var i = 0; i < raw.length; i++) {
      final s = raw[i];
      if (s is! Map) continue;
      final url = (s['url'] ?? '').toString().trim();
      if (url.isEmpty || url.toLowerCase().startsWith('http://localhost')) continue;
      final name = (s['name'] ?? '${i + 1}').toString().trim();
      final hdrs = <String, String>{};
      final ref = (s['Referer'] ?? s['referer'] ?? '').toString().trim();
      final ua = (s['userAgent'] ?? s['user_agent'] ?? '').toString().trim();
      if (ref.isNotEmpty) hdrs['Referer'] = ref;
      hdrs['User-Agent'] = ua.isNotEmpty ? ua : _defaultStreamUa;
      out.add(BuiltinStreamSource(
        label: name.isEmpty ? '${i + 1}' : name,
        url: url,
        headers: hdrs,
        drmScheme: (s['scheme'] ?? '').toString().trim().isEmpty
            ? null
            : s['scheme'].toString().trim(),
        drmLicense: (s['license'] ?? '').toString().trim().isEmpty
            ? null
            : s['license'].toString().trim(),
      ));
    }
    return out;
  }
}
