import 'dart:convert';
import 'package:uuid/uuid.dart';
import '../core/models.dart';
import '../core/storage_service.dart';
import 'cloudflare_client.dart';

class DirectGroup {
  final String id;
  final String title;
  final List<LiveChannel> channels;

  const DirectGroup({
    required this.id,
    required this.title,
    required this.channels,
  });
}

class PlaylistService {
  PlaylistService._();
  static const _uuid = Uuid();

  static const Set<String> builtinTypes = {
    'drama',
    'yacine',
    'ostora',
    'gntv',
    'elahmad',
  };

  /// Default built-in lists matching Android `CentralPlaylistManager.defaultBuiltinPlaylists()`.
  static List<AppPlaylistItem> defaultBuiltinPlaylists() => const [
        AppPlaylistItem(
          id: 'builtin_1',
          name: 'باقة | عالمنا بلص 1',
          username: 'drama_user',
          expiryDate: 'مباشر',
          codeValue: 'BUILTIN_1',
          isCentral: true,
          playlistType: 'drama',
          vipListNumber: 1,
        ),
        AppPlaylistItem(
          id: 'builtin_2',
          name: 'باقة | عالمنا بلص 2',
          username: 'ayman_user',
          expiryDate: 'مباشر',
          codeValue: 'BUILTIN_2',
          isCentral: true,
          playlistType: 'yacine',
          isMoviesEnabled: false,
          isSeriesEnabled: false,
          vipListNumber: 2,
        ),
        AppPlaylistItem(
          id: 'builtin_3',
          name: 'باقة | عالمنا بلص 3',
          username: 'ostora_user',
          expiryDate: 'مباشر',
          codeValue: 'BUILTIN_3',
          isCentral: true,
          playlistType: 'ostora',
          vipListNumber: 3,
        ),
        AppPlaylistItem(
          id: 'builtin_4',
          name: 'باقة | عالمنا بلص 4',
          username: 'gntv_user',
          expiryDate: 'مباشر',
          codeValue: 'BUILTIN_4',
          isCentral: true,
          playlistType: 'gntv',
          vipListNumber: 4,
        ),
        AppPlaylistItem(
          id: 'builtin_5',
          name: 'باقة | عالمنا بلص 5',
          username: 'elahmad_user',
          expiryDate: 'مباشر',
          codeValue: 'BUILTIN_5',
          isCentral: true,
          playlistType: 'elahmad',
          isMoviesEnabled: false,
          isSeriesEnabled: false,
          vipListNumber: 0,
        ),
      ];

  /// Returns all playlists (central + built-in + user manual playlists).
  static Future<List<AppPlaylistItem>> getAllPlaylists() async {
    final central = await StorageService.instance.getCentralPlaylists();
    final manual = await StorageService.instance.getManualPlaylists();
    final hasBuiltins = central.any((p) => p.isBuiltin);
    final effectiveCentral = hasBuiltins
        ? central
        : [...defaultBuiltinPlaylists(), ...central];
    final seen = <String>{};
    final out = <AppPlaylistItem>[];
    for (final p in [...effectiveCentral, ...manual]) {
      if (seen.add(p.id)) out.add(p);
    }
    return out;
  }

  /// Syncs `playlists.json` from Cloudflare Pages and downloads each valid playlist JSON.
  static Future<List<AppPlaylistItem>> syncCentralPlaylists({
    bool forceRefresh = false,
  }) async {
    final body = await CloudflareClient.fetchFile(
      'playlists.json',
      forceRefresh: forceRefresh,
    );
    if (body == null || body.isEmpty) {
      return await StorageService.instance.getCentralPlaylists();
    }

    try {
      final root = jsonDecode(body);
      if (root is! Map<String, dynamic> || root['playlists'] is! List) {
        return await StorageService.instance.getCentralPlaylists();
      }

      final arr = root['playlists'] as List<dynamic>;
      final valid = <AppPlaylistItem>[];
      final seen = <String>{};

      for (final entry in arr) {
        if (entry is! Map<String, dynamic>) continue;
        final enabled = entry['enabled'] != false;
        if (!enabled) continue;

        final id = (entry['id'] ?? '').toString().trim().toLowerCase();
        final name = (entry['name'] ?? id.toUpperCase()).toString().trim();
        final file = (entry['file'] ?? '').toString().trim();
        final builtinType = (entry['builtin'] ?? '').toString().trim().toLowerCase();

        if (id.isEmpty || !seen.add(id)) continue;

        if (builtinType.isNotEmpty && builtinTypes.contains(builtinType)) {
          final hasVod = builtinType == 'drama' ||
              builtinType == 'ostora' ||
              builtinType == 'gntv';
          valid.add(AppPlaylistItem(
            id: id,
            name: name,
            username: '${builtinType}_user',
            expiryDate: 'مباشر',
            codeValue: id.toUpperCase(),
            isCentral: true,
            isLiveEnabled: true,
            isMoviesEnabled: hasVod,
            isSeriesEnabled: hasVod,
            playlistType: builtinType,
            vipListNumber: entry['vip_list'] is int
                ? entry['vip_list'] as int
                : (builtinType == 'drama'
                    ? 1
                    : builtinType == 'yacine'
                        ? 2
                        : builtinType == 'ostora'
                            ? 3
                            : builtinType == 'gntv'
                                ? 4
                                : 0),
          ));
          continue;
        }

        if (file.isEmpty) continue;

        final fileContent = await CloudflareClient.fetchFile(
          file,
          forceRefresh: forceRefresh,
        );
        if (fileContent == null || fileContent.isEmpty) continue;

        final item = parsePlaylistPayload(
          id: id,
          name: name,
          rawJson: fileContent,
          sourceUrl: CloudflareClient.buildUrl(file),
          isCentral: true,
        );
        if (item != null) valid.add(item);
      }

      await StorageService.instance.saveCentralPlaylists(valid);
      return valid;
    } catch (_) {
      return await StorageService.instance.getCentralPlaylists();
    }
  }

  /// Parses an Xtream, Stalker, or Direct JSON payload into an [AppPlaylistItem].
  static AppPlaylistItem? parsePlaylistPayload({
    required String id,
    required String name,
    required String rawJson,
    String sourceUrl = '',
    bool isCentral = false,
  }) {
    try {
      final trimmed = CloudflareClient.cleanContent(rawJson);
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) return null;

      // Direct JSON channels format
      if (decoded['groups'] is List) {
        return AppPlaylistItem(
          id: id,
          name: name,
          expiryDate: (decoded['expiry'] ?? decoded['expiryDate'] ?? 'مباشر').toString(),
          isCentral: isCentral,
          sourceUrl: sourceUrl,
          isLiveEnabled: true,
          isMoviesEnabled: false,
          isSeriesEnabled: false,
          rawJson: trimmed,
          playlistType: 'direct',
        );
      }

      // Stalker / MAG format
      if (decoded['type']?.toString().toLowerCase() == 'stalker' ||
          decoded.containsKey('portal')) {
        final portal = (decoded['portal'] ?? decoded['url'] ?? decoded['serverUrl'] ?? '')
            .toString()
            .trim();
        final mac = (decoded['mac'] ?? '').toString().trim();
        if (portal.isEmpty || mac.isEmpty) return null;
        return AppPlaylistItem(
          id: id,
          name: name,
          serverUrl: portal,
          username: mac,
          macAddress: mac,
          expiryDate: (decoded['expiry'] ?? decoded['expiryDate'] ?? 'غير محدود').toString(),
          isCentral: isCentral,
          sourceUrl: sourceUrl,
          rawJson: trimmed,
          playlistType: 'stalker',
        );
      }

      // Xtream Codes format
      final server = (decoded['server'] ??
              decoded['serverUrl'] ??
              decoded['host'] ??
              decoded['url'] ??
              '')
          .toString()
          .trim();
      final user = (decoded['username'] ?? decoded['user'] ?? '').toString().trim();
      final pass = (decoded['password'] ?? decoded['pass'] ?? '').toString().trim();
      if (server.isEmpty || user.isEmpty) return null;

      return AppPlaylistItem(
        id: id,
        name: name,
        serverUrl: server,
        username: user,
        password: pass,
        expiryDate: (decoded['expiry'] ?? decoded['expiryDate'] ?? 'غير محدود').toString(),
        isCentral: isCentral,
        sourceUrl: sourceUrl,
        isLiveEnabled: decoded['isLiveEnabled'] != false,
        isMoviesEnabled: decoded['isMoviesEnabled'] != false,
        isSeriesEnabled: decoded['isSeriesEnabled'] != false,
        rawJson: trimmed,
        playlistType: 'xtream',
      );
    } catch (_) {
      return null;
    }
  }

  static Future<AppPlaylistItem> addManualPlaylist(AppPlaylistItem item) async {
    final list = await StorageService.instance.getManualPlaylists();
    final withId = item.id.isEmpty
        ? item.copyWith(id: 'manual_${_uuid.v4().substring(0, 8)}', isCentral: false)
        : item.copyWith(isCentral: false);
    list.removeWhere((e) => e.id == withId.id);
    list.insert(0, withId);
    await StorageService.instance.saveManualPlaylists(list);
    return withId;
  }

  static Future<void> deleteManualPlaylist(String id) async {
    final list = await StorageService.instance.getManualPlaylists();
    list.removeWhere((e) => e.id == id);
    await StorageService.instance.saveManualPlaylists(list);
  }

  /// Parses Direct JSON groups & channels.
  static List<DirectGroup> parseDirectGroups(String rawJson) {
    try {
      final decoded = jsonDecode(CloudflareClient.cleanContent(rawJson));
      if (decoded is! Map<String, dynamic> || decoded['groups'] is! List) return [];
      final arr = decoded['groups'] as List<dynamic>;
      final groups = <DirectGroup>[];
      var channelId = 1;

      for (var i = 0; i < arr.length; i++) {
        final g = arr[i];
        if (g is! Map<String, dynamic>) continue;
        final title = (g['group_title'] ?? g['title'] ?? g['name'] ?? 'مجموعة ${i + 1}')
            .toString()
            .trim();
        final catId = 'dir_cat_$i';
        final rawChannels = (g['channels'] is List) ? g['channels'] as List<dynamic> : [];
        final channels = <LiveChannel>[];

        for (final ch in rawChannels) {
          if (ch is! Map<String, dynamic>) continue;
          final name = (ch['name'] ?? ch['tvg_name'] ?? '').toString().trim();
          final url = (ch['url'] ?? '').toString().trim();
          if (name.isEmpty || url.isEmpty) continue;
          final logo = (ch['tvg_logo'] ?? ch['logo'] ?? '').toString().trim();
          final headers = <String, String>{};
          if (ch['headers'] is Map) {
            (ch['headers'] as Map).forEach((k, v) {
              headers[k.toString()] = v.toString();
            });
          }
          channels.add(LiveChannel(
            id: channelId++,
            name: name,
            logo: logo,
            categoryId: catId,
            directUrl: url,
            headers: headers,
          ));
        }

        if (channels.isNotEmpty) {
          groups.add(DirectGroup(id: catId, title: title, channels: channels));
        }
      }
      return groups;
    } catch (_) {
      return [];
    }
  }
}
