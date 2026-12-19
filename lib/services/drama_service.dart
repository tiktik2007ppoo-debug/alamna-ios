import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../core/app_vault.dart';
import '../core/crypto_utils.dart';
import 'builtin_models.dart';

/// Pure-Dart port of DramaLive (`DramaCrypto` + `DramaRepository`), powering List 1.
class DramaService {
  DramaService._();

  static const String displayName = 'باقة | عالمنا بلص 1';
  static const String _apiUa = 'Dalvik/2.1.0';
  static const String _playbackUa =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/149.0.0.0 Safari/537.36';

  static final Uint8List _keyBytes =
      Uint8List.fromList(utf8.encode('0123456789abcdef'));
  static final Uint8List _ivBytes =
      Uint8List.fromList(utf8.encode('fedcba9876543210'));

  static String? _liveUrl;
  static String? _redirectUrl;
  static List<BuiltinCategory>? _catsCache;
  static DateTime? _catsTs;
  static final Map<String, List<BuiltinChannel>> _channelsCache = {};
  static final Map<String, List<BuiltinStreamSource>> _sourcesCache = {};

  static String get _baseUrl => AppVault.get('DRAMA_BASE_URL');
  static String get _fallbackLiveUrl => AppVault.get('DRAMA_FALLBACK_LIVE_URL');
  static String get _fallbackRedirectUrl =>
      AppVault.get('DRAMA_FALLBACK_REDIRECT_URL');

  static String encryptPayload(String plainText) {
    final enc = CryptoUtils.aesCbcEncrypt(
      Uint8List.fromList(utf8.encode(plainText)),
      _keyBytes,
      _ivBytes,
    );
    return '${base64Encode(enc)}:${base64Encode(_ivBytes)}';
  }

  static String? decryptPayload(String? payload) {
    if (payload == null || payload.trim().isEmpty) return null;
    final parts = payload.trim().split(':');
    if (parts.length < 2) return null;
    try {
      final enc = CryptoUtils.safeBase64Decode(parts[0]);
      final iv = CryptoUtils.safeBase64Decode(parts[1]);
      final dec = CryptoUtils.aesCbcDecrypt(enc, _keyBytes, iv);
      return utf8.decode(dec);
    } catch (_) {
      return null;
    }
  }

  static String _buildBody([Map<String, dynamic>? extra]) {
    final map = <String, dynamic>{
      'user_id': '_66486_1791021895120_notloggedin.com_dramalive3',
      'device_id': '7901eb17-0aae-405b-9e49-174eb57db7e6',
      'device_api': '33',
      'version_name': '186',
      'language': 'ar',
      'timezone': 'Asia/Amman',
      'device_type': 'phone',
      'KEY_ACTIVATED_TYPE': '202122',
      'store': 'playStore',
      'isStoreVersion': false,
      'isPremium': false,
      'isCoupon_active': false,
      'hideAds': false,
      'appCount': '{"adsFailed":39,"adsLoaded":0,"adsShowed":0,"runCount":6}',
      'mainServer': _baseUrl,
      ...?extra,
    };
    return jsonEncode(map);
  }

  static Future<Map<String, dynamic>> _postEncrypted(
    String url, [
    Map<String, dynamic>? extra,
  ]) async {
    final encrypted = encryptPayload(_buildBody(extra));
    final res = await http
        .post(
          Uri.parse(url),
          headers: {
            'User-Agent': _apiUa,
            'Content-Type': 'text/plain; charset=UTF-8',
          },
          body: encrypted,
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}');
    }
    final dec = decryptPayload(utf8.decode(res.bodyBytes));
    if (dec == null) throw Exception('فشل فك تشفير استجابة السيرفر');
    return jsonDecode(dec) as Map<String, dynamic>;
  }

  static Future<void> _ensureSettings() async {
    if ((_liveUrl?.isNotEmpty ?? false) && (_redirectUrl?.isNotEmpty ?? false)) {
      return;
    }
    try {
      final json = await _postEncrypted('${_baseUrl}getSettings');
      final s = json['settings']?['serverSettingsModel'];
      final lu = (s?['live_url'] ?? '').toString().trim();
      final ru = (s?['redirect_url'] ?? '').toString().trim();
      _liveUrl = lu.isNotEmpty ? lu : _fallbackLiveUrl;
      _redirectUrl = ru.isNotEmpty ? ru : _fallbackRedirectUrl;
    } catch (_) {
      _liveUrl ??= _fallbackLiveUrl;
      _redirectUrl ??= _fallbackRedirectUrl;
    }
  }

  static String _trimSlash(String s) =>
      s.endsWith('/') ? s.substring(0, s.length - 1) : s;

  static String _originReferer(String url, String fallback) {
    try {
      final u = Uri.parse(url);
      if (u.scheme.isNotEmpty && u.host.isNotEmpty) {
        final port = (u.hasPort && u.port != 80 && u.port != 443) ? ':${u.port}' : '';
        return '${u.scheme}://${u.host}$port/';
      }
    } catch (_) {}
    return fallback;
  }

  static Future<List<BuiltinCategory>> getCategories({bool force = false}) async {
    if (!force &&
        _catsCache != null &&
        _catsTs != null &&
        DateTime.now().difference(_catsTs!).inMinutes < 10) {
      return _catsCache!;
    }
    try {
      await _ensureSettings();
      final base = _trimSlash(_liveUrl!);
      final json = await _postEncrypted('$base/getliveTopics', {'type': 'tv'});
      final arr = json['live_topics'];
      final out = <BuiltinCategory>[];
      if (arr is List) {
        for (final item in arr) {
          if (item is! Map) continue;
          final id = (item['id_topic'] ?? '').toString().trim();
          final name = (item['name_topic'] ?? '').toString().trim();
          final logo = (item['img_url_topic'] ?? '').toString().trim();
          if (id.isNotEmpty && name.isNotEmpty) {
            out.add(BuiltinCategory(id: id, name: name, logo: logo));
          }
        }
      }
      if (out.isNotEmpty) {
        _catsCache = out;
        _catsTs = DateTime.now();
      }
      return out;
    } catch (e) {
      if (_catsCache != null && _catsCache!.isNotEmpty) return _catsCache!;
      throw Exception('تعذر جلب فئات القنوات: $e');
    }
  }

  static Future<List<BuiltinChannel>> getChannelsByTopic(
    String topicId, {
    bool force = false,
  }) async {
    if (!force && _channelsCache.containsKey(topicId)) {
      return _channelsCache[topicId]!;
    }
    await _ensureSettings();
    final base = _trimSlash(_liveUrl!);
    final json = await _postEncrypted(
      '$base/getLiveByTopic',
      {'type': 'tv', 'topic': topicId},
    );
    final arr = json['live'];
    final out = <BuiltinChannel>[];
    if (arr is List) {
      for (final item in arr) {
        if (item is! Map) continue;
        final id = (item['id_live'] ?? '').toString().trim();
        final name = (item['name'] ?? 'قناة').toString().trim();
        final logo = (item['img_url'] ?? '').toString().trim();
        if (id.isNotEmpty) {
          out.add(BuiltinChannel(
            id: id,
            name: name.isEmpty ? 'قناة' : name,
            logo: logo,
            categoryId: topicId,
          ));
        }
      }
    }
    _channelsCache[topicId] = out;
    return out;
  }

  static Future<List<BuiltinStreamSource>> getChannelSources(
    String channelId, {
    bool force = false,
  }) async {
    if (!force && _sourcesCache.containsKey(channelId)) {
      return _sourcesCache[channelId]!;
    }
    await _ensureSettings();
    final base = _trimSlash(_liveUrl!);
    final resp = await _postEncrypted(
      '$base/getLiveAllStreamsById',
      {'id': channelId},
    );
    final ch = resp['live'];
    if (ch is! Map) throw Exception('القناة غير متوفرة حالياً');

    final out = <BuiltinStreamSource>[];

    final mainUrl = (ch['url'] ?? '').toString().trim();
    final mainAgent = (ch['agent'] ?? '').toString().trim();
    if (mainUrl.isNotEmpty && mainAgent.isNotEmpty) {
      final parsed = _parseDescriptor(mainUrl, 'HD');
      if (parsed != null) {
        final src = await _resolveSingle(
          channelId: channelId,
          url: parsed.$1,
          agent: mainAgent,
          presetHeaders: parsed.$2,
          label: parsed.$3,
        );
        if (src != null) out.add(src);
      }
    }

    final backup = (ch['backup'] ?? '').toString().trim();
    if (backup.isNotEmpty) {
      for (final rawPart in backup.split('-;-')) {
        final part = rawPart.trim();
        if (part.isEmpty) continue;
        final seg = part.split(' -- ');
        if (seg.length < 2) continue;
        final parsed = _parseDescriptor(seg[0].trim(), 'احتياطي');
        if (parsed == null) continue;
        final src = await _resolveSingle(
          channelId: channelId,
          url: parsed.$1,
          agent: seg[1].trim(),
          presetHeaders: parsed.$2,
          label: parsed.$3,
        );
        if (src != null) out.add(src);
      }
    }

    if (out.isEmpty) {
      throw Exception('لا توجد مصادر بث متاحة لهذه القناة حالياً');
    }
    _sourcesCache[channelId] = out;
    return out;
  }

  static (String, Map<String, String>, String)? _parseDescriptor(
    String raw,
    String defaultLabel,
  ) {
    final t = raw.trim();
    if (!t.startsWith('{')) {
      return (t, <String, String>{}, defaultLabel);
    }
    try {
      final j = jsonDecode(t);
      if (j is! Map) return null;
      final url = (j['url'] ?? '').toString().trim();
      if (url.isEmpty || j.containsKey('returnFrom') || url.contains('youtube.com/@')) {
        return null;
      }
      final hdrs = <String, String>{};
      if (j['headers'] is Map) {
        (j['headers'] as Map).forEach((k, v) {
          final ck = k.toString().trim();
          final cv = v.toString().replaceAll('\r', '').replaceAll('\n', '').trim();
          if (ck.isNotEmpty && cv.isNotEmpty) hdrs[ck] = cv;
        });
      }
      final label = (j['description'] ?? defaultLabel).toString().trim();
      return (url, hdrs, label.isEmpty ? defaultLabel : label);
    } catch (_) {
      return null;
    }
  }

  static Future<BuiltinStreamSource?> _resolveSingle({
    required String channelId,
    required String url,
    required String agent,
    required Map<String, String> presetHeaders,
    required String label,
  }) async {
    final lowerUrl = url.toLowerCase();
    if (agent.toLowerCase() == 'double_redirect' ||
        lowerUrl.contains('ordernap.net') ||
        lowerUrl.contains('tossequip.net') ||
        lowerUrl.contains('quotarevival.net')) {
      if (!lowerUrl.startsWith('http')) return null;
      final hdrs = Map<String, String>.from(presetHeaders);
      hdrs.putIfAbsent('User-Agent', () => _playbackUa);
      hdrs.putIfAbsent('Referer', () => _originReferer(url, 'https://ordernap.net/'));
      return BuiltinStreamSource(label: label, url: url, headers: hdrs);
    }

    try {
      final rBase = _trimSlash(_redirectUrl!);
      final resp = await _postEncrypted(
        '$rBase/getLiveByRedirect',
        {'id': channelId, 'url': url, 'agent': agent},
      );
      final dataStr = (resp['data']?['url'] ?? '').toString().trim();
      if (dataStr.startsWith('{')) {
        final d = jsonDecode(dataStr);
        if (d is Map) {
          final fu = (d['url'] ?? '').toString().trim();
          if (fu.startsWith('http')) {
            final hdrs = Map<String, String>.from(presetHeaders);
            if (d['headers'] is Map) {
              (d['headers'] as Map).forEach((k, v) {
                final ck = k.toString().trim();
                final cv = v.toString().replaceAll('\r', '').replaceAll('\n', '').trim();
                if (ck.isNotEmpty && cv.isNotEmpty) hdrs[ck] = cv;
              });
            }
            hdrs.putIfAbsent('Referer', () => _originReferer(fu, ''));
            hdrs.putIfAbsent('User-Agent', () => _playbackUa);
            hdrs.removeWhere((_, v) => v.isEmpty);
            return BuiltinStreamSource(label: label, url: fu, headers: hdrs);
          }
        }
      }
      if (dataStr.startsWith('http')) {
        final hdrs = Map<String, String>.from(presetHeaders);
        final ref = _originReferer(dataStr, '');
        if (ref.isNotEmpty) hdrs.putIfAbsent('Referer', () => ref);
        hdrs.putIfAbsent('User-Agent', () => _playbackUa);
        return BuiltinStreamSource(label: label, url: dataStr, headers: hdrs);
      }
    } catch (_) {}

    if (lowerUrl.startsWith('http') && !lowerUrl.startsWith('http://.ls.')) {
      final hdrs = Map<String, String>.from(presetHeaders);
      if (agent.isNotEmpty && agent != 'redirect' && agent != 'advanced') {
        hdrs.putIfAbsent('User-Agent', () => agent);
      }
      return BuiltinStreamSource(label: label, url: url, headers: hdrs);
    }
    return null;
  }
}
