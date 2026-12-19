import 'package:material_ui/material_ui.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../services/playlist_service.dart';
import '../services/xtream_service.dart';
import '../widgets/app_background.dart';
import 'playlist_loading_screen.dart';

class LoginScreen extends StatefulWidget {
  final AppThemeModeType themeMode;
  final AppColorPalette palette;
  final void Function(AppThemeModeType mode, AppColorPalette palette)
      onAppearanceChanged;

  const LoginScreen({
    super.key,
    required this.themeMode,
    this.palette = AppColorPalette.classicRed,
    required this.onAppearanceChanged,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  List<AppPlaylistItem> _playlists = [];
  bool _loading = true;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool syncRemote = false}) async {
    if (syncRemote) setState(() => _syncing = true);
    if (syncRemote) {
      await PlaylistService.syncCentralPlaylists(forceRefresh: true);
    }
    final all = await PlaylistService.getAllPlaylists();
    if (!mounted) return;
    setState(() {
      _playlists = all;
      _loading = false;
      _syncing = false;
    });
  }

  Future<void> _selectPlaylist(AppPlaylistItem item) async {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PlaylistLoadingScreen(
          playlist: item,
          themeMode: widget.themeMode,
          palette: widget.palette,
          onAppearanceChanged: widget.onAppearanceChanged,
        ),
      ),
    );
  }

  Future<void> _deleteManual(AppPlaylistItem item) async {
    await PlaylistService.deleteManualPlaylist(item.id);
    await _load();
  }

  void _showAddPlaylistSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _AddPlaylistSheet(
        onSaved: (item) async {
          Navigator.of(ctx).pop();
          await _load();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('تمت إضافة القائمة: ${item.name}')),
            );
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(widget.themeMode, palette: widget.palette);

    return Scaffold(
      body: AppBackground(
        themeMode: widget.themeMode,
        palette: widget.palette,
        overlayOpacity: 0.65,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  children: [
                    Image.asset(
                      'assets/images/logo_transparent.webp',
                      height: 40,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'عالمنا بلص',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'اختر قائمة تشغيل أو أضف اشتراكك',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GlassPill(
                      onTap: _syncing ? null : () => _load(syncRemote: true),
                      padding: const EdgeInsets.all(10),
                      child: _syncing
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: accent,
                              ),
                            )
                          : const Icon(Icons.refresh_rounded, size: 20),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _showAddPlaylistSheet,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('إضافة قائمة'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Playlist grid / empty state
                Expanded(
                  child: _loading
                      ? Center(child: CircularProgressIndicator(color: accent))
                      : _playlists.isEmpty
                          ? Center(
                              child: Container(
                                constraints: const BoxConstraints(maxWidth: 420),
                                padding: const EdgeInsets.all(28),
                                decoration: BoxDecoration(
                                  color: AppColors.glassFill,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(color: AppColors.borderSubtle),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.playlist_add_rounded,
                                      size: 56,
                                      color: accent,
                                    ),
                                    const SizedBox(height: 14),
                                    const Text(
                                      'لا توجد قوائم تشغيل محفوظة حالياً',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'أضف بيانات اشتراك Xtream Codes أو Stalker Portal أو اضغط تحديث لجلب القوائم المركزية.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 20),
                                    ElevatedButton.icon(
                                      onPressed: _showAddPlaylistSheet,
                                      icon: const Icon(Icons.add_rounded),
                                      label: const Text('إضافة قائمة تشغيل'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final cols = constraints.maxWidth >= 900
                                    ? 3
                                    : constraints.maxWidth >= 560
                                        ? 2
                                        : 1;
                                return GridView.builder(
                                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    mainAxisSpacing: 14,
                                    crossAxisSpacing: 14,
                                    childAspectRatio: cols == 1 ? 2.8 : 2.1,
                                  ),
                                  itemCount: _playlists.length,
                                  itemBuilder: (context, i) {
                                    final item = _playlists[i];
                                    return _PlaylistCard(
                                      item: item,
                                      accent: accent,
                                      onTap: () => _selectPlaylist(item),
                                      onDelete: item.isCentral
                                          ? null
                                          : () => _deleteManual(item),
                                    );
                                  },
                                );
                              },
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

class _PlaylistCard extends StatelessWidget {
  final AppPlaylistItem item;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const _PlaylistCard({
    required this.item,
    required this.accent,
    required this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xCC0D1421),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: item.isCentral
                  ? accent.withValues(alpha: 0.45)
                  : AppColors.borderSubtle,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  item.isStalker
                      ? Icons.tv_rounded
                      : item.isDirect
                          ? Icons.bolt_rounded
                          : Icons.live_tv_rounded,
                  color: accent,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _MiniTag(label: item.typeBadgeLabel, color: accent),
                        if (item.isCentral)
                          const _MiniTag(
                            label: 'مركزية',
                            color: AppColors.accentGreen,
                          ),
                        _MiniTag(
                          label: item.expiryDate,
                          color: AppColors.textMuted,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.accentRed,
                  ),
                )
              else
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: AppColors.textMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _AddPlaylistSheet extends StatefulWidget {
  final ValueChanged<AppPlaylistItem> onSaved;

  const _AddPlaylistSheet({required this.onSaved});

  @override
  State<_AddPlaylistSheet> createState() => _AddPlaylistSheetState();
}

class _AddPlaylistSheetState extends State<_AddPlaylistSheet> {
  final _formKey = GlobalKey<FormState>();
  String _type = 'xtream';
  final _nameCtrl = TextEditingController();
  final _serverCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _macCtrl = TextEditingController();
  final _jsonCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _serverCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    _macCtrl.dispose();
    _jsonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      AppPlaylistItem item;
      if (_type == 'xtream') {
        final server = XtreamService.cleanServerUrl(_serverCtrl.text);
        final exp = await XtreamService.verifyLogin(
          serverUrl: server,
          username: _userCtrl.text,
          password: _passCtrl.text,
        );
        if (exp == null) {
          setState(() {
            _saving = false;
            _error = 'تعذر التحقق من بيانات الخادم أو اسم المستخدم/كلمة المرور.';
          });
          return;
        }
        item = AppPlaylistItem(
          id: '',
          name: _nameCtrl.text.trim(),
          serverUrl: server,
          username: _userCtrl.text.trim(),
          password: _passCtrl.text.trim(),
          expiryDate: exp,
          playlistType: 'xtream',
        );
      } else if (_type == 'stalker') {
        item = AppPlaylistItem(
          id: '',
          name: _nameCtrl.text.trim(),
          serverUrl: _serverCtrl.text.trim(),
          username: _macCtrl.text.trim().toUpperCase(),
          macAddress: _macCtrl.text.trim().toUpperCase(),
          expiryDate: 'Stalker',
          playlistType: 'stalker',
        );
      } else {
        final parsed = PlaylistService.parsePlaylistPayload(
          id: '',
          name: _nameCtrl.text.trim(),
          rawJson: _jsonCtrl.text.trim(),
        );
        if (parsed == null) {
          setState(() {
            _saving = false;
            _error = 'صيغة JSON غير صحيحة.';
          });
          return;
        }
        item = parsed;
      }

      final saved = await PlaylistService.addManualPlaylist(item);
      widget.onSaved(saved);
    } catch (e) {
      setState(() {
        _saving = false;
        _error = 'حدث خطأ: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'إضافة قائمة تشغيل جديدة',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'xtream', label: Text('Xtream')),
                  ButtonSegment(value: 'stalker', label: Text('Stalker')),
                  ButtonSegment(value: 'direct', label: Text('JSON')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() {
                  _type = s.first;
                  _error = null;
                }),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'اسم القائمة'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'أدخل اسم القائمة' : null,
              ),
              const SizedBox(height: 12),
              if (_type == 'xtream' || _type == 'stalker') ...[
                TextFormField(
                  controller: _serverCtrl,
                  decoration: InputDecoration(
                    labelText: _type == 'xtream'
                        ? 'رابط الخادم (http://example.com:8080)'
                        : 'رابط بوابة Stalker (Portal URL)',
                  ),
                  keyboardType: TextInputType.url,
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'أدخل رابط الخادم' : null,
                ),
                const SizedBox(height: 12),
              ],
              if (_type == 'xtream') ...[
                TextFormField(
                  controller: _userCtrl,
                  decoration: const InputDecoration(labelText: 'اسم المستخدم'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'أدخل اسم المستخدم' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passCtrl,
                  decoration: const InputDecoration(labelText: 'كلمة المرور'),
                  obscureText: true,
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'أدخل كلمة المرور' : null,
                ),
              ],
              if (_type == 'stalker') ...[
                TextFormField(
                  controller: _macCtrl,
                  decoration: const InputDecoration(
                    labelText: 'عنوان MAC (00:1A:79:XX:XX:XX)',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'أدخل عنوان MAC' : null,
                ),
              ],
              if (_type == 'direct') ...[
                TextFormField(
                  controller: _jsonCtrl,
                  decoration: const InputDecoration(
                    labelText: 'محتوى JSON (يحتوي على groups)',
                    alignLabelWithHint: true,
                  ),
                  maxLines: 5,
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'أدخل JSON' : null,
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.accentRed, fontSize: 12.5),
                ),
              ],
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('حفظ وتشغيل القائمة'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
