import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:url_launcher/url_launcher.dart';
import '../core/models.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';
import '../services/playlist_service.dart';
import '../services/telegram_popup_service.dart';
import '../services/update_service.dart';
import '../services/weather_service.dart';
import '../widgets/app_background.dart';
import 'archive_screen.dart';
import 'builtin_live_screen.dart';
import 'builtin_vod_screen.dart';
import 'downloads_screen.dart';
import 'favorites_screen.dart';
import 'launcher_settings_screen.dart';
import 'live_tv_screen.dart';
import 'login_screen.dart';
import 'movies_screen.dart';
import 'player_screen.dart';
import 'search_screen.dart';
import 'series_screen.dart';
import 'settings_screen.dart';
import 'subscriptions_screen.dart';
import 'update_screen.dart';

class HomeScreen extends StatefulWidget {
  final AppPlaylistItem playlist;
  final AppThemeModeType themeMode;
  final AppColorPalette palette;
  final void Function(AppThemeModeType mode, AppColorPalette palette)
      onAppearanceChanged;

  const HomeScreen({
    super.key,
    required this.playlist,
    required this.themeMode,
    this.palette = AppColorPalette.classicRed,
    required this.onAppearanceChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late AppPlaylistItem _playlist;
  late AppThemeModeType _themeMode;
  late AppColorPalette _palette;
  WeatherInfo _weather = WeatherService.cached;
  List<WatchHistoryItem> _history = [];
  bool _is12h = true;
  bool _showClock = true;
  bool _showWeather = true;
  bool _showCw = true;
  bool _refreshing = false;
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _playlist = widget.playlist;
    _themeMode = widget.themeMode;
    _palette = widget.palette;
    _initData();
    _clockTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _themeMode = widget.themeMode;
    _palette = widget.palette;
  }

  Future<void> _initData() async {
    await _reloadPrefs();
    final weather = await WeatherService.fetchLiveWeather();
    if (mounted) setState(() => _weather = weather);
    _maybeShowTelegramPopup();
    _maybeCheckUpdate();
  }

  Future<void> _reloadPrefs() async {
    final s = StorageService.instance;
    final results = await Future.wait([
      s.is12HourClock(),
      s.getShowClock(),
      s.getShowWeather(),
      s.getShowContinueWatching(),
      s.getWatchHistory(),
    ]);
    if (!mounted) return;
    setState(() {
      _is12h = results[0] as bool;
      _showClock = results[1] as bool;
      _showWeather = results[2] as bool;
      _showCw = results[3] as bool;
      _history = results[4] as List<WatchHistoryItem>;
    });
  }

  Future<void> _maybeShowTelegramPopup() async {
    try {
      final info = await TelegramPopupService.fetch();
      if (!mounted || !await TelegramPopupService.shouldShowNow(info)) return;
      await TelegramPopupService.markShown();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.cardBg,
          title: Text(info.title),
          content: Text(info.message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(info.laterButtonText),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                final uri = Uri.tryParse(info.channelUrl.trim());
                if (uri != null) {
                  launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              child: Text(info.buttonText),
            ),
          ],
        ),
      );
    } catch (_) {}
  }

  Future<void> _maybeCheckUpdate() async {
    try {
      final info = await UpdateService.fetchUpdateInfo();
      if (!mounted || !UpdateService.isUpdateAvailable(info)) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => UpdateScreen(
            info: info!,
            themeMode: _themeMode,
            palette: _palette,
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> _refreshAll() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    await PlaylistService.syncCentralPlaylists(forceRefresh: true);
    final w = await WeatherService.fetchLiveWeather();
    if (!mounted) return;
    setState(() {
      _weather = w;
      _refreshing = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تحديث القوائم والبيانات بنجاح')),
    );
  }

  void _open(Widget page) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => page))
        .then((_) => _reloadPrefs());
  }

  void _openLive() {
    if (!_playlist.isLiveEnabled) return _unavailable();
    _open(
      _playlist.isBuiltin
          ? BuiltinLiveScreen(playlist: _playlist, themeMode: _themeMode)
          : LiveTvScreen(playlist: _playlist, themeMode: _themeMode),
    );
  }

  void _openMovies() {
    if (!_playlist.isMoviesEnabled || _playlist.isDirect) return _unavailable();
    _open(
      _playlist.isBuiltin
          ? BuiltinVodScreen(
              playlist: _playlist,
              isSeries: false,
              themeMode: _themeMode,
            )
          : MoviesScreen(playlist: _playlist, themeMode: _themeMode),
    );
  }

  void _openSeries() {
    if (!_playlist.isSeriesEnabled || _playlist.isDirect) return _unavailable();
    _open(
      _playlist.isBuiltin
          ? BuiltinVodScreen(
              playlist: _playlist,
              isSeries: true,
              themeMode: _themeMode,
            )
          : SeriesScreen(playlist: _playlist, themeMode: _themeMode),
    );
  }

  void _unavailable() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('هذا القسم غير متوفر في هذه القائمة')),
    );
  }

  void _switchPlaylist() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          themeMode: _themeMode,
          palette: _palette,
          onAppearanceChanged: widget.onAppearanceChanged,
        ),
      ),
    );
  }

  void _openAppearance() {
    _open(
      LauncherSettingsScreen(
        themeMode: _themeMode,
        palette: _palette,
        onAppearanceChanged: (m, p) {
          setState(() {
            _themeMode = m;
            _palette = p;
          });
          widget.onAppearanceChanged(m, p);
        },
      ),
    );
  }

  void _openSettings() {
    _open(
      SettingsScreen(
        playlist: _playlist,
        themeMode: _themeMode,
        palette: _palette,
        onAppearanceChanged: (m, p) {
          setState(() {
            _themeMode = m;
            _palette = p;
          });
          widget.onAppearanceChanged(m, p);
        },
        onSwitchPlaylist: _switchPlaylist,
      ),
    );
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Color get _accent => AppTheme.accentFor(_themeMode, palette: _palette);

  Widget _buildClock() {
    if (!_showClock) return const SizedBox.shrink();
    final timeFmt = _is12h ? DateFormat('hh:mm') : DateFormat('HH:mm');
    final amPm = _now.hour >= 12 ? 'م' : 'ص';
    final dateText = DateFormat('dd / MM / yyyy').format(_now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              timeFmt.format(_now),
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            if (_is12h) ...[
              const SizedBox(width: 4),
              Text(
                amPm,
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ],
        ),
        Text(
          dateText,
          style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
        ),
      ],
    );
  }

  Widget _buildInfoCapsule() {
    return GlassPill(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      borderColor: _accent.withValues(alpha: 0.3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: AppColors.accentGreen,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'الاشتراك: ${_playlist.expiryDate}',
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          if (_showWeather) ...[
            Container(
              width: 1,
              height: 12,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: Colors.white24,
            ),
            Icon(
              _weather.isSunny ? Icons.wb_sunny_rounded : Icons.cloud_rounded,
              size: 14,
              color: AppColors.accentOrange,
            ),
            const SizedBox(width: 4),
            Text(
              '${_weather.city}: ${_weather.currentTemp}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContinueWatching() {
    if (!_showCw || _history.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '↻ أكمل المشاهدة',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 98,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _history.take(12).length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, idx) {
              final h = _history[idx];
              return GestureDetector(
                onTap: () => _open(PlayerScreen(
                  title: h.title,
                  url: h.streamUrl,
                  image: h.image,
                  contentId: h.id,
                  contentType: h.type,
                  isLive: h.type == 'live',
                )),
                child: Container(
                  width: 162,
                  decoration: BoxDecoration(
                    color: AppColors.cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: NetImage(
                          url: h.image,
                          borderRadius: 0,
                          fallbackIcon: Icons.play_circle_outline_rounded,
                        ),
                      ),
                      if (h.progress > 0)
                        LinearProgressIndicator(
                          value: h.progress,
                          minHeight: 3,
                          backgroundColor: Colors.white12,
                          color: _accent,
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 5),
                        child: Text(
                          h.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // LAYOUT 1: BENTO RED (`activity_main_bento.xml`)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildBentoLayout(BoxConstraints c) {
    final isWide = c.maxWidth >= 600;
    final gridHeight = isWide ? (c.maxHeight * 0.56).clamp(210.0, 320.0) : 390.0;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: isWide ? 28 : 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Single-row Bento header
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/logo_transparent.webp',
                    height: 36,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 8),
                  GlassPill(
                    onTap: () => _open(SearchScreen(
                      playlist: _playlist,
                      themeMode: _themeMode,
                    )),
                    padding: const EdgeInsets.all(8),
                    child: const Icon(Icons.search_rounded, size: 17),
                  ),
                  const SizedBox(width: 6),
                  GlassPill(
                    onTap: () => _open(FavoritesScreen(
                      playlist: _playlist,
                      themeMode: _themeMode,
                    )),
                    padding: const EdgeInsets.all(8),
                    child: const Icon(Icons.favorite_rounded,
                        size: 17, color: AppColors.classicRedSoft),
                  ),
                  const SizedBox(width: 6),
                  GlassPill(
                    onTap: _openAppearance,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.palette_rounded, size: 14, color: _accent),
                        const SizedBox(width: 5),
                        const Text('المظهر',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
              _buildInfoCapsule(),
              _buildClock(),
            ],
          ),
          const SizedBox(height: 14),
          // Bento grid (26% tall Live TV | 74% Movies+Series over 4 bottom cards)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: isWide
                    ? SizedBox(
                        height: gridHeight,
                        child: Row(
                          children: [
                            Expanded(
                              flex: 26,
                              child: _BentoArtCard(
                                asset: 'assets/images/bento_card_live.webp',
                                onTap: _openLive,
                                accent: _accent,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 74,
                              child: Column(
                                children: [
                                  Expanded(
                                    flex: 51,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: _BentoArtCard(
                                            asset: 'assets/images/bento_card_movies.webp',
                                            onTap: _openMovies,
                                            accent: _accent,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: _BentoArtCard(
                                            asset: 'assets/images/bento_card_series.webp',
                                            onTap: _openSeries,
                                            accent: _accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Expanded(
                                    flex: 49,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: _BentoArtCard(
                                            asset: 'assets/images/bento_card_settings.webp',
                                            onTap: _openSettings,
                                            accent: _accent,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: _BentoArtCard(
                                            asset: 'assets/images/bento_card_change.webp',
                                            onTap: _switchPlaylist,
                                            accent: _accent,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: _BentoArtCard(
                                            asset: 'assets/images/bento_card_downloads.webp',
                                            onTap: () => _open(DownloadsScreen(
                                              themeMode: _themeMode,
                                              palette: _palette,
                                            )),
                                            accent: _accent,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: _BentoArtCard(
                                            asset: 'assets/images/bento_card_refresh.webp',
                                            onTap: _refreshAll,
                                            accent: _accent,
                                            isLoading: _refreshing,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          SizedBox(
                            height: 150,
                            width: double.infinity,
                            child: _BentoArtCard(
                              asset: 'assets/images/bento_card_live.webp',
                              onTap: _openLive,
                              accent: _accent,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 130,
                            child: Row(
                              children: [
                                Expanded(
                                  child: _BentoArtCard(
                                    asset: 'assets/images/bento_card_movies.webp',
                                    onTap: _openMovies,
                                    accent: _accent,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _BentoArtCard(
                                    asset: 'assets/images/bento_card_series.webp',
                                    onTap: _openSeries,
                                    accent: _accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 92,
                            child: Row(
                              children: [
                                Expanded(
                                  child: _BentoArtCard(
                                    asset: 'assets/images/bento_card_settings.webp',
                                    onTap: _openSettings,
                                    accent: _accent,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: _BentoArtCard(
                                    asset: 'assets/images/bento_card_change.webp',
                                    onTap: _switchPlaylist,
                                    accent: _accent,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: _BentoArtCard(
                                    asset: 'assets/images/bento_card_downloads.webp',
                                    onTap: () => _open(DownloadsScreen(
                                      themeMode: _themeMode,
                                      palette: _palette,
                                    )),
                                    accent: _accent,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: _BentoArtCard(
                                    asset: 'assets/images/bento_card_refresh.webp',
                                    onTap: _refreshAll,
                                    accent: _accent,
                                    isLoading: _refreshing,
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
          const SizedBox(height: 14),
          _buildContinueWatching(),
          const SizedBox(height: 10),
          // Secondary quick access links
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              GlassPill(
                onTap: () => _open(ArchiveScreen(
                  themeMode: _themeMode,
                  palette: _palette,
                )),
                child: const Text('الأرشيف', style: TextStyle(fontSize: 11.5)),
              ),
              GlassPill(
                onTap: () => _open(SubscriptionsScreen(
                  themeMode: _themeMode,
                  palette: _palette,
                )),
                child: const Text('الاشتراكات والتفعيل',
                    style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // LAYOUT 2: MODERN 3-CARD (`activity_main.xml`)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildModernLayout(BoxConstraints c) {
    final isLandscape = c.maxWidth > c.maxHeight;
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: isLandscape ? 28 : 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlassPill(
                    onTap: () => _open(SearchScreen(
                      playlist: _playlist,
                      themeMode: _themeMode,
                    )),
                    padding: const EdgeInsets.all(9),
                    child: const Icon(Icons.search_rounded, size: 18),
                  ),
                  const SizedBox(width: 8),
                  GlassPill(
                    onTap: () => _open(FavoritesScreen(
                      playlist: _playlist,
                      themeMode: _themeMode,
                    )),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.favorite_rounded,
                            size: 15, color: AppColors.accentRed),
                        SizedBox(width: 6),
                        Text('المفضلة',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  GlassPill(
                    onTap: _openAppearance,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.palette_rounded, size: 15, color: _accent),
                        const SizedBox(width: 6),
                        const Text('المظهر',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/logo_transparent.webp',
                    height: isLandscape ? 42 : 48,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 6),
                  _buildInfoCapsule(),
                ],
              ),
              _buildClock(),
            ],
          ),
          SizedBox(height: isLandscape ? 20 : 26),
          Center(
            child: Text(
              _playlist.name,
              style: TextStyle(
                  fontSize: 14, color: _accent, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 14),
          isLandscape
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 840),
                    child: Row(
                      children: [
                        Expanded(
                          child: _HeroCard(
                            asset: 'assets/images/card_img_live.webp',
                            label: 'البث المباشر',
                            enabled: _playlist.isLiveEnabled,
                            accent: _accent,
                            height: 200,
                            onTap: _openLive,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _HeroCard(
                            asset: 'assets/images/card_img_movies.webp',
                            label: 'الأفلام',
                            enabled: _playlist.isMoviesEnabled && !_playlist.isDirect,
                            accent: _accent,
                            height: 200,
                            onTap: _openMovies,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _HeroCard(
                            asset: 'assets/images/card_img_series.webp',
                            label: 'المسلسلات',
                            enabled: _playlist.isSeriesEnabled && !_playlist.isDirect,
                            accent: _accent,
                            height: 200,
                            onTap: _openSeries,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    _HeroCard(
                      asset: 'assets/images/card_img_live.webp',
                      label: 'البث المباشر',
                      enabled: _playlist.isLiveEnabled,
                      accent: _accent,
                      height: 155,
                      onTap: _openLive,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _HeroCard(
                            asset: 'assets/images/card_img_movies.webp',
                            label: 'الأفلام',
                            enabled:
                                _playlist.isMoviesEnabled && !_playlist.isDirect,
                            accent: _accent,
                            height: 150,
                            onTap: _openMovies,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _HeroCard(
                            asset: 'assets/images/card_img_series.webp',
                            label: 'المسلسلات',
                            enabled:
                                _playlist.isSeriesEnabled && !_playlist.isDirect,
                            accent: _accent,
                            height: 150,
                            onTap: _openSeries,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
          const SizedBox(height: 18),
          _buildContinueWatching(),
          const SizedBox(height: 18),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Row(
                children: [
                  Expanded(
                    child: _BottomPill(
                      icon: Icons.settings_rounded,
                      label: 'الإعدادات',
                      color: AppColors.accentBlue,
                      onTap: _openSettings,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BottomPill(
                      icon: Icons.refresh_rounded,
                      label: _refreshing ? 'تحديث...' : 'تحديث',
                      color: AppColors.accentSky,
                      onTap: _refreshAll,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BottomPill(
                      icon: Icons.swap_horiz_rounded,
                      label: 'تغيير',
                      color: AppColors.accentOrange,
                      onTap: _switchPlaylist,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BottomPill(
                      icon: Icons.download_rounded,
                      label: 'التنزيلات',
                      color: AppColors.accentGreen,
                      onTap: () => _open(DownloadsScreen(
                        themeMode: _themeMode,
                        palette: _palette,
                      )),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // LAYOUT 3: TV LAUNCHER CLASSIC (`activity_main_classic.xml`)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildClassicRailLayout(BoxConstraints c) {
    final isWide = c.maxWidth >= 620;
    final rail = Container(
      width: isWide ? 182 : double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xCC0B0E17),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _accent.withValues(alpha: 0.28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Image.asset(
              'assets/images/logo_transparent.webp',
              height: 36,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 10),
            Divider(height: 1, color: _accent.withValues(alpha: 0.3)),
            const SizedBox(height: 8),
            _RailItem(
              icon: Icons.live_tv_rounded,
              label: 'بث مباشر',
              accent: _accent,
              badge: 'LIVE',
              onTap: _openLive,
            ),
            _RailItem(
              icon: Icons.movie_rounded,
              label: 'الأفلام',
              accent: _accent,
              onTap: _openMovies,
            ),
            _RailItem(
              icon: Icons.video_library_rounded,
              label: 'المسلسلات',
              accent: _accent,
              onTap: _openSeries,
            ),
            _RailItem(
              icon: Icons.search_rounded,
              label: 'البحث',
              accent: _accent,
              onTap: () => _open(SearchScreen(
                playlist: _playlist,
                themeMode: _themeMode,
              )),
            ),
            _RailItem(
              icon: Icons.favorite_rounded,
              label: 'المفضلة',
              accent: _accent,
              onTap: () => _open(FavoritesScreen(
                playlist: _playlist,
                themeMode: _themeMode,
              )),
            ),
            _RailItem(
              icon: Icons.history_rounded,
              label: 'الأرشيف',
              accent: _accent,
              onTap: () => _open(ArchiveScreen(
                themeMode: _themeMode,
                palette: _palette,
              )),
            ),
            _RailItem(
              icon: Icons.download_rounded,
              label: 'التنزيلات',
              accent: _accent,
              onTap: () => _open(DownloadsScreen(
                themeMode: _themeMode,
                palette: _palette,
              )),
            ),
            _RailItem(
              icon: Icons.workspace_premium_rounded,
              label: 'الاشتراكات',
              accent: AppColors.accentOrange,
              onTap: () => _open(SubscriptionsScreen(
                themeMode: _themeMode,
                palette: _palette,
              )),
            ),
            const Divider(height: 16, color: Colors.white12),
            _RailItem(
              icon: Icons.palette_rounded,
              label: 'تخصيص اللانشر',
              accent: _accent,
              onTap: _openAppearance,
            ),
            _RailItem(
              icon: Icons.settings_rounded,
              label: 'الإعدادات',
              accent: _accent,
              onTap: _openSettings,
            ),
            _RailItem(
              icon: Icons.swap_horiz_rounded,
              label: 'تغيير القائمة',
              accent: AppColors.accentOrange,
              onTap: _switchPlaylist,
            ),
          ],
        ),
      ),
    );

    final mainStage = SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _buildInfoCapsule()),
              const SizedBox(width: 10),
              _buildClock(),
            ],
          ),
          const SizedBox(height: 14),
          // Hero Banner
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                colors: [
                  _accent.withValues(alpha: 0.32),
                  const Color(0xCC0D1421),
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              border: Border.all(color: _accent.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _playlist.name,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_playlist.typeBadgeLabel} • ${_playlist.expiryDate}',
                        style: TextStyle(color: _accent, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _openLive,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('شاهد البث المباشر'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _refreshAll,
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text(_refreshing ? 'جاري التحديث...' : 'تحديث'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (isWide)
                  Image.asset(
                    'assets/images/card_img_live.webp',
                    height: 118,
                    fit: BoxFit.contain,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _HeroCard(
                  asset: 'assets/images/card_img_movies.webp',
                  label: 'الأفلام',
                  enabled: _playlist.isMoviesEnabled && !_playlist.isDirect,
                  accent: _accent,
                  height: 145,
                  onTap: _openMovies,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _HeroCard(
                  asset: 'assets/images/card_img_series.webp',
                  label: 'المسلسلات',
                  enabled: _playlist.isSeriesEnabled && !_playlist.isDirect,
                  accent: _accent,
                  height: 145,
                  onTap: _openSeries,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildContinueWatching(),
        ],
      ),
    );

    if (isWide) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            rail,
            const SizedBox(width: 10),
            Expanded(child: mainStage),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          mainStage,
          const SizedBox(height: 14),
          rail,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        themeMode: _themeMode,
        palette: _palette,
        overlayOpacity: _themeMode == AppThemeModeType.modern ? 0.42 : 0.48,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              switch (_themeMode) {
                case AppThemeModeType.bentoRed:
                  return _buildBentoLayout(constraints);
                case AppThemeModeType.modern:
                  return _buildModernLayout(constraints);
                case AppThemeModeType.tvLauncher:
                  return _buildClassicRailLayout(constraints);
              }
            },
          ),
        ),
      ),
    );
  }
}

class _BentoArtCard extends StatelessWidget {
  final String asset;
  final VoidCallback onTap;
  final Color accent;
  final bool isLoading;

  const _BentoArtCard({
    required this.asset,
    required this.onTap,
    required this.accent,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(asset, fit: BoxFit.fill),
              if (isLoading)
                Container(
                  color: Colors.black54,
                  alignment: Alignment.center,
                  child: CircularProgressIndicator(color: accent, strokeWidth: 2.5),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final String asset;
  final String label;
  final bool enabled;
  final Color accent;
  final double height;
  final VoidCallback onTap;

  const _HeroCard({
    required this.asset,
    required this.label,
    required this.enabled,
    required this.accent,
    required this.height,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.42,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              color: const Color(0x660D1421),
              border: Border.all(
                color: accent.withValues(alpha: enabled ? 0.35 : 0.12),
              ),
            ),
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Expanded(child: Image.asset(asset, fit: BoxFit.contain)),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _BottomPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GlassPill(
      onTap: onTap,
      radius: 16,
      borderColor: color.withValues(alpha: 0.45),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final String? badge;
  final VoidCallback onTap;

  const _RailItem({
    required this.icon,
    required this.label,
    required this.accent,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: AppColors.classicRed,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badge!,
                    style: const TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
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
