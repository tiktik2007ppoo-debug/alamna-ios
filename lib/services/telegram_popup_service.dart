import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloudflare_client.dart';

class TelegramPopupInfo {
  final bool enabled;
  final int showIntervalHours;
  final String title;
  final String message;
  final String buttonText;
  final String laterButtonText;
  final String channelUrl;

  const TelegramPopupInfo({
    this.enabled = false,
    this.showIntervalHours = 24,
    this.title = 'ابقَ على تواصل معنا',
    this.message =
        'انضم إلى قناتنا الرسمية على تيليجرام لتصلك آخر الأخبار والتحديثات والإضافات الجديدة فور صدورها',
    this.buttonText = 'انضم إلى قناتنا',
    this.laterButtonText = 'لاحقاً',
    this.channelUrl = 'https://t.me/airx4',
  });
}

/// Pure-Dart port of `TelegramPopupManager` (`telegram.json` from Cloudflare Pages).
class TelegramPopupService {
  TelegramPopupService._();

  static const String _file = 'telegram.json';
  static const String _kLastShown = 'telegram_popup_last_shown_ms';
  static TelegramPopupInfo? _cached;
  static bool _shownThisSession = false;

  static Future<TelegramPopupInfo> fetch({bool force = false}) async {
    final raw = await CloudflareClient.fetchFile(_file, forceRefresh: force);
    if (raw != null && raw.isNotEmpty) {
      try {
        final root = jsonDecode(raw);
        final obj = (root is Map && root['telegram_popup'] is Map)
            ? root['telegram_popup'] as Map
            : (root is Map ? root : null);
        if (obj != null) {
          _cached = TelegramPopupInfo(
            enabled: obj['enabled'] == true,
            showIntervalHours:
                int.tryParse((obj['show_interval_hours'] ?? 24).toString()) ?? 24,
            title: (obj['title'] ?? 'ابقَ على تواصل معنا').toString(),
            message: (obj['message'] ?? '').toString(),
            buttonText: (obj['button_text'] ?? 'انضم إلى قناتنا').toString(),
            laterButtonText: (obj['later_button_text'] ?? 'لاحقاً').toString(),
            channelUrl: (obj['channel_url'] ?? 'https://t.me/airx4').toString(),
          );
          return _cached!;
        }
      } catch (_) {}
    }
    return _cached ?? const TelegramPopupInfo();
  }

  static Future<bool> shouldShowNow(TelegramPopupInfo info) async {
    if (!info.enabled || _shownThisSession || info.channelUrl.trim().isEmpty) {
      return false;
    }
    final p = await SharedPreferences.getInstance();
    final last = p.getInt(_kLastShown) ?? 0;
    final elapsedMs = DateTime.now().millisecondsSinceEpoch - last;
    return elapsedMs >= info.showIntervalHours * 3600 * 1000;
  }

  static Future<void> markShown() async {
    _shownThisSession = true;
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kLastShown, DateTime.now().millisecondsSinceEpoch);
  }
}
