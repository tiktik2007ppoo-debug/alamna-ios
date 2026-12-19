import 'dart:convert';
import 'cloudflare_client.dart';

class MaintenanceConfig {
  final bool enabled;
  final String title;
  final String message;
  final String telegramButtonText;
  final String telegramUrl;

  const MaintenanceConfig({
    this.enabled = false,
    this.title = 'التطبيق تحت الصيانة',
    this.message =
        'نقوم حالياً بتحديث السيرفرات وتحسين جودة البث.\n\nسنعود للعمل خلال وقت قصير، شكراً لصبركم.',
    this.telegramButtonText = 'قناة التيليجرام الرسمية',
    this.telegramUrl = 'https://t.me/airx4',
  });
}

class AppStatusConfig {
  final bool appEnabled;
  final String demoId;
  final String demoName;
  final String demoFile;
  final String noticeMessage;

  const AppStatusConfig({
    this.appEnabled = true,
    this.demoId = 'demo',
    this.demoName = 'عالمنا بلص Demo',
    this.demoFile = 'demo.json',
    this.noticeMessage = '',
  });
}

/// Syncs remote `maintenance.json` and `app_status.json` from Cloudflare Pages.
class AppStatusService {
  AppStatusService._();

  static MaintenanceConfig maintenance = const MaintenanceConfig();
  static AppStatusConfig status = const AppStatusConfig();

  static Future<MaintenanceConfig> syncMaintenance({bool force = false}) async {
    try {
      final raw = await CloudflareClient.fetchFile(
        'maintenance.json',
        forceRefresh: force,
      );
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          maintenance = MaintenanceConfig(
            enabled: decoded['enabled'] == true,
            title: _fmt((decoded['title'] ?? maintenance.title).toString()),
            message: _fmt((decoded['message'] ?? maintenance.message).toString()),
            telegramButtonText:
                (decoded['telegram_button_text'] ?? maintenance.telegramButtonText)
                    .toString(),
            telegramUrl:
                (decoded['telegram_url'] ?? maintenance.telegramUrl).toString(),
          );
        }
      }
    } catch (_) {}
    return maintenance;
  }

  static Future<AppStatusConfig> syncAppStatus({bool force = false}) async {
    try {
      final raw = await CloudflareClient.fetchFile(
        'app_status.json',
        forceRefresh: force,
      );
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          status = AppStatusConfig(
            appEnabled: decoded['app_enabled'] != false,
            demoId: (decoded['demo_id'] ?? 'demo').toString(),
            demoName: (decoded['demo_name'] ?? 'عالمنا بلص Demo').toString(),
            demoFile: (decoded['demo_file'] ?? 'demo.json').toString(),
            noticeMessage: (decoded['notice_message'] ?? '').toString(),
          );
        }
      }
    } catch (_) {}
    return status;
  }

  static String _fmt(String s) =>
      s.replaceAll(r'\n', '\n').replaceAll('n/n', '\n\n').trim();
}
