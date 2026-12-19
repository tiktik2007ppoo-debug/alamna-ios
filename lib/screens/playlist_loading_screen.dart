import 'package:material_ui/material_ui.dart';
import '../core/models.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';
import '../widgets/app_background.dart';
import 'home_screen.dart';

/// Smooth transitional loading screen mirroring Android's `PlaylistLoadingActivity`.
class PlaylistLoadingScreen extends StatefulWidget {
  final AppPlaylistItem playlist;
  final AppThemeModeType themeMode;
  final AppColorPalette palette;
  final void Function(AppThemeModeType mode, AppColorPalette palette) onAppearanceChanged;

  const PlaylistLoadingScreen({
    super.key,
    required this.playlist,
    required this.themeMode,
    required this.palette,
    required this.onAppearanceChanged,
  });

  @override
  State<PlaylistLoadingScreen> createState() => _PlaylistLoadingScreenState();
}

class _PlaylistLoadingScreenState extends State<PlaylistLoadingScreen> {
  @override
  void initState() {
    super.initState();
    _enter();
  }

  Future<void> _enter() async {
    await StorageService.instance.setActivePlaylist(widget.playlist);
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          playlist: widget.playlist,
          themeMode: widget.themeMode,
          palette: widget.palette,
          onAppearanceChanged: widget.onAppearanceChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(widget.themeMode, palette: widget.palette);
    return Scaffold(
      body: AppBackground(
        themeMode: widget.themeMode,
        palette: widget.palette,
        overlayOpacity: 0.72,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/logo_transparent.webp',
                height: 56,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 22),
              CircularProgressIndicator(color: accent),
              const SizedBox(height: 16),
              Text(
                'جاري تحميل: ${widget.playlist.name}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                widget.playlist.typeBadgeLabel,
                style: TextStyle(fontSize: 12.5, color: accent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
