import 'package:material_ui/material_ui.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../services/playlist_service.dart';
import '../services/search_helper.dart';
import '../services/stalker_service.dart';
import '../services/xtream_service.dart';
import '../widgets/app_background.dart';
import 'player_screen.dart';
import 'series_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  final AppPlaylistItem playlist;
  final AppThemeModeType themeMode;

  const SearchScreen({
    super.key,
    required this.playlist,
    required this.themeMode,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();
  List<LiveChannel> _allLive = [];
  List<VodItem> _allMovies = [];
  List<SeriesItem> _allSeries = [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    try {
      if (widget.playlist.isDirect) {
        final groups = PlaylistService.parseDirectGroups(widget.playlist.rawJson);
        _allLive = groups.expand((g) => g.channels).toList();
      } else if (widget.playlist.isStalker) {
        _allLive = await StalkerService.getLiveChannels(widget.playlist);
      } else {
        final results = await Future.wait([
          widget.playlist.isLiveEnabled
              ? XtreamService.getLiveStreams(widget.playlist).catchError((_) => <LiveChannel>[])
              : Future.value(<LiveChannel>[]),
          widget.playlist.isMoviesEnabled
              ? XtreamService.getVodStreams(widget.playlist).catchError((_) => <VodItem>[])
              : Future.value(<VodItem>[]),
          widget.playlist.isSeriesEnabled
              ? XtreamService.getSeries(widget.playlist).catchError((_) => <SeriesItem>[])
              : Future.value(<SeriesItem>[]),
        ]);
        _allLive = results[0] as List<LiveChannel>;
        _allMovies = results[1] as List<VodItem>;
        _allSeries = results[2] as List<SeriesItem>;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(widget.themeMode);
    final liveHits = _query.trim().isEmpty
        ? <LiveChannel>[]
        : _allLive.where((c) => SearchNormalizer.matches(c.name, _query)).take(20).toList();
    final movieHits = _query.trim().isEmpty
        ? <VodItem>[]
        : _allMovies.where((m) => SearchNormalizer.matches(m.name, _query)).take(20).toList();
    final seriesHits = _query.trim().isEmpty
        ? <SeriesItem>[]
        : _allSeries.where((s) => SearchNormalizer.matches(s.name, _query)).take(20).toList();

    return Scaffold(
      body: AppBackground(
        themeMode: widget.themeMode,
        overlayOpacity: 0.8,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        autofocus: true,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: 'ابحث في القنوات والأفلام والمسلسلات...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _ctrl.clear();
                                    setState(() => _query = '');
                                  },
                                  icon: const Icon(Icons.clear_rounded),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: accent),
                            const SizedBox(height: 12),
                            const Text('جاري فهرسة المحتوى للبحث الموحد...'),
                          ],
                        ),
                      )
                    : _query.trim().isEmpty
                        ? const Center(
                            child: Text(
                              'اكتب اسم قناة أو فيلم أو مسلسل للبحث الفوري',
                              style: TextStyle(color: AppColors.textMuted),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.all(14),
                            children: [
                              if (liveHits.isNotEmpty) ...[
                                Text('القنوات (${liveHits.length})',
                                    style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                ...liveHits.map((ch) => ListTile(
                                      leading: SizedBox(
                                        width: 44,
                                        height: 44,
                                        child: NetImage(url: ch.logo, fit: BoxFit.contain),
                                      ),
                                      title: Text(ch.name),
                                      trailing: const Icon(Icons.play_arrow_rounded),
                                      onTap: () async {
                                        final url = ch.directUrl ??
                                            (widget.playlist.isStalker && ch.cmd != null
                                                ? await StalkerService.createLiveLink(
                                                    widget.playlist, ch.cmd!)
                                                : XtreamService.buildLiveUrl(
                                                    widget.playlist, ch.id));
                                        if (!context.mounted || url == null) return;
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => PlayerScreen(
                                              title: ch.name,
                                              url: url,
                                              image: ch.logo,
                                              contentId: ch.id.toString(),
                                              contentType: 'live',
                                              isLive: true,
                                              headers: ch.headers,
                                            ),
                                          ),
                                        );
                                      },
                                    )),
                                const SizedBox(height: 14),
                              ],
                              if (movieHits.isNotEmpty) ...[
                                Text('الأفلام (${movieHits.length})',
                                    style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                ...movieHits.map((m) => ListTile(
                                      leading: SizedBox(
                                        width: 44,
                                        height: 60,
                                        child: NetImage(
                                          url: m.poster,
                                          fallbackIcon: Icons.movie_rounded,
                                        ),
                                      ),
                                      title: Text(m.name),
                                      trailing: const Icon(Icons.play_arrow_rounded),
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => PlayerScreen(
                                            title: m.name,
                                            url: XtreamService.buildVodUrl(
                                              widget.playlist,
                                              m.id,
                                              m.extension,
                                            ),
                                            image: m.poster,
                                            contentId: m.id.toString(),
                                            contentType: 'movie',
                                            isLive: false,
                                          ),
                                        ),
                                      ),
                                    )),
                                const SizedBox(height: 14),
                              ],
                              if (seriesHits.isNotEmpty) ...[
                                Text('المسلسلات (${seriesHits.length})',
                                    style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                ...seriesHits.map((s) => ListTile(
                                      leading: SizedBox(
                                        width: 44,
                                        height: 60,
                                        child: NetImage(
                                          url: s.cover,
                                          fallbackIcon: Icons.video_library_rounded,
                                        ),
                                      ),
                                      title: Text(s.name),
                                      trailing: const Icon(Icons.chevron_right_rounded),
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => SeriesDetailScreen(
                                            playlist: widget.playlist,
                                            item: s,
                                            themeMode: widget.themeMode,
                                          ),
                                        ),
                                      ),
                                    )),
                              ],
                              if (liveHits.isEmpty &&
                                  movieHits.isEmpty &&
                                  seriesHits.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.all(32),
                                  child: Center(
                                    child: Text('لا توجد نتائج مطابقة لبحثك'),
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
