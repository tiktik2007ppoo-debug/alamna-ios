import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import '../core/models.dart';

/// Stalker / Ministra MAG Portal client (handshake, live categories, channels, create_link).
class StalkerService {
  StalkerService._();

  static const String _magUa =
      'Mozilla/5.0 (QtEmbedded; U; Linux; C) AppleWebKit/533.3 (KHTML, like Gecko) MAG200 stbapp ver: 2 rev: 250 Safari/533.3';

  static String? _cachedToken;
  static String _cachedPortal = '';
  static String _cachedMac = '';

  static String _cleanPortal(String raw) {
    var u = raw.trim().replaceAll(RegExp(r'\s+'), '');
    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      u = 'http://$u';
    }
    return u.endsWith('/') ? u.substring(0, u.length - 1) : u;
  }

  static String _loadPhpUrl(String portal) {
    final clean = _cleanPortal(portal);
    if (clean.endsWith('/server/load.php')) return clean;
    if (clean.endsWith('/c')) return '$clean/server/load.php';
    return '$clean/c/server/load.php';
  }

  static Map<String, String> _headers(String mac, {String? token}) {
    final encodedMac = Uri.encodeComponent(mac);
    final h = <String, String>{
      'User-Agent': _magUa,
      'X-User-Agent': 'Model: MAG250; Link: Ethernet',
      'Cookie': 'mac=$encodedMac; stb_lang=en; timezone=GMT',
    };
    if (token != null && token.isNotEmpty) {
      h['Authorization'] = 'Bearer $token';
    }
    return h;
  }

  static String _hash(String s) =>
      sha256.convert(utf8.encode(s)).toString().substring(0, 32).toUpperCase();

  static Future<String?> handshake(String portal, String mac) async {
    final cleanP = _cleanPortal(portal);
    if (_cachedToken != null &&
        _cachedPortal == cleanP &&
        _cachedMac == mac.trim()) {
      return _cachedToken;
    }

    final sn = mac.replaceAll(':', '').toUpperCase().padRight(13, '0').substring(0, 13);
    final uri = Uri.parse(_loadPhpUrl(cleanP)).replace(queryParameters: {
      'type': 'stb',
      'action': 'handshake',
      'token': '',
      'JsHttpRequest': '1-xml',
    });

    try {
      final res = await http
          .get(uri, headers: _headers(mac))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final json = jsonDecode(utf8.decode(res.bodyBytes));
        final token = json?['js']?['token']?.toString();
        if (token != null && token.isNotEmpty) {
          _cachedToken = token;
          _cachedPortal = cleanP;
          _cachedMac = mac.trim();
          // Warm up profile call quietly
          final profileUri = Uri.parse(_loadPhpUrl(cleanP)).replace(queryParameters: {
            'type': 'stb',
            'action': 'get_profile',
            'hd': '1',
            'sn': sn,
            'device_id': _hash('DEVICE_ID_$mac'),
            'signature': _hash('SIGNATURE_$mac'),
            'JsHttpRequest': '1-xml',
          });
          http.get(profileUri, headers: _headers(mac, token: token)).ignore();
          return token;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<List<CategoryItem>> getLiveCategories(AppPlaylistItem p) async {
    final token = await handshake(p.serverUrl, p.macAddress.isNotEmpty ? p.macAddress : p.username);
    if (token == null) return [];
    final uri = Uri.parse(_loadPhpUrl(p.serverUrl)).replace(queryParameters: {
      'type': 'itv',
      'action': 'get_genres',
      'JsHttpRequest': '1-xml',
    });
    final res = await http.get(uri, headers: _headers(p.macAddress, token: token)).timeout(const Duration(seconds: 20));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    final list = data?['js'];
    if (list is! List) return [];
    return list
        .whereType<Map<String, dynamic>>()
        .map((e) => CategoryItem(
              id: (e['id'] ?? '').toString(),
              name: (e['title'] ?? e['alias'] ?? 'عام').toString(),
            ))
        .where((c) => c.id.isNotEmpty && c.id != '*')
        .toList();
  }

  static Future<List<LiveChannel>> getLiveChannels(AppPlaylistItem p, {String? categoryId}) async {
    final mac = p.macAddress.isNotEmpty ? p.macAddress : p.username;
    final token = await handshake(p.serverUrl, mac);
    if (token == null) return [];
    final uri = Uri.parse(_loadPhpUrl(p.serverUrl)).replace(queryParameters: {
      'type': 'itv',
      'action': 'get_all_channels',
      'JsHttpRequest': '1-xml',
    });
    final res = await http.get(uri, headers: _headers(mac, token: token)).timeout(const Duration(seconds: 25));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    final list = data?['js']?['data'];
    if (list is! List) return [];
    return list
        .whereType<Map<String, dynamic>>()
        .where((e) =>
            categoryId == null ||
            categoryId.isEmpty ||
            categoryId == 'all' ||
            e['tv_genre_id']?.toString() == categoryId)
        .map((e) => LiveChannel(
              id: int.tryParse((e['id'] ?? '0').toString()) ?? 0,
              name: (e['name'] ?? '').toString().trim(),
              logo: (e['logo'] ?? '').toString().trim(),
              categoryId: (e['tv_genre_id'] ?? '').toString(),
              cmd: (e['cmd'] ?? '').toString(),
            ))
        .where((c) => c.name.isNotEmpty)
        .toList();
  }

  static Future<String?> createLiveLink(AppPlaylistItem p, String cmd) async {
    final mac = p.macAddress.isNotEmpty ? p.macAddress : p.username;
    final token = await handshake(p.serverUrl, mac);
    if (token == null) return null;
    final uri = Uri.parse(_loadPhpUrl(p.serverUrl)).replace(queryParameters: {
      'type': 'itv',
      'action': 'create_link',
      'cmd': cmd,
      'JsHttpRequest': '1-xml',
    });
    try {
      final res = await http.get(uri, headers: _headers(mac, token: token)).timeout(const Duration(seconds: 12));
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      var link = data?['js']?['cmd']?.toString() ?? '';
      if (link.contains('http')) {
        link = link.substring(link.indexOf('http')).trim();
        return link;
      }
    } catch (_) {}
    return null;
  }
}
