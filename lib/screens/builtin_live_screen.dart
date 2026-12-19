import 'package:material_ui/material_ui.dart';
import '../core/models.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';
import '../services/ayman_service.dart';
import '../services/builtin_models.dart';
import '../services/drama_service.dart';
import '../services/elahmad_service.dart';
import '../services/gntv_service.dart';
import '../services/ostora_service.dart';
import '../services/search_helper.dart';
import '../widgets/app_background.dart';
import 'player_screen.dart';

/// Unified live TV browser powering all 5 built-in Alammna Plus providers:
/// - `drama`   -> DramaService   (List 1)
/// - `yacine`  -> AymanService   (List 2, with Elahmad fallback)
/// - `ostora`  -> OstoraService  (List 3)
/// - `gntv`    -> GnTvService    (List 4)
/// - `elahmad` -> ElahmadService (List 5)
class BuiltinLiveScreen extends StatefulWidget {
  final AppPlaylistItem playlist;
  final AppThemeModeType themeMode;

  const BuiltinLiveScreen({
    super.key,
    required this.playlist,
    required this.themeMode,
  });

  @override
  State<BuiltinLiveScreen> createState() => _BuiltinLiveScreenState();
}

class _BuiltinLiveScreenState extends State<BuiltinLiveScreen> {
  List<BuiltinCategory> _rootCats = [];
  List<BuiltinCategory> _subCats = [];
  List<BuiltinChannel> _channels = [];
  final List<BuiltinCategory> _folderStack = [];
  Set<String> _favIds = {};
  BuiltinCategory? _selectedRoot;
  String _query = '';
  bool _loading = true;
  bool _loadingPage = false;
  bool _resolving = false;
  String? _error;

  String get _provider => widget.playlist.playlistType.toLowerCase();

  @override
  void initState() {
    super.initState();
    _loadRoots();
  }

  Future<void> _loadRoots({bool force = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final favs = await StorageService.instance.getFavorites();
      _favIds = favs.where((f) => f.type == 'live').map((f) => f.id).toSet();

      List<BuiltinCategory> cats;
      switch (_provider) {
        case 'drama':
          cats = await DramaService.getCategories(force: force);
          break;
        case 'yacine':
          cats = await AymanService.getCategories(force: force);
          break;
        case 'ostora':
          cats = await OstoraService.getInitialCategories(force: force);
          break;
        case 'gntv':
          cats = await GnTvService.getCategories(force: force);
          break;
        case 'elahmad':
        default:
          cats = await ElahmadService.getCategories(force: force);
          break;
      }

      if (!mounted) return;
      setState(() {
        _rootCats = cats;
        _loading = false;
      });
      if (cats.isNotEmpty) {
        await _openCategory(cats.first, isRoot: true, force: force);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تحميل الباقات: $e';
      });
    }
  }

  Future<void> _openCategory(
    BuiltinCategory cat, {
    required bool isRoot,
    bool force = false,
  }) async {
    setState(() {
      if (isRoot) {
        _selectedRoot = cat;
        _folderStack.clear();
      } else {
        _folderStack.add(cat);
      }
      _loadingPage = true;
      _error = null;
    });

    try {
      BuiltinCategoryPage page;
      switch (_provider) {
        case 'drama':
          final list = await DramaService.getChannelsByTopic(cat.id, force: force);
          page = BuiltinCategoryPage(channels: list);
          break;
        case 'yacine':
          final list = await AymanService.getChannels(cat.id, force: force);
          page = BuiltinCategoryPage(channels: list);
          break;
        case 'ostora':
          page = await OstoraService.getCategoryPage(cat.id, force: force);
          break;
        case 'gntv':
          page = await GnTvService.getCategoryContent(cat, force: force);
          break;
        case 'elahmad':
        default:
          page = await ElahmadService.getCategoryContent(cat, force: force);
          break;
      }

      if (!mounted) return;
      setState(() {
        _subCats = page.subCategories;
        _channels = page.channels;
        _loadingPage = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingPage = false;
        _error = 'تعذر تحميل محتوى الباقة: $e';
      });
    }
  }

  Future<void> _goBackFolder() async {
    if (_folderStack.isEmpty) return;
    _folderStack.removeLast();
    final target = _folderStack.isNotEmpty ? _folderStack.removeLast() : _selectedRoot;
    if (target != null) {
      await _openCategory(target, isRoot: _folderStack.isEmpty && target == _selectedRoot);
    }
  }

  Future<void> _playChannel(BuiltinChannel ch) async {
    if (_resolving) return;
    setState(() => _resolving = true);
    try {
      List<BuiltinStreamSource> sources;
      switch (_provider) {
        case 'drama':
          sources = await DramaService.getChannelSources(ch.id);
          break;
        case 'ostora':
          sources = await OstoraService.resolveChannelSources(ch);
          break;
        case 'gntv':
          sources = await GnTvService.resolveChannelSources(ch);
          break;
        case 'yacine':
        case 'elahmad':
        default:
          sources = ch.presetSources;
          break;
      }
      if (!mounted) return;
      setState(() => _resolving = false);

      if (sources.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لا توجد روابط بث متاحة لهذه القناة حالياً')),
        );
        return;
      }

      BuiltinStreamSource chosen = sources.first;
      if (sources.length > 1) {
        final picked = await showModalBottomSheet<BuiltinStreamSource>(
          context: context,
          backgroundColor: AppColors.cardBg,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'اختر جودة البث - ${ch.name}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                ...sources.map(
                  (s) => ListTile(
                    leading: const Icon(Icons.high_quality_rounded,
                        color: AppColors.accentSky),
                    title: Text(s.label),
                    onTap: () => Navigator.of(ctx).pop(s),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
        if (picked == null || !mounted) return;
        chosen = picked;
      }

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PlayerScreen(
            title: ch.name,
            url: chosen.url,
            image: ch.logo,
            contentId: '${_provider}_${ch.id}',
            contentType: 'live',
            isLive: true,
            headers: chosen.headers,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _resolving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تشغيل القناة: $e')),
      );
    }
  }

  Future<void> _toggleFav(BuiltinChannel ch) async {
    final key = '${_provider}_${ch.id}';
    final added = await StorageService.instance.toggleFavorite(FavoriteItem(
      id: key,
      type: 'live',
      title: ch.name,
      image: ch.logo,
      streamUrl: ch.presetSources.isNotEmpty ? ch.presetSources.first.url : '',
      addedAt: DateTime.now().millisecondsSinceEpoch,
    ));
    if (!mounted) return;
    setState(() {
      if (added) {
        _favIds.add(key);
      } else {
        _favIds.remove(key);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(widget.themeMode);

    final filteredSubs =
        _subCats.where((c) => SearchNormalizer.matches(c.name, _query)).toList();
    final filteredChs =
        _channels.where((c) => SearchNormalizer.matches(c.name, _query)).toList();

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
                          onPressed: () {
                            if (_folderStack.isNotEmpty) {
                              _goBackFolder();
                            } else {
                              Navigator.of(context).pop();
                            }
                          },
                          icon: const Icon(Icons.arrow_back_ios_new_rounded),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.playlist.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (_folderStack.isNotEmpty)
                                Text(
                                  _folderStack.last.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: accent),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 190,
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
                        IconButton(
                          onPressed: () => _loadRoots(force: true),
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                  ),
                  if (_loading)
                    Expanded(
                      child: Center(child: CircularProgressIndicator(color: accent)),
                    )
                  else if (_error != null && _rootCats.isEmpty)
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: AppColors.accentRed),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () => _loadRoots(force: true),
                                child: const Text('إعادة المحاولة'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else ...[
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        scrollDirection: Axis.horizontal,
                        itemCount: _rootCats.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final cat = _rootCats[i];
                          final selected = _selectedRoot?.id == cat.id;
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
                            onSelected: (_) => _openCategory(cat, isRoot: true),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: _loadingPage
                          ? Center(child: CircularProgressIndicator(color: accent))
                          : (filteredSubs.isEmpty && filteredChs.isEmpty)
                              ? const Center(child: Text('لا توجد قنوات في هذه الباقة'))
                              : LayoutBuilder(
                                  builder: (context, constraints) {
                                    final cols = constraints.maxWidth >= 900
                                        ? 5
                                        : constraints.maxWidth >= 600
                                            ? 3
                                            : 2;
                                    final total = filteredSubs.length + filteredChs.length;
                                    return GridView.builder(
                                      padding: const EdgeInsets.all(14),
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: cols,
                                        mainAxisSpacing: 12,
                                        crossAxisSpacing: 12,
                                        childAspectRatio: 1.12,
                                      ),
                                      itemCount: total,
                                      itemBuilder: (_, i) {
                                        if (i < filteredSubs.length) {
                                          final sub = filteredSubs[i];
                                          return InkWell(
                                            onTap: () => _openCategory(sub, isRoot: false),
                                            borderRadius: BorderRadius.circular(16),
                                            child: Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: accent.withValues(alpha: 0.14),
                                                borderRadius: BorderRadius.circular(16),
                                                border: Border.all(
                                                    color: accent.withValues(alpha: 0.4)),
                                              ),
                                              child: Column(
                                                children: [
                                                  Expanded(
                                                    child: sub.logo.startsWith('http')
                                                        ? NetImage(
                                                            url: sub.logo,
                                                            fit: BoxFit.contain,
                                                            fallbackIcon: Icons.folder_rounded,
                                                          )
                                                        : Icon(Icons.folder_rounded,
                                                            size: 42, color: accent),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    sub.name,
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
                                            ),
                                          );
                                        }
                                        final ch = filteredChs[i - filteredSubs.length];
                                        final favKey = '${_provider}_${ch.id}';
                                        final isFav = _favIds.contains(favKey);
                                        return InkWell(
                                          onTap: () => _playChannel(ch),
                                          borderRadius: BorderRadius.circular(16),
                                          child: Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: const Color(0xCC0D1421),
                                              borderRadius: BorderRadius.circular(16),
                                              border: Border.all(
                                                  color: AppColors.borderSubtle),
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
                                                          fallbackIcon:
                                                              Icons.live_tv_rounded,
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
                                        );
                                      },
                                    );
                                  },
                                ),
                    ),
                  ],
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
                      const Text('جاري استخراج رابط البث...'),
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
