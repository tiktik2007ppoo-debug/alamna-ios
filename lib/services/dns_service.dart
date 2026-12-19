import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'cloudflare_client.dart';

class DnsServerItem {
  final String id;
  final String url;
  final String label;
  final bool enabled;

  const DnsServerItem({
    required this.id,
    required this.url,
    this.label = '',
    this.enabled = true,
  });
}

/// Pure-Dart port of `DnsDiscoveryManager` (`dns.json` from Cloudflare Pages).
/// Discovers active DNS mirrors and caches the fastest working server for failover.
class DnsService {
  DnsService._();

  static const String _dnsFile = 'dns.json';
  static const String _kWorkingServer = 'dns_cached_working_server';

  static List<DnsServerItem> _servers = [];
  static String? _cachedWorkingServer;

  static List<DnsServerItem> get servers => List.unmodifiable(_servers);
  static String? get workingServer => _cachedWorkingServer;

  static String cleanUrl(String raw) {
    var u = raw.replaceAll(RegExp(r'\s+'), '').trim();
    if (u.isEmpty) return '';
    if (!u.toLowerCase().startsWith('http://') &&
        !u.toLowerCase().startsWith('https://')) {
      u = 'http://$u';
    }
    return u.endsWith('/') ? u.substring(0, u.length - 1) : u;
  }

  static Future<void> loadCached() async {
    final p = await SharedPreferences.getInstance();
    final w = p.getString(_kWorkingServer);
    if (w != null && w.isNotEmpty) _cachedWorkingServer = cleanUrl(w);
  }

  static Future<void> saveWorkingServer(String server) async {
    final cleaned = cleanUrl(server);
    if (cleaned.isEmpty) return;
    _cachedWorkingServer = cleaned;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kWorkingServer, cleaned);
  }

  static Future<List<DnsServerItem>> syncDnsConfig({bool force = false}) async {
    await loadCached();
    final raw = await CloudflareClient.fetchFile(_dnsFile, forceRefresh: force);
    if (raw == null || raw.isEmpty) return _servers;
    try {
      final decoded = jsonDecode(raw);
      dynamic arr;
      if (decoded is List) {
        arr = decoded;
      } else if (decoded is Map) {
        final sys = decoded['dns_system'] ?? decoded['dns'] ?? decoded;
        arr = sys is Map ? (sys['servers'] ?? sys['list'] ?? []) : [];
      }
      final parsed = <DnsServerItem>[];
      if (arr is List) {
        for (var i = 0; i < arr.length; i++) {
          final item = arr[i];
          if (item is String) {
            final u = cleanUrl(item);
            if (u.isNotEmpty) {
              parsed.add(DnsServerItem(id: 'dns_$i', url: u, label: u));
            }
          } else if (item is Map) {
            final rawUrl = (item['url'] ??
                    item['server'] ??
                    item['host'] ??
                    item['server_url'] ??
                    item['dns'] ??
                    item['domain'] ??
                    item['address'] ??
                    '')
                .toString();
            final u = cleanUrl(rawUrl);
            final enabled = item['enabled'] != false;
            if (u.isNotEmpty) {
              parsed.add(DnsServerItem(
                id: (item['id'] ?? 'dns_$i').toString(),
                url: u,
                label: (item['label'] ?? item['name'] ?? u).toString(),
                enabled: enabled,
              ));
            }
          }
        }
      }
      _servers = parsed;
      if (_cachedWorkingServer != null &&
          !parsed.any((s) => s.enabled && s.url == _cachedWorkingServer)) {
        _cachedWorkingServer = null;
        final p = await SharedPreferences.getInstance();
        await p.remove(_kWorkingServer);
      }
    } catch (_) {}
    return _servers;
  }

  /// Returns candidate Xtream base URLs starting with cached working DNS,
  /// then the requested server, then all enabled DNS mirrors.
  static List<String> buildCandidateServers(String requested) {
    final out = <String>[];
    void add(String? raw) {
      if (raw == null || raw.isEmpty) return;
      final c = cleanUrl(raw);
      if (c.isNotEmpty && !out.contains(c)) out.add(c);
    }

    add(_cachedWorkingServer);
    add(requested);
    for (final s in _servers) {
      if (s.enabled) add(s.url);
    }
    return out;
  }

  static Future<String?> probeFastestWorking() async {
    final enabled = _servers.where((s) => s.enabled).toList();
    for (final srv in enabled) {
      try {
        final res = await http
            .head(Uri.parse(srv.url))
            .timeout(const Duration(seconds: 4));
        if (res.statusCode > 0 && res.statusCode < 500) {
          await saveWorkingServer(srv.url);
          return srv.url;
        }
      } catch (_) {}
    }
    return _cachedWorkingServer;
  }
}
