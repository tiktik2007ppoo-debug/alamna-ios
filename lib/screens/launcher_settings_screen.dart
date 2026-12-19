import 'package:material_ui/material_ui.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';
import '../widgets/app_background.dart';

/// Mirrors Android's `LauncherSettingsActivity`: switch between all 3 home
/// layout modes (`bentoRed`, `modern`, `tvLauncher`), Red/Blue color palette,
/// and home visibility toggles.
class LauncherSettingsScreen extends StatefulWidget {
  final AppThemeModeType themeMode;
  final AppColorPalette palette;
  final void Function(AppThemeModeType mode, AppColorPalette palette) onAppearanceChanged;

  const LauncherSettingsScreen({
    super.key,
    required this.themeMode,
    required this.palette,
    required this.onAppearanceChanged,
  });

  @override
  State<LauncherSettingsScreen> createState() => _LauncherSettingsScreenState();
}

class _LauncherSettingsScreenState extends State<LauncherSettingsScreen> {
  late AppThemeModeType _mode;
  late AppColorPalette _palette;
  bool _showClock = true;
  bool _showWeather = true;
  bool _showCw = true;

  @override
  void initState() {
    super.initState();
    _mode = widget.themeMode;
    _palette = widget.palette;
    _load();
  }

  Future<void> _load() async {
    final c = await StorageService.instance.getShowClock();
    final w = await StorageService.instance.getShowWeather();
    final cw = await StorageService.instance.getShowContinueWatching();
    if (!mounted) return;
    setState(() {
      _showClock = c;
      _showWeather = w;
      _showCw = cw;
    });
  }

  Future<void> _apply(AppThemeModeType mode, AppColorPalette palette) async {
    await StorageService.instance.setThemeMode(mode);
    await StorageService.instance.setColorPalette(palette);
    setState(() {
      _mode = mode;
      _palette = palette;
    });
    widget.onAppearanceChanged(mode, palette);
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(_mode, palette: _palette);

    return Scaffold(
      body: AppBackground(
        themeMode: _mode,
        palette: _palette,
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
                    'تخصيص المظهر واللانشر',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text(
                      'اختر نمط الشاشة الرئيسية',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    ...AppThemeModeType.values.map((m) {
                      final selected = _mode == m;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: selected ? accent : AppColors.borderSubtle,
                            width: selected ? 1.8 : 1,
                          ),
                        ),
                        child: ListTile(
                          leading: Icon(
                            m == AppThemeModeType.bentoRed
                                ? Icons.dashboard_customize_rounded
                                : m == AppThemeModeType.modern
                                    ? Icons.view_column_rounded
                                    : Icons.tv_rounded,
                            color: selected ? accent : AppColors.textMuted,
                          ),
                          title: Text(
                            m.arabicLabel,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            m.subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                          trailing: selected
                              ? Icon(Icons.check_circle_rounded, color: accent)
                              : const Icon(Icons.radio_button_unchecked_rounded,
                                  color: AppColors.textMuted),
                          onTap: () => _apply(m, _palette),
                        ),
                      );
                    }),
                    const SizedBox(height: 16),
                    const Text(
                      'لوحة الألوان',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: SegmentedButton<AppColorPalette>(
                          segments: const [
                            ButtonSegment(
                              value: AppColorPalette.classicRed,
                              label: Text('أحمر كلاسيك'),
                              icon: Icon(Icons.circle, color: AppColors.classicRed, size: 14),
                            ),
                            ButtonSegment(
                              value: AppColorPalette.modernBlue,
                              label: Text('أزرق حديث'),
                              icon: Icon(Icons.circle, color: AppColors.accentSky, size: 14),
                            ),
                          ],
                          selected: {_palette},
                          onSelectionChanged: (s) => _apply(_mode, s.first),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'إظهار وإخفاء عناصر الرئيسية',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Column(
                        children: [
                          SwitchListTile(
                            secondary: Icon(Icons.access_time_rounded, color: accent),
                            title: const Text('إظهار الساعة والتاريخ'),
                            value: _showClock,
                            onChanged: (v) async {
                              await StorageService.instance.setShowClock(v);
                              setState(() => _showClock = v);
                            },
                          ),
                          const Divider(height: 1, color: AppColors.borderSubtle),
                          SwitchListTile(
                            secondary: Icon(Icons.wb_sunny_rounded, color: accent),
                            title: const Text('إظهار حالة الطقس'),
                            value: _showWeather,
                            onChanged: (v) async {
                              await StorageService.instance.setShowWeather(v);
                              setState(() => _showWeather = v);
                            },
                          ),
                          const Divider(height: 1, color: AppColors.borderSubtle),
                          SwitchListTile(
                            secondary: Icon(Icons.history_rounded, color: accent),
                            title: const Text('إظهار شريط أكمل المشاهدة'),
                            value: _showCw,
                            onChanged: (v) async {
                              await StorageService.instance.setShowContinueWatching(v);
                              setState(() => _showCw = v);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
