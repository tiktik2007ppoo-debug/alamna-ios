import 'dart:convert';

class AppPlaylistItem {
  final String id;
  final String name;
  final String username;
  final String password;
  final String serverUrl;
  final String expiryDate;
  final String codeValue;
  final bool isCentral;
  final String sourceUrl;
  final bool isLiveEnabled;
  final bool isMoviesEnabled;
  final bool isSeriesEnabled;
  final bool isAutoUpdateEnabled;
  final String rawJson;
  final String playlistType; // xtream | stalker | direct | m3u | drama | yacine | ostora | gntv | elahmad
  final String macAddress;
  final int vipListNumber;

  const AppPlaylistItem({
    required this.id,
    required this.name,
    this.username = '',
    this.password = '',
    this.serverUrl = '',
    this.expiryDate = 'غير محدود',
    this.codeValue = '',
    this.isCentral = false,
    this.sourceUrl = '',
    this.isLiveEnabled = true,
    this.isMoviesEnabled = true,
    this.isSeriesEnabled = true,
    this.isAutoUpdateEnabled = true,
    this.rawJson = '',
    this.playlistType = 'xtream',
    this.macAddress = '',
    this.vipListNumber = 0,
  });

  bool get isXtream => playlistType.toLowerCase() == 'xtream';
  bool get isStalker => playlistType.toLowerCase() == 'stalker';
  bool get isDirect => playlistType.toLowerCase() == 'direct';
  bool get isM3u => playlistType.toLowerCase() == 'm3u';
  bool get isBuiltin =>
      const {'drama', 'yacine', 'ostora', 'gntv', 'elahmad'}
          .contains(playlistType.toLowerCase());

  String get typeBadgeLabel {
    switch (playlistType.toLowerCase()) {
      case 'xtream':
        return 'Xtream';
      case 'stalker':
        return 'Stalker / MAG';
      case 'direct':
        return 'بث مباشر JSON';
      case 'm3u':
        return 'M3U';
      case 'drama':
        return 'باقة 1';
      case 'yacine':
        return 'باقة 2';
      case 'ostora':
        return 'باقة 3';
      case 'gntv':
        return 'باقة 4';
      case 'elahmad':
        return 'باقة 5';
      default:
        return playlistType.toUpperCase();
    }
  }

  AppPlaylistItem copyWith({
    String? id,
    String? name,
    String? username,
    String? password,
    String? serverUrl,
    String? expiryDate,
    String? codeValue,
    bool? isCentral,
    String? sourceUrl,
    bool? isLiveEnabled,
    bool? isMoviesEnabled,
    bool? isSeriesEnabled,
    bool? isAutoUpdateEnabled,
    String? rawJson,
    String? playlistType,
    String? macAddress,
    int? vipListNumber,
  }) {
    return AppPlaylistItem(
      id: id ?? this.id,
      name: name ?? this.name,
      username: username ?? this.username,
      password: password ?? this.password,
      serverUrl: serverUrl ?? this.serverUrl,
      expiryDate: expiryDate ?? this.expiryDate,
      codeValue: codeValue ?? this.codeValue,
      isCentral: isCentral ?? this.isCentral,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      isLiveEnabled: isLiveEnabled ?? this.isLiveEnabled,
      isMoviesEnabled: isMoviesEnabled ?? this.isMoviesEnabled,
      isSeriesEnabled: isSeriesEnabled ?? this.isSeriesEnabled,
      isAutoUpdateEnabled: isAutoUpdateEnabled ?? this.isAutoUpdateEnabled,
      rawJson: rawJson ?? this.rawJson,
      playlistType: playlistType ?? this.playlistType,
      macAddress: macAddress ?? this.macAddress,
      vipListNumber: vipListNumber ?? this.vipListNumber,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'username': username,
        'password': password,
        'serverUrl': serverUrl,
        'expiryDate': expiryDate,
        'codeValue': codeValue,
        'isCentral': isCentral,
        'sourceUrl': sourceUrl,
        'isLiveEnabled': isLiveEnabled,
        'isMoviesEnabled': isMoviesEnabled,
        'isSeriesEnabled': isSeriesEnabled,
        'isAutoUpdateEnabled': isAutoUpdateEnabled,
        'rawJson': rawJson,
        'playlistType': playlistType,
        'macAddress': macAddress,
        'vipListNumber': vipListNumber,
      };

  factory AppPlaylistItem.fromJson(Map<String, dynamic> json) {
    final raw = (json['rawJson'] ?? '').toString();
    var type = (json['playlistType'] ?? '').toString().trim().toLowerCase();
    var mac = (json['macAddress'] ?? '').toString().trim();

    if (type.isEmpty && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          if (decoded['type']?.toString().toLowerCase() == 'stalker' ||
              decoded.containsKey('portal')) {
            type = 'stalker';
            mac = (decoded['mac'] ?? mac).toString();
          } else if (decoded['groups'] is List) {
            type = 'direct';
          }
        }
      } catch (_) {}
    }
    if (type.isEmpty) type = 'xtream';

    return AppPlaylistItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'قائمتي').toString(),
      username: (json['username'] ?? '').toString(),
      password: (json['password'] ?? '').toString(),
      serverUrl: (json['serverUrl'] ?? '').toString(),
      expiryDate: (json['expiryDate'] ?? 'غير محدود').toString(),
      codeValue: (json['codeValue'] ?? '').toString(),
      isCentral: json['isCentral'] == true,
      sourceUrl: (json['sourceUrl'] ?? '').toString(),
      isLiveEnabled: json['isLiveEnabled'] != false,
      isMoviesEnabled: json['isMoviesEnabled'] != false,
      isSeriesEnabled: json['isSeriesEnabled'] != false,
      isAutoUpdateEnabled: json['isAutoUpdateEnabled'] != false,
      rawJson: raw,
      playlistType: type,
      macAddress: mac,
      vipListNumber: _parseInt(json['vipListNumber']),
    );
  }
}

class CategoryItem {
  final String id;
  final String name;

  const CategoryItem({required this.id, required this.name});

  factory CategoryItem.fromJson(Map<String, dynamic> json) => CategoryItem(
        id: (json['category_id'] ?? json['id'] ?? '').toString(),
        name: (json['category_name'] ?? json['title'] ?? json['name'] ?? 'غير مصنف')
            .toString()
            .trim(),
      );
}

class LiveChannel {
  final int id;
  final String name;
  final String logo;
  final String categoryId;
  final String? directUrl;
  final String? cmd;
  final Map<String, String> headers;

  const LiveChannel({
    required this.id,
    required this.name,
    this.logo = '',
    this.categoryId = '',
    this.directUrl,
    this.cmd,
    this.headers = const {},
  });

  factory LiveChannel.fromXtreamJson(Map<String, dynamic> json) => LiveChannel(
        id: _parseInt(json['stream_id']),
        name: (json['name'] ?? '').toString().trim(),
        logo: (json['stream_icon'] ?? '').toString().trim(),
        categoryId: (json['category_id'] ?? '').toString(),
      );
}

class VodItem {
  final int id;
  final String name;
  final String poster;
  final String categoryId;
  final String rating;
  final String plot;
  final String genre;
  final String releaseDate;
  final String extension;
  final String? directUrl;
  final String? cmd;

  const VodItem({
    required this.id,
    required this.name,
    this.poster = '',
    this.categoryId = '',
    this.rating = '',
    this.plot = '',
    this.genre = '',
    this.releaseDate = '',
    this.extension = 'mp4',
    this.directUrl,
    this.cmd,
  });

  factory VodItem.fromXtreamJson(Map<String, dynamic> json) => VodItem(
        id: _parseInt(json['stream_id']),
        name: (json['name'] ?? '').toString().trim(),
        poster: (json['stream_icon'] ?? json['cover'] ?? '').toString().trim(),
        categoryId: (json['category_id'] ?? '').toString(),
        rating: (json['rating'] ?? '').toString().trim(),
        plot: (json['plot'] ?? '').toString().trim(),
        genre: (json['genre'] ?? '').toString().trim(),
        releaseDate: (json['releaseDate'] ?? json['release_date'] ?? '').toString().trim(),
        extension: (json['container_extension'] ?? 'mp4').toString().trim(),
      );
}

class SeriesItem {
  final int id;
  final String name;
  final String cover;
  final String categoryId;
  final String rating;
  final String plot;
  final String genre;
  final String releaseDate;

  const SeriesItem({
    required this.id,
    required this.name,
    this.cover = '',
    this.categoryId = '',
    this.rating = '',
    this.plot = '',
    this.genre = '',
    this.releaseDate = '',
  });

  factory SeriesItem.fromXtreamJson(Map<String, dynamic> json) => SeriesItem(
        id: _parseInt(json['series_id']),
        name: (json['name'] ?? '').toString().trim(),
        cover: (json['cover'] ?? '').toString().trim(),
        categoryId: (json['category_id'] ?? '').toString(),
        rating: (json['rating'] ?? '').toString().trim(),
        plot: (json['plot'] ?? '').toString().trim(),
        genre: (json['genre'] ?? '').toString().trim(),
        releaseDate: (json['releaseDate'] ?? json['release_date'] ?? '').toString().trim(),
      );
}

class EpisodeItem {
  final String id;
  final int episodeNum;
  final int seasonNum;
  final String title;
  final String extension;
  final String duration;
  final String plot;
  final String thumbnail;

  const EpisodeItem({
    required this.id,
    required this.episodeNum,
    required this.seasonNum,
    required this.title,
    this.extension = 'mp4',
    this.duration = '',
    this.plot = '',
    this.thumbnail = '',
  });
}

class SeriesDetails {
  final SeriesItem item;
  final String backdrop;
  final String cast;
  final String director;
  final Map<int, List<EpisodeItem>> seasons;

  const SeriesDetails({
    required this.item,
    this.backdrop = '',
    this.cast = '',
    this.director = '',
    this.seasons = const {},
  });
}

class WeatherInfo {
  final String city;
  final String currentTemp;
  final String tomorrowTemp;
  final bool isSunny;

  const WeatherInfo({
    required this.city,
    required this.currentTemp,
    required this.tomorrowTemp,
    this.isSunny = true,
  });
}

class FavoriteItem {
  final String id;
  final String type; // live | movie | series
  final String title;
  final String image;
  final String streamUrl;
  final String extraJson;
  final int addedAt;

  const FavoriteItem({
    required this.id,
    required this.type,
    required this.title,
    this.image = '',
    this.streamUrl = '',
    this.extraJson = '',
    this.addedAt = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'image': image,
        'streamUrl': streamUrl,
        'extraJson': extraJson,
        'addedAt': addedAt,
      };

  factory FavoriteItem.fromJson(Map<String, dynamic> json) => FavoriteItem(
        id: (json['id'] ?? '').toString(),
        type: (json['type'] ?? 'live').toString(),
        title: (json['title'] ?? '').toString(),
        image: (json['image'] ?? '').toString(),
        streamUrl: (json['streamUrl'] ?? '').toString(),
        extraJson: (json['extraJson'] ?? '').toString(),
        addedAt: _parseInt(json['addedAt']),
      );
}

class WatchHistoryItem {
  final String id;
  final String type; // live | movie | episode
  final String title;
  final String subtitle;
  final String image;
  final String streamUrl;
  final int positionMs;
  final int durationMs;
  final int updatedAt;

  const WatchHistoryItem({
    required this.id,
    required this.type,
    required this.title,
    this.subtitle = '',
    this.image = '',
    required this.streamUrl,
    this.positionMs = 0,
    this.durationMs = 0,
    this.updatedAt = 0,
  });

  double get progress =>
      durationMs > 0 ? (positionMs / durationMs).clamp(0.0, 1.0) : 0.0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'subtitle': subtitle,
        'image': image,
        'streamUrl': streamUrl,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'updatedAt': updatedAt,
      };

  factory WatchHistoryItem.fromJson(Map<String, dynamic> json) => WatchHistoryItem(
        id: (json['id'] ?? '').toString(),
        type: (json['type'] ?? 'movie').toString(),
        title: (json['title'] ?? '').toString(),
        subtitle: (json['subtitle'] ?? '').toString(),
        image: (json['image'] ?? '').toString(),
        streamUrl: (json['streamUrl'] ?? '').toString(),
        positionMs: _parseInt(json['positionMs']),
        durationMs: _parseInt(json['durationMs']),
        updatedAt: _parseInt(json['updatedAt']),
      );
}

int _parseInt(dynamic v) {
  if (v is int) return v;
  if (v is double) return v.toInt();
  if (v is String) return int.tryParse(v.trim()) ?? 0;
  return 0;
}
