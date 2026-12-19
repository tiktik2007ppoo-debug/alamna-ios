import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'theme.dart';

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  SharedPreferences? _prefs;

  static const _kActivePlaylist = 'active_playlist_json';
  static const _kManualPlaylists = 'manual_playlists_json';
  static const _kCentralPlaylists = 'central_playlists_json';
  static const _kFavorites = 'favorites_json';
  static const _kWatchHistory = 'watch_history_json';
  static const _kIs12Hour = 'is_12_hour_clock';
  static const _kThemeMode = 'app_ui_theme_v2';
  static const _kColorPalette = 'launcher_color_palette';
  static const _kShowClock = 'launcher_show_clock';
  static const _kShowWeather = 'launcher_show_weather';
  static const _kShowContinueWatching = 'launcher_show_media_sliders';
  static const _kDownloads = 'offline_downloads_json';
  static const _kParentalPin = 'parental_pin';
  static const _kParentalEnabled = 'parental_enabled';
  static const _kCfContentPrefix = 'cf_content_';
  static const _kCfEtagPrefix = 'cf_etag_';

  Future<SharedPreferences> get prefs async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<void> init() async {
    await prefs;
  }

  // ── Session ─────────────────────────────────────────────────────────────
  Future<AppPlaylistItem?> getActivePlaylist() async {
    final p = await prefs;
    final raw = p.getString(_kActivePlaylist);
    if (raw == null || raw.isEmpty) return null;
    try {
      return AppPlaylistItem.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> setActivePlaylist(AppPlaylistItem item) async {
    final p = await prefs;
    await p.setString(_kActivePlaylist, jsonEncode(item.toJson()));
  }

  Future<void> clearActivePlaylist() async {
    final p = await prefs;
    await p.remove(_kActivePlaylist);
  }

  // ── Manual & Central Playlists ──────────────────────────────────────────
  Future<List<AppPlaylistItem>> getManualPlaylists() async {
    final p = await prefs;
    final raw = p.getString(_kManualPlaylists);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(AppPlaylistItem.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveManualPlaylists(List<AppPlaylistItem> items) async {
    final p = await prefs;
    await p.setString(
      _kManualPlaylists,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<AppPlaylistItem>> getCentralPlaylists() async {
    final p = await prefs;
    final raw = p.getString(_kCentralPlaylists);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(AppPlaylistItem.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCentralPlaylists(List<AppPlaylistItem> items) async {
    final p = await prefs;
    await p.setString(
      _kCentralPlaylists,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  // ── Favorites ───────────────────────────────────────────────────────────
  Future<List<FavoriteItem>> getFavorites() async {
    final p = await prefs;
    final raw = p.getString(_kFavorites);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(FavoriteItem.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> isFavorite(String id, String type) async {
    final favs = await getFavorites();
    return favs.any((f) => f.id == id && f.type == type);
  }

  Future<bool> toggleFavorite(FavoriteItem item) async {
    final favs = await getFavorites();
    final idx = favs.indexWhere((f) => f.id == item.id && f.type == item.type);
    final added = idx < 0;
    if (added) {
      favs.insert(0, item);
    } else {
      favs.removeAt(idx);
    }
    final p = await prefs;
    await p.setString(
      _kFavorites,
      jsonEncode(favs.map((e) => e.toJson()).toList()),
    );
    return added;
  }

  // ── Watch History / Continue Watching ───────────────────────────────────
  Future<List<WatchHistoryItem>> getWatchHistory() async {
    final p = await prefs;
    final raw = p.getString(_kWatchHistory);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(WatchHistoryItem.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveWatchHistory(WatchHistoryItem item) async {
    final list = await getWatchHistory();
    list.removeWhere((e) => e.id == item.id && e.type == item.type);
    list.insert(0, item);
    final trimmed = list.take(40).toList();
    final p = await prefs;
    await p.setString(
      _kWatchHistory,
      jsonEncode(trimmed.map((e) => e.toJson()).toList()),
    );
  }

  Future<int?> getSavedPositionMs(String id, String type) async {
    final list = await getWatchHistory();
    for (final e in list) {
      if (e.id == id && e.type == type && e.positionMs > 5000) {
        return e.positionMs;
      }
    }
    return null;
  }

  // ── Settings ────────────────────────────────────────────────────────────
  Future<bool> is12HourClock() async => (await prefs).getBool(_kIs12Hour) ?? true;
  Future<void> set12HourClock(bool val) async => (await prefs).setBool(_kIs12Hour, val);

  Future<AppThemeModeType> getThemeMode() async {
    final raw = (await prefs).getString(_kThemeMode) ?? 'bentoRed';
    switch (raw) {
      case 'modern':
        return AppThemeModeType.modern;
      case 'tvLauncher':
      case 'tv_launcher':
      case 'classicRed':
      case 'classic_red':
        return AppThemeModeType.tvLauncher;
      default:
        return AppThemeModeType.bentoRed;
    }
  }

  Future<void> setThemeMode(AppThemeModeType mode) async {
    await (await prefs).setString(_kThemeMode, mode.name);
  }

  Future<AppColorPalette> getColorPalette() async {
    final raw = (await prefs).getString(_kColorPalette) ?? 'classicRed';
    return raw == 'modernBlue' || raw == 'modern_blue'
        ? AppColorPalette.modernBlue
        : AppColorPalette.classicRed;
  }

  Future<void> setColorPalette(AppColorPalette palette) async {
    await (await prefs).setString(_kColorPalette, palette.name);
  }

  Future<bool> getShowClock() async => (await prefs).getBool(_kShowClock) ?? true;
  Future<void> setShowClock(bool v) async => (await prefs).setBool(_kShowClock, v);

  Future<bool> getShowWeather() async => (await prefs).getBool(_kShowWeather) ?? true;
  Future<void> setShowWeather(bool v) async => (await prefs).setBool(_kShowWeather, v);

  Future<bool> getShowContinueWatching() async =>
      (await prefs).getBool(_kShowContinueWatching) ?? true;
  Future<void> setShowContinueWatching(bool v) async =>
      (await prefs).setBool(_kShowContinueWatching, v);

  Future<List<Map<String, dynamic>>> getDownloads() async {
    final raw = (await prefs).getString(_kDownloads);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveDownloads(List<Map<String, dynamic>> items) async {
    await (await prefs).setString(_kDownloads, jsonEncode(items));
  }

  Future<bool> isParentalEnabled() async =>
      (await prefs).getBool(_kParentalEnabled) ?? false;

  Future<String> getParentalPin() async =>
      (await prefs).getString(_kParentalPin) ?? '';

  Future<void> setParentalPin(String pin, {required bool enabled}) async {
    final p = await prefs;
    await p.setString(_kParentalPin, pin);
    await p.setBool(_kParentalEnabled, enabled && pin.isNotEmpty);
  }

  // ── Cloudflare Cache ────────────────────────────────────────────────────
  Future<void> cacheCloudflareFile(String name, String content, String? etag) async {
    final p = await prefs;
    await p.setString('$_kCfContentPrefix$name', content);
    if (etag != null && etag.isNotEmpty) {
      await p.setString('$_kCfEtagPrefix$name', etag);
    }
  }

  Future<String?> getCachedCloudflareContent(String name) async {
    return (await prefs).getString('$_kCfContentPrefix$name');
  }

  Future<String?> getCachedCloudflareEtag(String name) async {
    return (await prefs).getString('$_kCfEtagPrefix$name');
  }

  Future<void> clearCache() async {
    final p = await prefs;
    final keys = p.getKeys().where((k) =>
        k.startsWith(_kCfContentPrefix) ||
        k.startsWith(_kCfEtagPrefix) ||
        k == _kWatchHistory).toList();
    for (final k in keys) {
      await p.remove(k);
    }
  }
}
