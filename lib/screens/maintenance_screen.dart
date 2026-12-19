import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme.dart';
import '../services/app_status_service.dart';
import '../widgets/app_background.dart';

/// Full-screen Maintenance page mirroring Android's `MaintenanceActivity`
/// with Telegram QR code, official channel button, and retry action.
class MaintenanceScreen extends StatelessWidget {
  final MaintenanceConfig config;
  final VoidCallback onRetry;
  final AppThemeModeType themeMode;
  final AppColorPalette palette;

  const MaintenanceScreen({
    super.key,
    required this.config,
    required this.onRetry,
    this.themeMode = AppThemeModeType.bentoRed,
    this.palette = AppColorPalette.classicRed,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(themeMode, palette: palette);
    return Scaffold(
      body: AppBackground(
        themeMode: themeMode,
        palette: palette,
        overlayOpacity: 0.78,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 680),
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: const Color(0xCC0D1421),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: accent.withValues(alpha: 0.45)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 28,
                  runSpacing: 20,
                  children: [
                    SizedBox(
                      width: 340,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Image.asset(
                            'assets/images/logo_transparent.webp',
                            height: 44,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Icon(Icons.engineering_rounded, color: accent, size: 28),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  config.title,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            config.message,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.6,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              ElevatedButton.icon(
                                onPressed: onRetry,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('إعادة المحاولة'),
                              ),
                              if (config.telegramUrl.trim().isNotEmpty)
                                OutlinedButton.icon(
                                  onPressed: () {
                                    final u = Uri.tryParse(config.telegramUrl.trim());
                                    if (u != null) {
                                      launchUrl(u, mode: LaunchMode.externalApplication);
                                    }
                                  },
                                  icon: const Icon(Icons.telegram_rounded),
                                  label: Text(config.telegramButtonText),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (config.telegramUrl.trim().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            QrImageView(
                              data: config.telegramUrl.trim(),
                              size: 136,
                              backgroundColor: Colors.white,
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'امسح الرمز للانضمام لتيليجرام',
                              style: TextStyle(
                                color: Color(0xFF0D1421),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
