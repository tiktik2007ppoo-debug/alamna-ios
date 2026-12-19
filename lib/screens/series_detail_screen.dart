import 'package:material_ui/material_ui.dart';
import '../core/models.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';
import '../services/xtream_service.dart';
import '../widgets/app_background.dart';
import 'player_screen.dart';

class SeriesDetailScreen extends StatefulWidget {
  final AppPlaylistItem playlist;
  final SeriesItem item;
  final AppThemeModeType themeMode;

  const SeriesDetailScreen({
    super.key,
    required this.playlist,
    required this.item,
    required this.themeMode,
  });

  @override
  State<SeriesDetailScreen> createState() => _SeriesDetailScreenState();
}

class _SeriesDetailScreenState extends State<SeriesDetailScreen> {
  SeriesDetails? _details;
  int _selectedSeason = 1;
  bool _loading = true;
  bool _isFav = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final fav = await StorageService.instance.isFavorite(widget.item.id.toString(), 'series');
    try {
      final d = await XtreamService.getSeriesInfo(widget.playlist, widget.item);
      if (!mounted) return;
      final firstSeason = d.seasons.keys.toList()..sort();
      setState(() {
        _details = d;
        _isFav = fav;
        _selectedSeason = firstSeason.isNotEmpty ? firstSeason.first : 1;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isFav = fav;
        _loading = false;
        _error = 'تعذر تحميل حلقات المسلسل: $e';
      });
    }
  }

  Future<void> _toggleFav() async {
    final added = await StorageService.instance.toggleFavorite(FavoriteItem(
      id: widget.item.id.toString(),
      type: 'series',
      title: widget.item.name,
      image: widget.item.cover,
      addedAt: DateTime.now().millisecondsSinceEpoch,
    ));
    if (mounted) setState(() => _isFav = added);
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(widget.themeMode);
    final seasons = (_details?.seasons.keys.toList() ?? [])..sort();
    final episodes = _details?.seasons[_selectedSeason] ?? [];

    return Scaffold(
      body: AppBackground(
        themeMode: widget.themeMode,
        overlayOpacity: 0.78,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                    ),
                    Expanded(
                      child: Text(
                        widget.item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      onPressed: _toggleFav,
                      icon: Icon(
                        _isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: _isFav ? AppColors.accentRed : Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? Center(child: CircularProgressIndicator(color: accent))
                    : _error != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_error!, style: const TextStyle(color: AppColors.accentRed)),
                                const SizedBox(height: 10),
                                ElevatedButton(onPressed: _load, child: const Text('إعادة المحاولة')),
                              ],
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 110,
                                    height: 165,
                                    child: NetImage(
                                      url: widget.item.cover,
                                      borderRadius: 14,
                                      fallbackIcon: Icons.video_library_rounded,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          widget.item.name,
                                          style: const TextStyle(
                                            fontSize: 19,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        if (widget.item.rating.isNotEmpty)
                                          Text('⭐ ${widget.item.rating}',
                                              style: const TextStyle(color: AppColors.accentOrange)),
                                        if (widget.item.genre.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(widget.item.genre,
                                              style: TextStyle(color: accent, fontSize: 12.5)),
                                        ],
                                        if (widget.item.plot.isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            widget.item.plot,
                                            style: const TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              if (seasons.isNotEmpty)
                                SizedBox(
                                  height: 42,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: seasons.length,
                                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                                    itemBuilder: (_, i) {
                                      final sNum = seasons[i];
                                      final selected = sNum == _selectedSeason;
                                      return ChoiceChip(
                                        label: Text('الموسم $sNum'),
                                        selected: selected,
                                        selectedColor: accent.withValues(alpha: 0.3),
                                        onSelected: (_) =>
                                            setState(() => _selectedSeason = sNum),
                                      );
                                    },
                                  ),
                                ),
                              const SizedBox(height: 14),
                              ...episodes.map(
                                (ep) => Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: accent.withValues(alpha: 0.18),
                                      child: Text(
                                        '${ep.episodeNum}',
                                        style: TextStyle(
                                          color: accent,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      ep.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                    ),
                                    subtitle: ep.duration.isNotEmpty
                                        ? Text(ep.duration,
                                            style: const TextStyle(
                                                color: AppColors.textMuted, fontSize: 12))
                                        : null,
                                    trailing: Icon(Icons.play_circle_fill_rounded, color: accent),
                                    onTap: () {
                                      final url = XtreamService.buildEpisodeUrl(
                                        widget.playlist,
                                        ep.id,
                                        ep.extension,
                                      );
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => PlayerScreen(
                                            title: '${widget.item.name} - ${ep.title}',
                                            url: url,
                                            image: ep.thumbnail.isNotEmpty
                                                ? ep.thumbnail
                                                : widget.item.cover,
                                            contentId: 'ep_${ep.id}',
                                            contentType: 'episode',
                                            isLive: false,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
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
