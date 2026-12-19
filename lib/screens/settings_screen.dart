import 'package:material_ui/material_ui.dart';
import '../core/models.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';
import '../widgets/app_background.dart';
import 'launcher_settings_screen.dart';
import 'subscriptions_screen.dart';

class SettingsScreen extends StatefulWidget {
  final AppPlaylistItem playlist;
  final AppThemeModeType themeMode;
  final AppColorPalette palette;
  final void Function(AppThemeModeType mode, AppColorPalette palette)
      onAppearanceChanged;
  final VoidCallback onSwitchPlaylist;

  const SettingsScreen({
    super.key,
    required this.playlist,
    required this.themeMode,
    this.palette = AppColorPalette.classicRed,
    required this.onAppearanceChanged,
    required this.onSwitchPlaylist,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _is12h = true;
  bool _parental = false;
  late AppThemeModeType _theme;
  late AppColorPalette _palette;

  @override
  void initState() {
    super.initState();
    _theme = widget.themeMode;
    _palette = widget.palette;
    _load();
  }

  Future<void> _load() async {
    final is12 = await StorageService.instance.is12HourClock();
    final parental = await StorageService.instance.isParentalEnabled();
    if (!mounted) return;
    setState(() {
      _is12h = is12;
      _parental = parental;
    });
  }

  Future<void> _configurePin() async {
    final ctrl = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: const Text('رمز الرقابة الأبوية'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          maxLength: 4,
          obscureText: true,
          decoration: const InputDecoration(hintText: 'أدخل 4 أرقام'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (pin != null && pin.length == 4) {
      await StorageService.instance.setParentalPin(pin, enabled: true);
      if (mounted) {
        setState(() => _parental = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تفعيل رمز الرقابة الأبوية')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(_theme, palette: _palette);

    return Scaffold(
      body: AppBackground(
        themeMode: _theme,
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
                    'الإعدادات',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: ListTile(
                        leading: Icon(Icons.playlist_play_rounded, color: accent),
                        title: Text(widget.playlist.name,
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          '${widget.playlist.typeBadgeLabel} • ينتهي: ${widget.playlist.expiryDate}',
                        ),
                        trailing: TextButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onSwitchPlaylist();
                          },
                          child: const Text('تغيير'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Column(
                        children: [
                          SwitchListTile(
                            secondary: Icon(Icons.schedule_rounded, color: accent),
                            title: const Text('نظام الساعة 12 ساعة'),
                            subtitle: const Text('إيقاف لتفعيل نظام 24 ساعة'),
                            value: _is12h,
                            onChanged: (v) async {
                              await StorageService.instance.set12HourClock(v);
                              setState(() => _is12h = v);
                            },
                          ),
                          const Divider(height: 1, color: AppColors.borderSubtle),
                          ListTile(
                            leading: Icon(Icons.palette_rounded, color: accent),
                            title: const Text('تخصيص المظهر واللانشر'),
                            subtitle: Text(
                              '${_theme.arabicLabel} • ${_palette == AppColorPalette.classicRed ? "أحمر" : "أزرق"}',
                            ),
                            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => LauncherSettingsScreen(
                                    themeMode: _theme,
                                    palette: _palette,
                                    onAppearanceChanged: (m, p) {
                                      setState(() {
                                        _theme = m;
                                        _palette = p;
                                      });
                                      widget.onAppearanceChanged(m, p);
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                          const Divider(height: 1, color: AppColors.borderSubtle),
                          ListTile(
                            leading: const Icon(Icons.workspace_premium_rounded,
                                color: AppColors.accentOrange),
                            title: const Text('الاشتراكات وكود التفعيل'),
                            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => SubscriptionsScreen(
                                    themeMode: _theme,
                                    palette: _palette,
                                  ),
                                ),
                              );
                            },
                          ),
                          const Divider(height: 1, color: AppColors.borderSubtle),
                          SwitchListTile(
                            secondary: Icon(Icons.lock_rounded, color: accent),
                            title: const Text('الرقابة الأبوية'),
                            subtitle: Text(_parental ? 'مفعّلة برمز PIN' : 'غير مفعّلة'),
                            value: _parental,
                            onChanged: (v) async {
                              if (v) {
                                await _configurePin();
                              } else {
                                await StorageService.instance.setParentalPin('', enabled: false);
                                setState(() => _parental = false);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.cleaning_services_rounded,
                            color: AppColors.accentOrange),
                        title: const Text('مسح الذاكرة المؤقتة وسجل المشاهدة'),
                        onTap: () async {
                          await StorageService.instance.clearCache();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تم مسح الذاكرة المؤقتة')),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Center(
                      child: Text(
                        'Alammna Plus • Flutter Edition v3.5.6',
                        style: TextStyle(color: AppColors.textMuted, fontSize: 12),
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
