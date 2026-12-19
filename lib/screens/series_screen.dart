import 'package:material_ui/material_ui.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../services/search_helper.dart';
import '../services/xtream_service.dart';
import '../widgets/app_background.dart';
import 'series_detail_screen.dart';

class SeriesScreen extends StatefulWidget {
  final AppPlaylistItem playlist;
  final AppThemeModeType themeMode;

  const SeriesScreen({
    super.key,
    required this.playlist,
    required this.themeMode,
  });

  @override
  State<SeriesScreen> createState() => _SeriesScreenState();
}

class _SeriesScreenState extends State<SeriesScreen> {
  List<CategoryItem> _categories = [];
  List<SeriesItem> _series = [];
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
      final cats = await XtreamService.getSeriesCategories(widget.playlist);
      final items = await XtreamService.getSeries(widget.playlist);
      if (!mounted) return;
      setState(() {
        _categories = [const CategoryItem(id: 'all', name: 'الكل'), ...cats];
        _series = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تحميل المسلسلات: $e';
      });
    }
  }

  Future<void> _selectCategory(String id) async {
    setState(() {
      _selectedCatId = id;
      _loadingList = true;
    });
    try {
      final list = await XtreamService.getSeries(
        widget.playlist,
        categoryId: id == 'all' ? null : id,
      );
      if (!mounted) return;
      setState(() {
        _series = list;
        _loadingList = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingList = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(widget.themeMode);
    final filtered = _series
        .where((s) => SearchNormalizer.matches(s.name, _query))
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
                        'المسلسلات',
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                      ),
                    ),
                    SizedBox(
                      width: 210,
                      height: 40,
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: const InputDecoration(
                          hintText: 'ابحث عن مسلسل...',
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
                          ? const Center(child: Text('لا توجد مسلسلات مطابقة'))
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
                                    final s = filtered[i];
                                    return GestureDetector(
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => SeriesDetailScreen(
                                            playlist: widget.playlist,
                                            item: s,
                                            themeMode: widget.themeMode,
                                          ),
                                        ),
                                      ),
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
                                                url: s.cover,
                                                borderRadius: 0,
                                                fallbackIcon: Icons.video_library_rounded,
                                              ),
                                            ),
                                            Padding(
                                              padding: const EdgeInsets.all(8),
                                              child: Text(
                                                s.name,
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
