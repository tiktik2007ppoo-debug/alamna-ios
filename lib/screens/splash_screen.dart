import 'package:material_ui/material_ui.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';
import '../services/activation_service.dart';
import '../services/app_status_service.dart';
import '../services/dns_service.dart';
import '../services/playlist_service.dart';
import '../widgets/app_background.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'maintenance_screen.dart';

class SplashScreen extends StatefulWidget {
  final AppThemeModeType themeMode;
  final AppColorPalette palette;
  final void Function(AppThemeModeType mode, AppColorPalette palette)
      onAppearanceChanged;

  const SplashScreen({
    super.key,
    required this.themeMode,
    required this.palette,
    required this.onAppearanceChanged,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  String _status = 'جاري تجهيز عالمنا بلص...';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.86, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _controller.forward();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await StorageService.instance.init();
    if (!mounted) return;
    setState(() => _status = 'جاري مزامنة القوائم...');
    try {
      await Future.wait([
        AppStatusService.syncMaintenance(),
        AppStatusService.syncAppStatus(),
        DnsService.syncDnsConfig(),
        ActivationService.syncCodes(),
        PlaylistService.syncCentralPlaylists(),
      ]).timeout(const Duration(seconds: 6));
    } catch (_) {}

    if (!mounted) return;
    if (AppStatusService.maintenance.enabled) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => MaintenanceScreen(
            config: AppStatusService.maintenance,
            themeMode: widget.themeMode,
            palette: widget.palette,
            onRetry: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => SplashScreen(
                    themeMode: widget.themeMode,
                    palette: widget.palette,
                    onAppearanceChanged: widget.onAppearanceChanged,
                  ),
                ),
              );
            },
          ),
        ),
      );
      return;
    }

    final active = await StorageService.instance.getActivePlaylist();
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;

    if (active != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => HomeScreen(
            playlist: active,
            themeMode: widget.themeMode,
            palette: widget.palette,
            onAppearanceChanged: widget.onAppearanceChanged,
          ),
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => LoginScreen(
            themeMode: widget.themeMode,
            palette: widget.palette,
            onAppearanceChanged: widget.onAppearanceChanged,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(widget.themeMode, palette: widget.palette);

    return Scaffold(
      body: AppBackground(
        themeMode: widget.themeMode,
        palette: widget.palette,
        overlayOpacity: 0.65,
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0x990D1421),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.5),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.25),
                          blurRadius: 36,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: Image.asset(
                      'assets/images/logo_transparent.webp',
                      width: 120,
                      height: 64,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'عالمنا بلص',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Alammna Plus • iOS & Android',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _status,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
