import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme.dart';
import '../services/activation_service.dart';
import '../widgets/app_background.dart';

/// Subscriptions / Activation Paywall mirroring Android's `SubscriptionsActivity`
/// with activation code input, paste button, Telegram contact, and QR code.
class SubscriptionsScreen extends StatefulWidget {
  final AppThemeModeType themeMode;
  final AppColorPalette palette;

  const SubscriptionsScreen({
    super.key,
    this.themeMode = AppThemeModeType.bentoRed,
    this.palette = AppColorPalette.classicRed,
  });

  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen> {
  final _codeCtrl = TextEditingController();
  bool _checking = false;
  String? _message;
  bool _isSuccess = false;

  @override
  void initState() {
    super.initState();
    if (ActivationService.current.activeCode.isNotEmpty) {
      _codeCtrl.text = ActivationService.current.activeCode;
    }
  }

  Future<void> _activate() async {
    setState(() {
      _checking = true;
      _message = null;
    });
    final (ok, msg) = await ActivationService.activate(_codeCtrl.text);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _isSuccess = ok;
      _message = msg;
    });
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isNotEmpty) {
      _codeCtrl.text = text;
    }
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentFor(widget.themeMode, palette: widget.palette);
    final st = ActivationService.current;
    final tgUrl = st.telegramUrl.isNotEmpty ? st.telegramUrl : 'https://t.me/airx4';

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
                      'الاشتراكات والتفعيل',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 740),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: const Color(0xCC0D1421),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: accent.withValues(alpha: 0.45)),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 28,
                        runSpacing: 20,
                        children: [
                          SizedBox(
                            width: 360,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.workspace_premium_rounded,
                                        color: AppColors.accentOrange, size: 28),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'تفعيل الباقات المميزة',
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  st.isActivated && st.activeCode.isNotEmpty
                                      ? 'حالة الاشتراك: مفعّل (${st.activeLabel.isNotEmpty ? st.activeLabel : st.activeCode})'
                                      : 'أدخل كود التفعيل للوصول إلى جميع الباقات والمميزات',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: st.isActivated && st.activeCode.isNotEmpty
                                        ? AppColors.accentGreen
                                        : AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                TextField(
                                  controller: _codeCtrl,
                                  decoration: InputDecoration(
                                    labelText: 'كود التفعيل',
                                    suffixIcon: IconButton(
                                      onPressed: _paste,
                                      tooltip: 'لصق',
                                      icon: const Icon(Icons.content_paste_rounded),
                                    ),
                                  ),
                                ),
                                if (_message != null) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    _message!,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: _isSuccess
                                          ? AppColors.accentGreen
                                          : AppColors.accentRed,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: _checking ? null : _activate,
                                  icon: _checking
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.verified_rounded),
                                  label: const Text('تفعيل الكود الآن'),
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    final u = Uri.tryParse(tgUrl);
                                    if (u != null) {
                                      launchUrl(u, mode: LaunchMode.externalApplication);
                                    }
                                  },
                                  icon: const Icon(Icons.telegram_rounded,
                                      color: AppColors.accentSky),
                                  label: Text(st.getCodeText),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                QrImageView(
                                  data: tgUrl,
                                  size: 136,
                                  backgroundColor: Colors.white,
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'تواصل معنا عبر تيليجرام',
                                  style: TextStyle(
                                    color: Color(0xFF0D1421),
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
