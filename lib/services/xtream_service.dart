import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/models.dart';
import 'dns_service.dart';

class XtreamService {
  XtreamService._();

  static const _headers = {
    'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15',
  };

  static String cleanServerUrl(String raw) {
    var s = raw.trim().replaceAll(RegExp(r'\s+'), '');
    if (s.isEmpty) return '';
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'http://$s';
    }
    return s.endsWith('/') ? s.substring(0, s.length - 1) : s;
  }

  /// Authenticates with an Xtream Codes server (with DNS failover) and returns expiry string if valid.
  static Future<String?> verifyLogin({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    final base = cleanServerUrl(serverUrl);
    if (base.isEmpty) return null;
    final u = Uri.encodeQueryComponent(username.trim());
    final p = Uri.encodeQueryComponent(password.trim());
    final candidates = DnsService.buildCandidateServers(base);

    for (final server in candidates) {
      final url = '$server/player_api.php?username=$u&password=$p';
      try {
        final res = await http
            .get(Uri.parse(url), headers: _headers)
            .timeout(const Duration(seconds: 10));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final json = jsonDecode(utf8.decode(res.bodyBytes));
          if (json is Map<String, dynamic> && json['user_info'] is Map) {
            final info = json['user_info'] as Map<String, dynamic>;
            final auth = info['auth'];
            if (auth == 0 || auth == '0') continue;
            await DnsService.saveWorkingServer(server);
            final exp = info['exp_date']?.toString();
            if (exp == null || exp.isEmpty || exp == 'null') return 'غير محدود';
            final ts = int.tryParse(exp);
            if (ts != null && ts > 0) {
              final dt = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
              return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
            }
            return exp;
          }
        }
      } catch (_) {}
    }
    return null;
  }

  static Future<dynamic> _getAction(
    AppPlaylistItem playlist,
    String action, {
    Map<String, String> extra = const {},
  }) async {
    final base = cleanServerUrl(playlist.serverUrl);
    final params = <String, String>{
      'username': playlist.username.trim(),
      'password': playlist.password.trim(),
      'action': action,
      ...extra,
    };
    final uri = Uri.parse('$base/player_api.php').replace(queryParameters: params);
    final res = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 25));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}');
    }
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  static Future<List<CategoryItem>> getLiveCategories(AppPlaylistItem playlist) async {
    final data = await _getAction(playlist, 'get_live_categories');
    if (data is! List) return [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(CategoryItem.fromJson)
        .toList();
  }

  static Future<List<LiveChannel>> getLiveStreams(
    AppPlaylistItem playlist, {
    String? categoryId,
  }) async {
    final extra = (categoryId != null && categoryId.isNotEmpty && categoryId != 'all')
        ? {'category_id': categoryId}
        : const <String, String>{};
    final data = await _getAction(playlist, 'get_live_streams', extra: extra);
    if (data is! List) return [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(LiveChannel.fromXtreamJson)
        .where((c) => c.id > 0 && c.name.isNotEmpty)
        .toList();
  }

  static Future<List<CategoryItem>> getVodCategories(AppPlaylistItem playlist) async {
    final data = await _getAction(playlist, 'get_vod_categories');
    if (data is! List) return [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(CategoryItem.fromJson)
        .toList();
  }

  static Future<List<VodItem>> getVodStreams(
    AppPlaylistItem playlist, {
    String? categoryId,
  }) async {
    final extra = (categoryId != null && categoryId.isNotEmpty && categoryId != 'all')
        ? {'category_id': categoryId}
        : const <String, String>{};
    final data = await _getAction(playlist, 'get_vod_streams', extra: extra);
    if (data is! List) return [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(VodItem.fromXtreamJson)
        .where((v) => v.id > 0 && v.name.isNotEmpty)
        .toList();
  }

  static Future<VodItem> enrichVodInfo(AppPlaylistItem playlist, VodItem item) async {
    try {
      final data = await _getAction(
        playlist,
        'get_vod_info',
        extra: {'vod_id': item.id.toString()},
      );
      if (data is Map<String, dynamic>) {
        final info = data['info'] is Map<String, dynamic>
            ? data['info'] as Map<String, dynamic>
            : const <String, dynamic>{};
        final movieData = data['movie_data'] is Map<String, dynamic>
            ? data['movie_data'] as Map<String, dynamic>
            : const <String, dynamic>{};
        return VodItem(
          id: item.id,
          name: item.name,
          poster: (info['movie_image'] ?? info['cover_big'] ?? item.poster).toString(),
          categoryId: item.categoryId,
          rating: (info['rating'] ?? item.rating).toString(),
          plot: (info['plot'] ?? info['description'] ?? item.plot).toString(),
          genre: (info['genre'] ?? item.genre).toString(),
          releaseDate: (info['releasedate'] ?? info['release_date'] ?? item.releaseDate).toString(),
          extension: (movieData['container_extension'] ?? item.extension).toString(),
        );
      }
    } catch (_) {}
    return item;
  }

  static Future<List<CategoryItem>> getSeriesCategories(AppPlaylistItem playlist) async {
    final data = await _getAction(playlist, 'get_series_categories');
    if (data is! List) return [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(CategoryItem.fromJson)
        .toList();
  }

  static Future<List<SeriesItem>> getSeries(
    AppPlaylistItem playlist, {
    String? categoryId,
  }) async {
    final extra = (categoryId != null && categoryId.isNotEmpty && categoryId != 'all')
        ? {'category_id': categoryId}
        : const <String, String>{};
    final data = await _getAction(playlist, 'get_series', extra: extra);
    if (data is! List) return [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(SeriesItem.fromXtreamJson)
        .where((s) => s.id > 0 && s.name.isNotEmpty)
        .toList();
  }

  static Future<SeriesDetails> getSeriesInfo(
    AppPlaylistItem playlist,
    SeriesItem item,
  ) async {
    final data = await _getAction(
      playlist,
      'get_series_info',
      extra: {'series_id': item.id.toString()},
    );
    final seasons = <int, List<EpisodeItem>>{};
    var backdrop = '';
    var cast = '';
    var director = '';

    if (data is Map<String, dynamic>) {
      final info = data['info'];
      if (info is Map<String, dynamic>) {
        final backdrops = info['backdrop_path'];
        if (backdrops is List && backdrops.isNotEmpty) {
          backdrop = backdrops.first.toString();
        }
        cast = (info['cast'] ?? '').toString();
        director = (info['director'] ?? '').toString();
      }
      final epsMap = data['episodes'];
      if (epsMap is Map) {
        epsMap.forEach((seasonKey, epList) {
          final seasonNum = int.tryParse(seasonKey.toString()) ?? 1;
          if (epList is List) {
            final parsed = <EpisodeItem>[];
            for (final ep in epList) {
              if (ep is! Map<String, dynamic>) continue;
              final epInfo = ep['info'] is Map<String, dynamic>
                  ? ep['info'] as Map<String, dynamic>
                  : const <String, dynamic>{};
              parsed.add(EpisodeItem(
                id: (ep['id'] ?? '').toString(),
                episodeNum: int.tryParse((ep['episode_num'] ?? '1').toString()) ?? 1,
                seasonNum: seasonNum,
                title: (ep['title'] ?? 'الحلقة ${ep['episode_num'] ?? 1}').toString(),
                extension: (ep['container_extension'] ?? 'mp4').toString(),
                duration: (epInfo['duration'] ?? '').toString(),
                plot: (epInfo['plot'] ?? '').toString(),
                thumbnail: (epInfo['movie_image'] ?? '').toString(),
              ));
            }
            if (parsed.isNotEmpty) seasons[seasonNum] = parsed;
          }
        });
      }
    }

    return SeriesDetails(
      item: item,
      backdrop: backdrop,
      cast: cast,
      director: director,
      seasons: seasons,
    );
  }

  /// HLS (.m3u8) is preferred on iOS because AVPlayer handles HLS natively with best stability.
  static String buildLiveUrl(AppPlaylistItem playlist, int streamId) {
    final base = cleanServerUrl(playlist.serverUrl);
    return '$base/live/${playlist.username.trim()}/${playlist.password.trim()}/$streamId.m3u8';
  }

  static String buildVodUrl(AppPlaylistItem playlist, int streamId, String ext) {
    final base = cleanServerUrl(playlist.serverUrl);
    final e = ext.trim().isEmpty ? 'mp4' : ext.trim();
    return '$base/movie/${playlist.username.trim()}/${playlist.password.trim()}/$streamId.$e';
  }

  static String buildEpisodeUrl(AppPlaylistItem playlist, String episodeId, String ext) {
    final base = cleanServerUrl(playlist.serverUrl);
    final e = ext.trim().isEmpty ? 'mp4' : ext.trim();
    return '$base/series/${playlist.username.trim()}/${playlist.password.trim()}/$episodeId.$e';
  }
}
