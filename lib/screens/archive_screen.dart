import 'package:material_ui/material_ui.dart';
import '../core/theme.dart';
import '../widgets/app_background.dart';

/// Archive / Catch Up screen mirroring Android's `ArchiveActivity`.
class ArchiveScreen extends StatelessWidget {
  final AppThemeModeType themeMode;
  final AppColorPalette palette;

  const ArchiveScreen({
    super.key,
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
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  ),
                  const Text(
                    'Catch Up / الأرشيف',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Expanded(
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 420),
                    margin: const EdgeInsets.all(24),
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: const Color(0xCC0D1421),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: accent.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.history_rounded, size: 58, color: accent),
                        const SizedBox(height: 14),
                        const Text(
                          'أرشيف القنوات (Catch Up)',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'سيظهر هنا أرشيف البث المباشر للقنوات التي تدعم دليل البرامج الزمني (EPG / Timeshift) في اشتراكك.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
