import 'package:material_ui/material_ui.dart';
import '../core/models.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';
import '../services/playlist_service.dart';
import '../services/search_helper.dart';
import '../services/stalker_service.dart';
import '../services/xtream_service.dart';
import '../widgets/app_background.dart';
import 'player_screen.dart';

class LiveTvScreen extends StatefulWidget {
  final AppPlaylistItem playlist;
  final AppThemeModeType themeMode;

  const LiveTvScreen({
    super.key,
    required this.playlist,
    required this.themeMode,
  });

  @override
  State<LiveTvScreen> createState() => _LiveTvScreenState();
}

class _LiveTvScreenState extends State<LiveTvScreen> {
  List<CategoryItem> _categories = [];
  List<LiveChannel> _channels = [];
  List<DirectGroup> _directGroups = [];
  Set<String> _favIds = {};
  String _selectedCatId = 'all';
  String _query = '';
  bool _loading = true;
  bool _loadingChannels = false;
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
      final favs = await StorageService.instance.getFavorites();
      _favIds = favs.where((f) => f.type == 'live').map((f) => f.id).toSet();

      if (widget.playlist.isDirect) {
        final groups = PlaylistService.parseDirectGroups(widget.playlist.rawJson);
        _directGroups = groups;
        _categories = [
          const CategoryItem(id: 'all', name: 'الكل'),
          ...groups.map((g) => CategoryItem(id: g.id, name: g.title)),
        ];
        _channels = groups.expand((g) => g.channels).toList();
      } else if (widget.playlist.isStalker) {
        final cats = await StalkerService.getLiveCategories(widget.playlist);
        _categories = [const CategoryItem(id: 'all', name: 'الكل'), ...cats];
        _channels = await StalkerService.getLiveChannels(widget.playlist);
      } else {
        final cats = await XtreamService.getLiveCategories(widget.playlist);
        _categories = [const CategoryItem(id: 'all', name: 'الكل'), ...cats];
        _channels = await XtreamService.getLiveStreams(widget.playlist);
      }
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تحميل القنوات: $e';
      });
    }
  }

  Future<void> _selectCategory(String id) async {
    setState(() {
      _selectedCatId = id;
      _loadingChannels = true;
    });
    try {
      List<LiveChannel> list;
      if (widget.playlist.isDirect) {
        list = id == 'all'
            ? _directGroups.expand((g) => g.channels).toList()
            : _directGroups
                .firstWhere((g) => g.id == id, orElse: () => const DirectGroup(id: '', title: '', channels: []))
                .channels;
      } else if (widget.playlist.isStalker) {
        list = await StalkerService.getLiveChannels(
          widget.playlist,
          categoryId: id == 'all' ? null : id,
        );
      } else {
        list = await XtreamService.getLiveStreams(
          widget.playlist,
          categoryId: id == 'all' ? null : id,
        );
      }
      if (!mounted) return;
      setState(() {
        _channels = list;
        _loadingChannels = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingChannels = false);
    }
  }

  Future<void> _playChannel(LiveChannel ch) async {
    String? url = ch.directUrl;
    if (url == null || url.isEmpty) {
      if (widget.playlist.isStalker && ch.cmd != null && ch.cmd!.isNotEmpty) {
        url = await StalkerService.createLiveLink(widget.playlist, ch.cmd!);
      } else {
        url = XtreamService.buildLiveUrl(widget.playlist, ch.id);
      }
    }
    if (!mounted) return;
    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر استخراج رابط القناة')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          title: ch.name,
          url: url!,
          image: ch.logo,
          contentId: ch.id.toString(),
          contentType: 'live',
          isLive: true,
          headers: ch.headers,
        ),
      ),
    );
  }

  Future<void> _toggleFav(LiveChannel ch) async {
    final url = ch.directUrl ?? XtreamService.buildLiveUrl(widget.playlist, ch.id);
    final added = await StorageService.instance.toggleFavorite(FavoriteItem(
      id: ch.id.toString(),
      type: 'live',
      title: ch.name,
      image: ch.logo,
      streamUrl: url,
      addedAt: DateTime.now().millisecondsSinceEpoch,
    ));
    if (!mounted) return;
    setState(() {
      if (added) {
        _favIds.add(ch.id.toString());
      } else {
        _favIds.remove(ch.id.toString());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(widget.themeMode);
    final filtered = _channels
        .where((c) => SearchNormalizer.matches(c.name, _query))
        .toList();

    return Scaffold(
      body: AppBackground(
        themeMode: widget.themeMode,
        overlayOpacity: 0.72,
        child: SafeArea(
          child: Column(
            children: [
              // App bar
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
                        'البث المباشر',
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                      ),
                    ),
                    SizedBox(
                      width: 210,
                      height: 40,
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: const InputDecoration(
                          hintText: 'ابحث عن قناة...',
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
                // Category Chips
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
                          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                        ),
                        onSelected: (_) => _selectCategory(cat.id),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                // Channels Grid
                Expanded(
                  child: _loadingChannels
                      ? Center(child: CircularProgressIndicator(color: accent))
                      : filtered.isEmpty
                          ? const Center(child: Text('لا توجد قنوات مطابقة'))
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final cols = constraints.maxWidth >= 900
                                    ? 5
                                    : constraints.maxWidth >= 600
                                        ? 3
                                        : 2;
                                return GridView.builder(
                                  padding: const EdgeInsets.all(14),
                                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    mainAxisSpacing: 12,
                                    crossAxisSpacing: 12,
                                    childAspectRatio: 1.15,
                                  ),
                                  itemCount: filtered.length,
                                  itemBuilder: (_, i) {
                                    final ch = filtered[i];
                                    final isFav = _favIds.contains(ch.id.toString());
                                    return Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: () => _playChannel(ch),
                                        borderRadius: BorderRadius.circular(16),
                                        child: Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: const Color(0xCC0D1421),
                                            borderRadius: BorderRadius.circular(16),
                                            border: Border.all(color: AppColors.borderSubtle),
                                          ),
                                          child: Stack(
                                            children: [
                                              Column(
                                                children: [
                                                  Expanded(
                                                    child: Padding(
                                                      padding: const EdgeInsets.all(6),
                                                      child: NetImage(
                                                        url: ch.logo,
                                                        fit: BoxFit.contain,
                                                        fallbackIcon: Icons.live_tv_rounded,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    ch.name,
                                                    maxLines: 2,
                                                    textAlign: TextAlign.center,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              Positioned(
                                                top: 0,
                                                left: 0,
                                                child: InkWell(
                                                  onTap: () => _toggleFav(ch),
                                                  child: Icon(
                                                    isFav
                                                        ? Icons.favorite_rounded
                                                        : Icons.favorite_border_rounded,
                                                    size: 18,
                                                    color: isFav
                                                        ? AppColors.accentRed
                                                        : AppColors.textMuted,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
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
