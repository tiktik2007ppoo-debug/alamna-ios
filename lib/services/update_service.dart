import 'dart:convert';
import 'cloudflare_client.dart';

class AppUpdateInfo {
  final bool enabled;
  final bool forceUpdate;
  final String version;
  final int versionCode;
  final String title;
  final String message;
  final String updateUrl;
  final String buttonText;
  final bool showLater;
  final List<String> features;
  final bool telegramEnabled;
  final String telegramTitle;
  final String telegramMessage;
  final String telegramButtonText;
  final String telegramUrl;

  const AppUpdateInfo({
    this.enabled = false,
    this.forceUpdate = false,
    this.version = '3.5.6',
    this.versionCode = 66,
    this.title = 'إصدار جديد متاح',
    this.message = '',
    this.updateUrl = '',
    this.buttonText = 'تحديث التطبيق الآن',
    this.showLater = true,
    this.features = const [],
    this.telegramEnabled = false,
    this.telegramTitle = 'تابع قناة ARIX الرسمية',
    this.telegramMessage = '',
    this.telegramButtonText = 'الانتقال إلى القناة',
    this.telegramUrl = 'https://t.me/airx4',
  });
}

/// Pure-Dart port of `AppUpdateManager` reading `update.json` from Cloudflare Pages.
class UpdateService {
  UpdateService._();

  static const int currentVersionCode = 66;
  static const String currentVersionName = '3.5.6';
  static const String _file = 'update.json';
  static AppUpdateInfo? cached;

  static Future<AppUpdateInfo?> fetchUpdateInfo({bool force = false}) async {
    final raw = await CloudflareClient.fetchFile(_file, forceRefresh: force);
    if (raw == null || raw.isEmpty) return cached;
    try {
      final root = jsonDecode(raw);
      final obj = (root is Map && root['update'] is Map)
          ? root['update'] as Map
          : (root is Map ? root : null);
      if (obj == null) return cached;
      final tg = obj['telegram'] is Map ? obj['telegram'] as Map : const {};
      final features = <String>[];
      if (obj['features'] is List) {
        for (final f in obj['features'] as List) {
          final s = f.toString().trim();
          if (s.isNotEmpty) features.add(s);
        }
      }
      final url = (obj['store_url'] ?? obj['update_url'] ?? obj['download_url'] ?? '')
          .toString()
          .trim();

      cached = AppUpdateInfo(
        enabled: obj['enabled'] == true,
        forceUpdate: obj['force_update'] == true,
        version: (obj['version'] ?? currentVersionName).toString().trim(),
        versionCode:
            int.tryParse((obj['versionCode'] ?? currentVersionCode).toString()) ??
                currentVersionCode,
        title: (obj['title'] ?? 'إصدار جديد متاح').toString(),
        message: (obj['message'] ?? '').toString(),
        updateUrl: url,
        buttonText: (obj['button_text'] ?? 'تحديث التطبيق الآن').toString(),
        showLater: obj['show_later'] != false,
        features: features,
        telegramEnabled: tg['enabled'] == true,
        telegramTitle: (tg['title'] ?? 'تابع قناة ARIX الرسمية').toString(),
        telegramMessage: (tg['message'] ?? '').toString(),
        telegramButtonText: (tg['button_text'] ?? 'الانتقال إلى القناة').toString(),
        telegramUrl: (tg['url'] ?? 'https://t.me/airx4').toString(),
      );
      return cached;
    } catch (_) {
      return cached;
    }
  }

  static bool isUpdateAvailable(AppUpdateInfo? info) =>
      info != null && info.enabled && info.versionCode > currentVersionCode;
}
