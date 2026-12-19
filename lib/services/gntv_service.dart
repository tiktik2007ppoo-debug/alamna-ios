import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../core/app_vault.dart';
import '../core/crypto_utils.dart';
import 'builtin_models.dart';

/// Pure-Dart port of General TV v2.19 (`GnTvRepository`), powering List 4.
/// Supports dynamic host resolution (Firestore -> Blogspot -> fallback),
/// HMAC-SHA256 `x-v3-token`, AES-256-CBC decryption, settings, CGNAT-safe IP
/// resolution, external `.m3u` lists, and subfolders.
class GnTvService {
  GnTvService._();

  static const String displayName = 'باقة | عالمنا بلص 4';
  static const String _apiSuffix = '/genral/api/v3';
  static const String _appName = 'GENRAL TV';
  static const String _appVersion = '2.19';
  static const int _appApkLen = 63070013;
  static const String _okhttpUa = 'okhttp/3.14.9';
  static const String _defaultStreamUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/156.0.0.0 Safari/537.36';

  static String? _cachedBaseHost;
  static DateTime? _cachedBaseAt;
  static Map<String, String>? _cachedSettings;
  static DateTime? _cachedSettingsAt;
  static List<BuiltinCategory>? _catsCache;
  static final Map<String, BuiltinCategoryPage> _contentCache = {};
  static final Map<String, String> _catUrlById = {};
  static final Map<String, Map<String, dynamic>> _serverMeta = {};
  static String? _appId;

  static Future<String> _getOrCreateAppId() async {
    if (_appId != null && _appId!.isNotEmpty) return _appId!;
    final p = await SharedPreferences.getInstance();
    var saved = p.getString('gn_v3_app_id') ?? '';
    if (saved.isEmpty) {
      saved = const Uuid().v4().replaceAll('-', '');
      await p.setString('gn_v3_app_id', saved);
    }
    _appId = saved;
    return saved;
  }

  static Future<String> _resolveBaseHost({bool force = false}) async {
    if (!force &&
        _cachedBaseHost != null &&
        _cachedBaseAt != null &&
        DateTime.now().difference(_cachedBaseAt!).inMinutes < 20) {
      return _cachedBaseHost!;
    }

    // 1. Firestore document
    try {
      final res = await http
          .get(
            Uri.parse(AppVault.get('GN_FIRESTORE_URL')),
            headers: const {'User-Agent': _okhttpUa},
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final json = jsonDecode(utf8.decode(res.bodyBytes));
        final urlVal =
            (json?['fields']?['url']?['stringValue'] ?? '').toString().trim();
        if (urlVal.startsWith('http')) {
          _cachedBaseHost = _trimSlash(urlVal);
          _cachedBaseAt = DateTime.now();
          return _cachedBaseHost!;
        }
      }
    } catch (_) {}

    // 2. Blogspot fallback
    try {
      final res = await http
          .get(
            Uri.parse(AppVault.get('GN_BLOGSPOT_URL')),
            headers: const {'User-Agent': _okhttpUa},
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final html = utf8.decode(res.bodyBytes);
        final m = RegExp(
          r'''<p[^>]*id=["']url_v3["'][^>]*>(.*?)</p>''',
          caseSensitive: false,
          dotAll: true,
        ).firstMatch(html);
        if (m != null) {
          final candidate =
              (m.group(1) ?? '').replaceAll(RegExp(r'<[^>]+>'), '').trim();
          if (candidate.startsWith('http')) {
            _cachedBaseHost = _trimSlash(candidate);
            _cachedBaseAt = DateTime.now();
            return _cachedBaseHost!;
          }
        }
      }
    } catch (_) {}

    _cachedBaseHost = _trimSlash(AppVault.get('GN_FALLBACK_HOST'));
    _cachedBaseAt = DateTime.now();
    return _cachedBaseHost!;
  }

  static String _buildV3Token(String appId) {
    final sha1Str = AppVault.get('GN_APP_SHA1');
    final pkg = AppVault.get('GN_APP_PKG');
    final bucket = (DateTime.now().millisecondsSinceEpoch ~/ 1000) ~/ 300;
    final msg = '$_appName|$pkg|$_appVersion|$sha1Str|$bucket';
    final h = Hmac(sha256, utf8.encode(appId));
    return h.convert(utf8.encode(msg)).toString();
  }

  static String _buildAghmourDevToken() {
    final now = DateTime.now();
    final ms = now.millisecondsSinceEpoch;
    final sha1Str = AppVault.get('GN_APP_SHA1');
    final xorKey = utf8.encode(AppVault.get('GN_AGHMOUR_XOR_KEY'));
    String two(int n) => n.toString().padLeft(2, '0');
    final fmt =
        '${two(now.day)}-${two(now.month)}-${now.year} ${two(now.hour)}:${two(now.minute)}:${two(now.second)}+0000';
    final plain = '$ms|$sha1Str|$ms|$_appApkLen|$_appApkLen|$_appName|$fmt';
    final xored = CryptoUtils.xorBytes(utf8.encode(plain), xorKey);
    final b64 = base64Encode(xored).replaceAll('=', '');
    return b64.split('').reversed.join();
  }

  static String _decryptApiData(String encB64) {
    var clean = encB64.trim();
    if (clean.length >= 2 && clean.startsWith('"') && clean.endsWith('"')) {
      clean = clean.substring(1, clean.length - 1).trim();
    }
    final raw = CryptoUtils.safeBase64Decode(clean);
    if (raw.length <= 16) throw Exception('بيانات القائمة الرابعة غير مكتملة');
    final iv = Uint8List.fromList(raw.sublist(0, 16));
    final ct = Uint8List.fromList(raw.sublist(16));
    final secret = AppVault.get('GN_API_AES_SECRET');
    final keyBytes = Uint8List.fromList(sha256.convert(utf8.encode(secret)).bytes);
    final plain = CryptoUtils.aesCbcDecrypt(ct, keyBytes, iv);
    return utf8.decode(plain).trim();
  }

  static String _decryptSetting(dynamic raw) {
    final text = (raw ?? '').toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null' || text == '""') return '';
    final clean = (text.length >= 2 && text.startsWith('"') && text.endsWith('"'))
        ? text.substring(1, text.length - 1).trim()
        : text;
    if (clean.isEmpty) return '';
    try {
      return _decryptApiData(clean);
    } catch (_) {
      return clean;
    }
  }

  static String _trimSlash(String s) =>
      s.endsWith('/') ? s.substring(0, s.length - 1) : s;

  static Future<String> _apiGet(String path) async {
    Object? lastErr;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final baseHost = await _resolveBaseHost(force: attempt == 1);
        final fullUrl = path.startsWith('http')
            ? path
            : path.startsWith('/')
                ? '$baseHost$_apiSuffix$path'
                : '$baseHost$_apiSuffix/$path';
        final appId = await _getOrCreateAppId();
        final res = await http.get(
          Uri.parse(fullUrl),
          headers: {
            'x-app-id': appId,
            'x-v3-token': _buildV3Token(appId),
            'Accept': 'application/json',
            'User-Agent': _okhttpUa,
          },
        ).timeout(const Duration(seconds: 18));
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw Exception('HTTP ${res.statusCode}');
        }
        final raw = utf8.decode(res.bodyBytes).trim();
        if (raw.startsWith('[')) return raw;
        final decoded = jsonDecode(raw);
        final enc = (decoded is Map ? (decoded['data'] ?? '') : '').toString().trim();
        if (enc.isEmpty) throw Exception('استجابة فارغة من الخادم');
        return _decryptApiData(enc);
      } catch (e) {
        lastErr = e;
      }
    }
    throw lastErr ?? Exception('تعذر الاتصال بالسيرفر');
  }

  static List<dynamic> _parseArrayFlexible(String text) {
    final t = text.trim();
    final decoded = jsonDecode(t);
    if (decoded is List) return decoded;
    if (decoded is Map) {
      if (decoded['data'] is List) return decoded['data'] as List;
      if (decoded['list'] is List) return decoded['list'] as List;
      if (decoded['items'] is List) return decoded['items'] as List;
      return [decoded];
    }
    return [];
  }

  static Future<Map<String, String>> _getSettings() async {
    if (_cachedSettings != null &&
        _cachedSettingsAt != null &&
        DateTime.now().difference(_cachedSettingsAt!).inMinutes < 10) {
      return _cachedSettings!;
    }
    try {
      final dec = await _apiGet('/settings/app.php?v=$_appVersion');
      final arr = _parseArrayFlexible(dec);
      if (arr.isNotEmpty && arr.first is Map) {
        final s = arr.first as Map;
        _cachedSettings = {
          'user_agent': (s['user_agent'] ?? '').toString().trim(),
          'remote_addr_url': _decryptSetting(s['remote_addr_url']),
          'stream_key': _decryptSetting(s['stream_key']),
          'stream_hosts': _decryptSetting(s['stream_hosts']),
          'remote_url': _decryptSetting(s['remote_url']),
          'remote_key': _decryptSetting(s['remote_key']),
          'remote_url_2': _decryptSetting(s['remote_url_2']),
          'remote_key_2': _decryptSetting(s['remote_key_2']),
        };
        _cachedSettingsAt = DateTime.now();
        return _cachedSettings!;
      }
    } catch (_) {}
    return _cachedSettings ?? {};
  }

  static Future<String> _resolveClientIp(String targetUrl, String remoteAddrUrl) async {
    try {
      final u = Uri.parse(targetUrl);
      if (u.scheme.isNotEmpty && u.host.isNotEmpty) {
        final port = (u.hasPort && u.port != 80 && u.port != 443) ? ':${u.port}' : '';
        final res = await http
            .get(Uri.parse('${u.scheme}://${u.host}$port/cdn-cgi/trace'),
                headers: const {'User-Agent': _okhttpUa})
            .timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final m = RegExp(r'^ip=(.+)$', multiLine: true).firstMatch(res.body);
          if (m != null) return (m.group(1) ?? '').trim();
        }
      }
    } catch (_) {}

    for (final probe in [
      if (remoteAddrUrl.startsWith('http')) remoteAddrUrl,
      'https://api.ipify.org',
    ]) {
      try {
        final res = await http
            .get(Uri.parse(probe), headers: const {'User-Agent': _okhttpUa})
            .timeout(const Duration(seconds: 5));
        if (res.statusCode == 200) {
          final t = res.body.trim();
          if (t.startsWith('{')) {
            return (jsonDecode(t)['ip'] ?? '').toString().trim();
          }
          if (t.length < 64 && !t.contains('<')) return t;
        }
      } catch (_) {}
    }
    return '';
  }

  static Future<List<BuiltinCategory>> getCategories({bool force = false}) async {
    if (!force && _catsCache != null && _catsCache!.isNotEmpty) {
      return _catsCache!;
    }
    final arr = _parseArrayFlexible(await _apiGet('/get/?from=categories'));
    final rows = <(double, Map)>[];
    for (var i = 0; i < arr.length; i++) {
      final obj = arr[i];
      if (obj is! Map) continue;
      if (obj['show']?.toString().toLowerCase() == 'false') continue;
      final pos = double.tryParse((obj['position'] ?? '').toString()) ?? i.toDouble();
      rows.add((pos, obj));
    }
    rows.sort((a, b) => a.$1.compareTo(b.$1));

    final out = <BuiltinCategory>[];
    for (var i = 0; i < rows.length; i++) {
      final obj = rows[i].$2;
      final title = (obj['title'] ?? obj['name'] ?? obj['key'] ?? '').toString().trim();
      final key = (obj['id'] ?? obj['key'] ?? 'gn_cat_$i').toString().trim();
      final logo = (obj['logo'] ?? obj['image'] ?? '').toString().trim();
      var url = (obj['url'] ?? '').toString().trim();
      if (url.isEmpty) {
        final k = (obj['key'] ?? '').toString().trim();
        if (k.isNotEmpty) url = '/get/?from=channels&cat=categories&parent=$k';
      }
      if (title.isNotEmpty && url.isNotEmpty) {
        _catUrlById[key] = url;
        out.add(BuiltinCategory(id: key, name: title, logo: logo, url: url));
      }
    }
    if (out.isNotEmpty) _catsCache = out;
    return out;
  }

  static Future<BuiltinCategoryPage> getCategoryContent(
    BuiltinCategory category, {
    bool force = false,
  }) async {
    if (!force && _contentCache.containsKey(category.id)) {
      return _contentCache[category.id]!;
    }
    final catUrl = (_catUrlById[category.id] ?? category.url).trim();
    if (catUrl.isEmpty) return const BuiltinCategoryPage();

    if (catUrl.startsWith('http')) {
      final m3u = await _fetchExternalM3u(category.id, catUrl);
      final page = BuiltinCategoryPage(channels: m3u);
      _contentCache[category.id] = page;
      return page;
    }

    final arr = _parseArrayFlexible(await _apiGet(catUrl));
    final rows = <(double, Map)>[];
    for (var i = 0; i < arr.length; i++) {
      final obj = arr[i];
      if (obj is! Map) continue;
      if (obj['show']?.toString().toLowerCase() == 'false') continue;
      final pos = double.tryParse((obj['position'] ?? '').toString()) ?? i.toDouble();
      rows.add((pos, obj));
    }
    rows.sort((a, b) => a.$1.compareTo(b.$1));

    final subs = <BuiltinCategory>[];
    final chs = <BuiltinChannel>[];
    for (var i = 0; i < rows.length; i++) {
      final obj = rows[i].$2;
      final title = (obj['title'] ?? obj['name'] ?? obj['key'] ?? '').toString().trim();
      if (title.isEmpty) continue;
      final logo = (obj['logo'] ?? obj['image'] ?? '').toString().trim();
      final childKey = (obj['childKey'] ?? '').toString().trim();
      final itemUrl = (obj['url'] ?? '').toString().trim();
      final servers = _extractServers(obj);

      if (servers.isEmpty &&
          (childKey.isNotEmpty ||
              itemUrl.contains('from=') ||
              itemUrl.toLowerCase().contains('.m3u'))) {
        final subId = 'sub::${category.id}::${obj['id'] ?? childKey}_$i';
        final subUrl = itemUrl.isNotEmpty
            ? itemUrl
            : '/get/?from=channels2&parent=$childKey&cat=channels';
        _catUrlById[subId] = subUrl;
        subs.add(BuiltinCategory(
          id: subId,
          name: title,
          logo: logo,
          url: subUrl,
          isSubCategory: true,
        ));
      } else if (servers.isNotEmpty || itemUrl.isNotEmpty) {
        final chId = 'gn_${category.id}_$i';
        _serverMeta[chId] = {
          'servers': servers.isNotEmpty ? servers : [obj],
        };
        chs.add(BuiltinChannel(
          id: chId,
          name: title,
          logo: logo,
          categoryId: category.id,
        ));
      }
    }

    final page = BuiltinCategoryPage(subCategories: subs, channels: chs);
    if (subs.isNotEmpty || chs.isNotEmpty) _contentCache[category.id] = page;
    return page;
  }

  static List<Map<String, dynamic>> _extractServers(Map obj) {
    dynamic raw = obj['servers'];
    if (raw is String && raw.trim().startsWith('[')) {
      try {
        raw = jsonDecode(raw.trim());
      } catch (_) {}
    }
    if (raw is! List) return [];
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<List<BuiltinChannel>> _fetchExternalM3u(
    String catId,
    String m3uUrl,
  ) async {
    final res = await http.get(Uri.parse(m3uUrl)).timeout(const Duration(seconds: 15));
    if (res.statusCode < 200 || res.statusCode >= 300) return [];
    final out = <BuiltinChannel>[];
    var title = '';
    var logo = '';
    for (final rawLine in utf8.decode(res.bodyBytes).split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.toUpperCase().contains('#EXTINF')) {
        final lm = RegExp(r'tvg-logo="([^"]*)"', caseSensitive: false).firstMatch(line);
        logo = lm?.group(1)?.trim() ?? '';
        title = line.contains(',') ? line.substring(line.lastIndexOf(',') + 1).trim() : '';
      } else if (line.startsWith('http') && title.isNotEmpty) {
        final id = 'gn_${catId}_m3u_${out.length}';
        out.add(BuiltinChannel(
          id: id,
          name: title,
          logo: logo,
          categoryId: catId,
          presetSources: [
            BuiltinStreamSource(
              label: title,
              url: line,
              headers: const {'User-Agent': _defaultStreamUa},
            ),
          ],
        ));
        title = '';
        logo = '';
      }
    }
    return out;
  }

  static Future<List<BuiltinStreamSource>> resolveChannelSources(
    BuiltinChannel channel,
  ) async {
    if (channel.presetSources.isNotEmpty) return channel.presetSources;
    final meta = _serverMeta[channel.id];
    final list = meta?['servers'];
    if (list is! List || list.isEmpty) {
      throw Exception('لا تتوفر مصادر بث لهذه القناة حالياً');
    }

    final settings = await _getSettings();
    final out = <BuiltinStreamSource>[];

    for (var i = 0; i < list.length; i++) {
      final s = list[i];
      if (s is! Map) continue;
      var url = (s['url'] ?? '').toString().trim();
      final name = (s['name'] ?? 'جودة ${i + 1}').toString().trim();
      final headers = <String, String>{};
      final rawHdrs = (s['headers'] ?? '').toString().trim();
      if (rawHdrs.startsWith('{')) {
        try {
          (jsonDecode(rawHdrs) as Map).forEach((k, v) {
            headers[k.toString()] = v.toString();
          });
        } catch (_) {}
      }
      final ref = (s['Referer'] ?? s['referer'] ?? '').toString().trim();
      if (ref.isNotEmpty) headers.putIfAbsent('Referer', () => ref);
      final ua = (s['userAgent'] ?? s['user_agent'] ?? '').toString().trim();
      if (ua.isNotEmpty) headers.putIfAbsent('User-Agent', () => ua);

      final useToken = headers.keys.any((k) => k.toLowerCase() == 'use-token');
      headers.removeWhere((k, _) => const {
            'use-token',
            'use-multi-hosts',
            'use-yc',
            'use-replace',
            'use-p2p',
            'use-tk',
            'web',
            'use-jwp',
            'find',
            'edge-api-url',
          }.contains(k.toLowerCase()));

      if (url.startsWith('stream=')) {
        final path = url.replaceFirst('stream=', '');
        final hosts = (settings['stream_hosts'] ?? '')
            .split('|')
            .map((e) => e.trim())
            .where((e) => e.startsWith('http'))
            .toList();
        final sKey = settings['stream_key'] ?? '';
        if (hosts.isNotEmpty && sKey.isNotEmpty) {
          final ip = await _resolveClientIp(hosts.first, settings['remote_addr_url'] ?? '');
          final token = md5.convert(utf8.encode('$ip:$sKey')).toString();
          final cleanPath = path.startsWith('/') ? path : '/$path';
          url = '${_trimSlash(hosts.first)}$cleanPath?token=$token';
        }
      }

      if (useToken) {
        headers['x-aghmourdev-token'] = _buildAghmourDevToken();
      }
      headers.putIfAbsent(
        'User-Agent',
        () => (settings['user_agent'] ?? '').isNotEmpty
            ? settings['user_agent']!
            : _defaultStreamUa,
      );

      if (url.startsWith('http')) {
        out.add(BuiltinStreamSource(label: name.isEmpty ? 'جودة ${i + 1}' : name, url: url, headers: headers));
      }
    }

    if (out.isEmpty) {
      throw Exception('تعذر استخراج رابط بث فعال');
    }
    return out;
  }
}
