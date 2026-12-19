import 'package:material_ui/material_ui.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';
import '../widgets/app_background.dart';
import 'player_screen.dart';

/// Offline Downloads Manager mirroring Android's `DownloadsActivity`.
class DownloadsScreen extends StatefulWidget {
  final AppThemeModeType themeMode;
  final AppColorPalette palette;

  const DownloadsScreen({
    super.key,
    this.themeMode = AppThemeModeType.bentoRed,
    this.palette = AppColorPalette.classicRed,
  });

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  Future<void> _load() async {
    final list = await StorageService.instance.getDownloads();
    if (!mounted) return;
    setState(() {
      _items = list;
      _loading = false;
    });
  }

  Future<void> _deleteAt(Map<String, dynamic> item) async {
    final next = List<Map<String, dynamic>>.from(_items)
      ..removeWhere((e) => e['id'] == item['id']);
    await StorageService.instance.saveDownloads(next);
    if (mounted) setState(() => _items = next);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Widget _buildTab(bool isSeries, Color accent) {
    final list = _items.where((e) => (e['isSeries'] == true) == isSeries).toList();
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.download_for_offline_outlined,
              size: 58,
              color: accent.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 12),
            Text(
              isSeries
                  ? 'لا توجد حلقات محمّلة حالياً'
                  : 'لا توجد أفلام محمّلة حالياً',
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final item = list[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: SizedBox(
              width: 48,
              height: 64,
              child: NetImage(
                url: (item['poster'] ?? '').toString(),
                fallbackIcon: isSeries
                    ? Icons.video_library_rounded
                    : Icons.movie_rounded,
              ),
            ),
            title: Text(
              (item['title'] ?? '').toString(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              (item['status'] ?? 'جاهز للمشاهدة').toString(),
              style: TextStyle(color: accent, fontSize: 12),
            ),
            trailing: IconButton(
              onPressed: () => _deleteAt(item),
              icon: const Icon(Icons.delete_outline_rounded,
                  color: AppColors.accentRed),
            ),
            onTap: () {
              final url = (item['url'] ?? '').toString();
              if (url.isNotEmpty) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PlayerScreen(
                      title: (item['title'] ?? '').toString(),
                      url: url,
                      image: (item['poster'] ?? '').toString(),
                      contentId: (item['id'] ?? '').toString(),
                      contentType: isSeries ? 'episode' : 'movie',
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
    final accent = AppTheme.accentFor(widget.themeMode, palette: widget.palette);
    return Scaffold(
      body: AppBackground(
        themeMode: widget.themeMode,
        palette: widget.palette,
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
                  const Expanded(
                    child: Text(
                      'التنزيلات أوفلاين',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              TabBar(
                controller: _tabs,
                indicatorColor: accent,
                labelColor: Colors.white,
                unselectedLabelColor: AppColors.textMuted,
                tabs: const [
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
                          _buildTab(false, accent),
                          _buildTab(true, accent),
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
