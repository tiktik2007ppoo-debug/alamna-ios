import 'package:material_ui/material_ui.dart';
import '../core/models.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';
import '../widgets/app_background.dart';
import 'player_screen.dart';
import 'series_detail_screen.dart';

class FavoritesScreen extends StatefulWidget {
  final AppPlaylistItem playlist;
  final AppThemeModeType themeMode;

  const FavoritesScreen({
    super.key,
    required this.playlist,
    required this.themeMode,
  });

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  List<FavoriteItem> _favorites = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _load();
  }

  Future<void> _load() async {
    final favs = await StorageService.instance.getFavorites();
    if (!mounted) return;
    setState(() {
      _favorites = favs;
      _loading = false;
    });
  }

  Future<void> _remove(FavoriteItem item) async {
    await StorageService.instance.toggleFavorite(item);
    await _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Widget _buildList(String type) {
    final items = _favorites.where((f) => f.type == type).toList();
    if (items.isEmpty) {
      return const Center(
        child: Text(
          'لا توجد عناصر في المفضلة هنا بعد',
          style: TextStyle(color: AppColors.textMuted),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final f = items[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: SizedBox(
              width: 52,
              height: 52,
              child: NetImage(
                url: f.image,
                fit: type == 'live' ? BoxFit.contain : BoxFit.cover,
                borderRadius: 10,
                fallbackIcon: type == 'live'
                    ? Icons.live_tv_rounded
                    : type == 'movie'
                        ? Icons.movie_rounded
                        : Icons.video_library_rounded,
              ),
            ),
            title: Text(
              f.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            trailing: IconButton(
              onPressed: () => _remove(f),
              icon: const Icon(Icons.delete_outline_rounded,
                  color: AppColors.accentRed),
            ),
            onTap: () {
              if (type == 'series') {
                final sid = int.tryParse(f.id) ?? 0;
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SeriesDetailScreen(
                      playlist: widget.playlist,
                      item: SeriesItem(id: sid, name: f.title, cover: f.image),
                      themeMode: widget.themeMode,
                    ),
                  ),
                );
              } else if (f.streamUrl.isNotEmpty) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PlayerScreen(
                      title: f.title,
                      url: f.streamUrl,
                      image: f.image,
                      contentId: f.id,
                      contentType: type,
                      isLive: type == 'live',
                    ),
                  ),
                );
              }
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(widget.themeMode);

    return Scaffold(
      body: AppBackground(
        themeMode: widget.themeMode,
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
                    'المفضلة',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              TabBar(
                controller: _tabs,
                indicatorColor: accent,
                labelColor: Colors.white,
                unselectedLabelColor: AppColors.textMuted,
                tabs: const [
                  Tab(text: 'القنوات'),
                  Tab(text: 'الأفلام'),
                  Tab(text: 'المسلسلات'),
                ],
              ),
              Expanded(
                child: _loading
                    ? Center(child: CircularProgressIndicator(color: accent))
                    : TabBarView(
                        controller: _tabs,
                        children: [
                          _buildList('live'),
                          _buildList('movie'),
                          _buildList('series'),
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
