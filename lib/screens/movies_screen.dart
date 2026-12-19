import 'package:material_ui/material_ui.dart';
import '../core/models.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';
import '../services/search_helper.dart';
import '../services/xtream_service.dart';
import '../widgets/app_background.dart';
import 'player_screen.dart';

class MoviesScreen extends StatefulWidget {
  final AppPlaylistItem playlist;
  final AppThemeModeType themeMode;

  const MoviesScreen({
    super.key,
    required this.playlist,
    required this.themeMode,
  });

  @override
  State<MoviesScreen> createState() => _MoviesScreenState();
}

class _MoviesScreenState extends State<MoviesScreen> {
  List<CategoryItem> _categories = [];
  List<VodItem> _movies = [];
  String _selectedCatId = 'all';
  String _query = '';
  bool _loading = true;
  bool _loadingList = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cats = await XtreamService.getVodCategories(widget.playlist);
      final items = await XtreamService.getVodStreams(widget.playlist);
      if (!mounted) return;
      setState(() {
        _categories = [const CategoryItem(id: 'all', name: 'الكل'), ...cats];
        _movies = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تحميل الأفلام: $e';
      });
    }
  }

  Future<void> _selectCategory(String id) async {
    setState(() {
      _selectedCatId = id;
      _loadingList = true;
    });
    try {
      final list = await XtreamService.getVodStreams(
        widget.playlist,
        categoryId: id == 'all' ? null : id,
      );
      if (!mounted) return;
      setState(() {
        _movies = list;
        _loadingList = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingList = false);
    }
  }

  void _openDetail(VodItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _MovieDetailSheet(
        playlist: widget.playlist,
        item: item,
        accent: AppTheme.accentFor(widget.themeMode),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(widget.themeMode);
    final filtered = _movies
        .where((m) => SearchNormalizer.matches(m.name, _query))
        .toList();

    return Scaffold(
      body: AppBackground(
        themeMode: widget.themeMode,
        overlayOpacity: 0.72,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                    ),
                    const Expanded(
                      child: Text(
                        'الأفلام',
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                      ),
                    ),
                    SizedBox(
                      width: 210,
                      height: 40,
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: const InputDecoration(
                          hintText: 'ابحث عن فيلم...',
                          prefixIcon: Icon(Icons.search_rounded, size: 18),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_loading)
                Expanded(child: Center(child: CircularProgressIndicator(color: accent)))
              else if (_error != null)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, style: const TextStyle(color: AppColors.accentRed)),
                        const SizedBox(height: 12),
                        ElevatedButton(onPressed: _loadInitial, child: const Text('إعادة المحاولة')),
                      ],
                    ),
                  ),
                )
              else ...[
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    scrollDirection: Axis.horizontal,
                    itemCount: _categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final cat = _categories[i];
                      final selected = cat.id == _selectedCatId;
                      return ChoiceChip(
                        label: Text(cat.name),
                        selected: selected,
                        selectedColor: accent.withValues(alpha: 0.28),
                        backgroundColor: const Color(0xAA0D1421),
                        side: BorderSide(
                          color: selected ? accent : AppColors.borderSubtle,
                        ),
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : AppColors.textSecondary,
                          fontSize: 12,
                        ),
                        onSelected: (_) => _selectCategory(cat.id),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: _loadingList
                      ? Center(child: CircularProgressIndicator(color: accent))
                      : filtered.isEmpty
                          ? const Center(child: Text('لا توجد أفلام مطابقة'))
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final cols = constraints.maxWidth >= 900
                                    ? 6
                                    : constraints.maxWidth >= 600
                                        ? 4
                                        : 3;
                                return GridView.builder(
                                  padding: const EdgeInsets.all(14),
                                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    mainAxisSpacing: 12,
                                    crossAxisSpacing: 12,
                                    childAspectRatio: 0.64,
                                  ),
                                  itemCount: filtered.length,
                                  itemBuilder: (_, i) {
                                    final m = filtered[i];
                                    return GestureDetector(
                                      onTap: () => _openDetail(m),
                                      child: Container(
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
                                                url: m.poster,
                                                borderRadius: 0,
                                                fallbackIcon: Icons.movie_rounded,
                                              ),
                                            ),
                                            Padding(
                                              padding: const EdgeInsets.all(8),
                                              child: Text(
                                                m.name,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MovieDetailSheet extends StatefulWidget {
  final AppPlaylistItem playlist;
  final VodItem item;
  final Color accent;

  const _MovieDetailSheet({
    required this.playlist,
    required this.item,
    required this.accent,
  });

  @override
  State<_MovieDetailSheet> createState() => _MovieDetailSheetState();
}

class _MovieDetailSheetState extends State<_MovieDetailSheet> {
  late VodItem _item;
  bool _isFav = false;

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _load();
  }

  Future<void> _load() async {
    final fav = await StorageService.instance.isFavorite(_item.id.toString(), 'movie');
    if (mounted) setState(() => _isFav = fav);
    final enriched = await XtreamService.enrichVodInfo(widget.playlist, _item);
    if (mounted) setState(() => _item = enriched);
  }

  Future<void> _toggleFav() async {
    final url = XtreamService.buildVodUrl(widget.playlist, _item.id, _item.extension);
    final added = await StorageService.instance.toggleFavorite(FavoriteItem(
      id: _item.id.toString(),
      type: 'movie',
      title: _item.name,
      image: _item.poster,
      streamUrl: url,
      addedAt: DateTime.now().millisecondsSinceEpoch,
    ));
    if (mounted) setState(() => _isFav = added);
  }

  void _play() {
    final url = XtreamService.buildVodUrl(widget.playlist, _item.id, _item.extension);
    Navigator.of(context).pop();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          title: _item.name,
          url: url,
          image: _item.poster,
          contentId: _item.id.toString(),
          contentType: 'movie',
          isLive: false,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            height: 165,
            child: NetImage(
              url: _item.poster,
              borderRadius: 14,
              fallbackIcon: Icons.movie_rounded,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _item.name,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    if (_item.rating.isNotEmpty)
                      Text('⭐ ${_item.rating}',
                          style: const TextStyle(color: AppColors.accentOrange, fontSize: 12)),
                    if (_item.releaseDate.isNotEmpty)
                      Text(_item.releaseDate,
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ],
                ),
                if (_item.genre.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(_item.genre,
                      style: TextStyle(color: widget.accent, fontSize: 12)),
                ],
                if (_item.plot.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _item.plot,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _play,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('مشاهدة الآن'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.outlined(
                      onPressed: _toggleFav,
                      icon: Icon(
                        _isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: _isFav ? AppColors.accentRed : Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
