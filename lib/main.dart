import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'core/storage_service.dart';
import 'core/theme.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.bgDark,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  await StorageService.instance.init();
  final savedTheme = await StorageService.instance.getThemeMode();
  final savedPalette = await StorageService.instance.getColorPalette();
  runApp(AlammnaApp(initialTheme: savedTheme, initialPalette: savedPalette));
}

class AlammnaApp extends StatefulWidget {
  final AppThemeModeType initialTheme;
  final AppColorPalette initialPalette;

  const AlammnaApp({
    super.key,
    this.initialTheme = AppThemeModeType.bentoRed,
    this.initialPalette = AppColorPalette.classicRed,
  });

  @override
  State<AlammnaApp> createState() => _AlammnaAppState();
}

class _AlammnaAppState extends State<AlammnaApp> {
  late AppThemeModeType _themeMode;
  late AppColorPalette _palette;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialTheme;
    _palette = widget.initialPalette;
  }

  void _setAppearance(AppThemeModeType mode, AppColorPalette palette) {
    setState(() {
      _themeMode = mode;
      _palette = palette;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'عالمنا بلص',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(_themeMode, palette: _palette),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: SplashScreen(
        themeMode: _themeMode,
        palette: _palette,
        onAppearanceChanged: _setAppearance,
      ),
    );
  }
}
