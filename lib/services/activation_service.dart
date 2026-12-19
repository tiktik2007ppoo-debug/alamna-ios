import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloudflare_client.dart';

class ActivationCodeEntry {
  final String code;
  final String name;
  final bool enabled;
  final Set<String> playlists;
  final String expiresAt;

  const ActivationCodeEntry({
    required this.code,
    this.name = '',
    this.enabled = true,
    this.playlists = const {'*'},
    this.expiresAt = '',
  });

  bool get isExpired {
    final raw = expiresAt.trim();
    if (raw.isEmpty) return false;
    try {
      final dt = DateTime.parse(raw.length == 10 ? '${raw}T23:59:59Z' : raw);
      return DateTime.now().toUtc().isAfter(dt.toUtc());
    } catch (_) {
      return false;
    }
  }

  bool get isValid => enabled && code.isNotEmpty && !isExpired;

  bool allowsPlaylist(String id) {
    if (playlists.contains('*')) return true;
    return playlists.any((e) => e.toLowerCase() == id.trim().toLowerCase());
  }
}

class ActivationState {
  final bool isActivated;
  final bool requireActivationCode;
  final String activeCode;
  final String activeLabel;
  final Set<String> allowedPlaylists;
  final String telegramUrl;
  final String expiredMessage;
  final String getCodeText;

  const ActivationState({
    this.isActivated = true,
    this.requireActivationCode = false,
    this.activeCode = '',
    this.activeLabel = '',
    this.allowedPlaylists = const {'*'},
    this.telegramUrl = 'https://t.me/airx4',
    this.expiredMessage = 'كود التفعيل منتهي أو تم تغييره',
    this.getCodeText = 'احصل على كود',
  });

  bool isPlaylistAllowed(String id) {
    if (!requireActivationCode) return true;
    if (!isActivated) return false;
    if (allowedPlaylists.contains('*')) return true;
    return allowedPlaylists.any((e) => e.toLowerCase() == id.trim().toLowerCase());
  }
}

/// Pure-Dart port of `ActivationCodeManager` (`codes.json` from Cloudflare Pages).
class ActivationService {
  ActivationService._();

  static const String _file = 'codes.json';
  static const String _kSavedCode = 'saved_activation_code';

  static ActivationState current = const ActivationState();
  static List<ActivationCodeEntry> _codes = [];
  static bool _synced = false;

  static Future<ActivationState> syncCodes({bool force = false}) async {
    final p = await SharedPreferences.getInstance();
    final savedCode = (p.getString(_kSavedCode) ?? '').trim();
    final raw = await CloudflareClient.fetchFile(_file, forceRefresh: force);
    if (raw == null || raw.isEmpty) return current;

    try {
      final root = jsonDecode(raw);
      if (root is! Map) return current;
      final requireCode = root['require_activation_code'] == true;
      final telegramUrl = (root['telegram_url'] ?? 'https://t.me/airx4').toString();
      final expiredMessage =
          (root['expired_message'] ?? 'كود التفعيل منتهي أو تم تغييره').toString();
      final getCodeText = (root['get_code_text'] ?? 'احصل على كود').toString();

      final list = <ActivationCodeEntry>[];
      final rawCodes = root['codes'];
      if (rawCodes is List) {
        for (final c in rawCodes) {
          if (c is! Map) continue;
          final codeStr = (c['code'] ?? '').toString().trim();
          if (codeStr.isEmpty) continue;
          final pls = <String>{};
          if (c['playlists'] is List) {
            for (final pl in c['playlists'] as List) {
              final s = pl.toString().trim().toLowerCase();
              if (s.isNotEmpty) pls.add(s);
            }
          }
          if (pls.isEmpty) pls.add('*');
          list.add(ActivationCodeEntry(
            code: codeStr,
            name: (c['name'] ?? '').toString().trim(),
            enabled: c['enabled'] != false,
            playlists: pls,
            expiresAt: (c['expires_at'] ?? '').toString().trim(),
          ));
        }
      }

      _codes = list;
      _synced = true;

      if (!requireCode) {
        current = ActivationState(
          isActivated: true,
          requireActivationCode: false,
          activeCode: savedCode,
          allowedPlaylists: const {'*'},
          telegramUrl: telegramUrl,
          expiredMessage: expiredMessage,
          getCodeText: getCodeText,
        );
        return current;
      }

      ActivationCodeEntry? matched;
      for (final entry in _codes) {
        if (entry.code.toLowerCase() == savedCode.toLowerCase()) {
          matched = entry;
          break;
        }
      }
      final valid = matched != null && matched.isValid;
      current = ActivationState(
        isActivated: valid,
        requireActivationCode: true,
        activeCode: valid ? matched.code : '',
        activeLabel: valid ? matched.name : '',
        allowedPlaylists: valid ? matched.playlists : const {},
        telegramUrl: telegramUrl,
        expiredMessage: expiredMessage,
        getCodeText: getCodeText,
      );
    } catch (_) {}
    return current;
  }

  static Future<(bool, String)> activate(String input) async {
    final cleaned = input.trim();
    if (cleaned.isEmpty) return (false, 'يرجى إدخال كود التفعيل أولاً');
    await syncCodes(force: true);
    if (_codes.isEmpty && !_synced) {
      return (false, 'تعذر الاتصال بالخادم للتحقق من الكود');
    }
    ActivationCodeEntry? matched;
    for (final e in _codes) {
      if (e.code.toLowerCase() == cleaned.toLowerCase()) {
        matched = e;
        break;
      }
    }
    if (matched == null) return (false, 'كود التفعيل غير صحيح');
    if (!matched.enabled) return (false, 'هذا الكود معطّل حالياً');
    if (matched.isExpired) return (false, 'هذا الكود منتهي الصلاحية');

    final p = await SharedPreferences.getInstance();
    await p.setString(_kSavedCode, matched.code);
    await syncCodes(force: false);
    return (true, 'تم تفعيل الكود بنجاح');
  }
}
