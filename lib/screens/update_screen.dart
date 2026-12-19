import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme.dart';
import '../services/update_service.dart';
import '../widgets/app_background.dart';

/// Full-screen Update view mirroring Android's `UpdateActivity`.
class UpdateScreen extends StatelessWidget {
  final AppUpdateInfo info;
  final AppThemeModeType themeMode;
  final AppColorPalette palette;

  const UpdateScreen({
    super.key,
    required this.info,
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
                constraints: const BoxConstraints(maxWidth: 600),
                padding: const EdgeInsets.all(26),
                decoration: BoxDecoration(
                  color: const Color(0xCC0D1421),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: accent.withValues(alpha: 0.5)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.system_update_rounded, color: accent, size: 28),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                info.title,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'الإصدار الحالي: ${UpdateService.currentVersionName} ← الجديد: ${info.version}',
                                style: TextStyle(fontSize: 12.5, color: accent),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (info.message.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        info.message,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    if (info.features.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'مميزات التحديث:',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      ...info.features.map(
                        (f) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Icon(Icons.check_circle_rounded, size: 16, color: accent),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(f, style: const TextStyle(fontSize: 13)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (info.telegramEnabled && info.telegramUrl.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.telegram_rounded,
                                color: AppColors.accentSky, size: 26),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(info.telegramTitle,
                                      style: const TextStyle(fontWeight: FontWeight.bold)),
                                  if (info.telegramMessage.isNotEmpty)
                                    Text(
                                      info.telegramMessage,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                final u = Uri.tryParse(info.telegramUrl.trim());
                                if (u != null) {
                                  launchUrl(u, mode: LaunchMode.externalApplication);
                                }
                              },
                              child: Text(info.telegramButtonText),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        if (!info.forceUpdate && info.showLater) ...[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('لاحقاً'),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          flex: 2,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              final u = Uri.tryParse(info.updateUrl.trim());
                              if (u != null) {
                                launchUrl(u, mode: LaunchMode.externalApplication);
                              }
                            },
                            icon: const Icon(Icons.download_rounded),
                            label: Text(info.buttonText),
                          ),
                        ),
                      ],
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
