import 'package:material_ui/material_ui.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../services/builtin_models.dart';
import '../services/search_helper.dart';
import '../services/shoffree_service.dart';
import '../services/wecima_service.dart';
import '../widgets/app_background.dart';
import 'player_screen.dart';

/// Movies & Series screen for built-in lists:
/// - `gntv` (List 4)          -> `WecimaService`
/// - `drama`/`ostora` (1 & 3) -> `ShoffreeService`
class BuiltinVodScreen extends StatefulWidget {
  final AppPlaylistItem playlist;
  final bool isSeries;
  final AppThemeModeType themeMode;

  const BuiltinVodScreen({
    super.key,
    required this.playlist,
    required this.isSeries,
    required this.themeMode,
  });

  @override
  State<BuiltinVodScreen> createState() => _BuiltinVodScreenState();
}

class _BuiltinVodScreenState extends State<BuiltinVodScreen> {
  List<(String, String)> _cats = [];
  List<BuiltinVodItem> _items = [];
  String _selectedSlug = 'all';
  String _query = '';
  bool _loading = true;
  bool _resolving = false;
  String? _error;

  bool get _useWecima => widget.playlist.playlistType.toLowerCase() == 'gntv';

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
      final cats = _useWecima
          ? (widget.isSeries
              ? await WecimaService.getSeriesCategories()
              : await WecimaService.getMovieCategories())
          : (widget.isSeries
              ? ShoffreeService.seriesCategories
              : ShoffreeService.movieCategories);
      final items = _useWecima
          ? await WecimaService.loadItems(isSeries: widget.isSeries)
          : await ShoffreeService.loadItems(isSeries: widget.isSeries);
      if (!mounted) return;
      setState(() {
        _cats = cats;
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تحميل المحتوى: $e';
      });
    }
  }

  Future<void> _selectCat(String slug) async {
    setState(() {
      _selectedSlug = slug;
      _loading = true;
    });
    try {
      final items = _useWecima
          ? await WecimaService.loadItems(isSeries: widget.isSeries, categorySlug: slug)
          : await ShoffreeService.loadItems(isSeries: widget.isSeries, categorySlug: slug);
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openItem(BuiltinVodItem item) async {
    if (item.isSeries) {
      setState(() => _resolving = true);
      final eps = _useWecima
          ? await WecimaService.getSeriesEpisodes(item.id)
          : await ShoffreeService.getSeriesEpisodes(item.id);
      if (!mounted) return;
      setState(() => _resolving = false);

      if (eps.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لا توجد حلقات متاحة حالياً')),
        );
        return;
      }

      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.cardBg,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          builder: (_, sc) => ListView.builder(
            controller: sc,
            padding: const EdgeInsets.all(16),
            itemCount: eps.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    item.name,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                );
              }
              final ep = eps[i - 1];
              return ListTile(
                leading: CircleAvatar(child: Text('${ep.episodeNum}')),
                title: Text(ep.title),
                trailing: const Icon(Icons.play_circle_fill_rounded,
                    color: AppColors.accentSky),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _playStream('${item.name} - ${ep.title}', ep.id, item.poster, 'episode');
                },
              );
            },
          ),
        ),
      );
    } else {
      await _playStream(item.name, item.id, item.poster, 'movie');
    }
  }

  Future<void> _playStream(
    String title,
    String targetId,
    String poster,
    String type,
  ) async {
    setState(() => _resolving = true);
    final res = _useWecima
        ? await WecimaService.resolveStream(targetId)
        : await ShoffreeService.resolveStream(targetId);
    if (!mounted) return;
    setState(() => _resolving = false);

    if (res == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر استخراج رابط التشغيل حالياً')),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          title: title,
          url: res.$1,
          image: poster,
          contentId: targetId,
          contentType: type,
          headers: res.$2,
          isLive: false,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(widget.themeMode);
    final filtered =
        _items.where((e) => SearchNormalizer.matches(e.name, _query)).toList();

    return Scaffold(
      body: AppBackground(
        themeMode: widget.themeMode,
        overlayOpacity: 0.72,
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.arrow_back_ios_new_rounded),
                        ),
                        Expanded(
                          child: Text(
                            widget.isSeries ? 'المسلسلات' : 'الأفلام',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 200,
                          height: 40,
                          child: TextField(
                            onChanged: (v) => setState(() => _query = v),
                            decoration: const InputDecoration(
                              hintText: 'ابحث...',
                              prefixIcon: Icon(Icons.search_rounded, size: 18),
                              contentPadding: EdgeInsets.symmetric(horizontal: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_cats.isNotEmpty)
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        scrollDirection: Axis.horizontal,
                        itemCount: _cats.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final (slug, label) = _cats[i];
                          final selected = slug == _selectedSlug;
                          return ChoiceChip(
                            label: Text(label),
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
                            onSelected: (_) => _selectCat(slug),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: _loading
                        ? Center(child: CircularProgressIndicator(color: accent))
                        : _error != null
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(_error!,
                                        style: const TextStyle(color: AppColors.accentRed)),
                                    const SizedBox(height: 10),
                                    ElevatedButton(
                                      onPressed: _loadInitial,
                                      child: const Text('إعادة المحاولة'),
                                    ),
                                  ],
                                ),
                              )
                            : filtered.isEmpty
                                ? const Center(child: Text('لا توجد نتائج مطابقة'))
                                : LayoutBuilder(
                                    builder: (context, constraints) {
                                      final cols = constraints.maxWidth >= 900
                                          ? 6
                                          : constraints.maxWidth >= 600
                                              ? 4
                                              : 3;
                                      return GridView.builder(
                                        padding: const EdgeInsets.all(14),
                                        gridDelegate:
                                            SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: cols,
                                          mainAxisSpacing: 12,
                                          crossAxisSpacing: 12,
                                          childAspectRatio: 0.64,
                                        ),
                                        itemCount: filtered.length,
                                        itemBuilder: (_, i) {
                                          final m = filtered[i];
                                          return GestureDetector(
                                            onTap: () => _openItem(m),
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: AppColors.cardBg,
                                                borderRadius: BorderRadius.circular(14),
                                                border: Border.all(
                                                    color: AppColors.borderSubtle),
                                              ),
                                              clipBehavior: Clip.antiAlias,
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  Expanded(
                                                    child: NetImage(
                                                      url: m.poster,
                                                      borderRadius: 0,
                                                      fallbackIcon: widget.isSeries
                                                          ? Icons.video_library_rounded
                                                          : Icons.movie_rounded,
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
              ),
              if (_resolving)
                Container(
                  color: Colors.black54,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: accent),
                      const SizedBox(height: 10),
                      const Text('جاري تجهيز المشاهدة...'),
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
