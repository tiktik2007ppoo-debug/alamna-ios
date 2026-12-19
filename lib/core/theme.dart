import 'package:material_ui/material_ui.dart';

/// App color palette & theme definitions mirroring Android's `AppThemeHelper`.
class AppColors {
  static const Color bgDark = Color(0xFF030508);
  static const Color cardBg = Color(0xFF0D1421);
  static const Color surfaceDark = Color(0xFF0C101D);
  static const Color surfaceCard = Color(0xFF14203D);
  static const Color launcherBg = Color(0xFF050A18);

  static const Color accentBlue = Color(0xFF1E88E5);
  static const Color accentSky = Color(0xFF38BDF8);
  static const Color accentCyan = Color(0xFF6AB6C8);
  static const Color accentOrange = Color(0xFFFF8F00);
  static const Color accentRed = Color(0xFFCF6679);
  static const Color classicRed = Color(0xFFE50914);
  static const Color classicRedSoft = Color(0xFFF87171);
  static const Color accentGreen = Color(0xFF00E676);
  static const Color accentPurple = Color(0xFFBB86FC);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFCBD5E1);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color borderSubtle = Color(0x26FFFFFF);
  static const Color glassFill = Color(0xB30D1421);
}

/// Exact 3 layout modes matching Android `AppThemeHelper`:
/// 1. [bentoRed]   -> `activity_main_bento.xml` (default Bento grid)
/// 2. [modern]     -> `activity_main.xml` (3 centered cards + neon bottom pills)
/// 3. [tvLauncher] -> `activity_main_classic.xml` (RTL glassmorphic navigation rail + hero stage)
enum AppThemeModeType { bentoRed, modern, tvLauncher }

/// Accent color palette (works across Bento / TV Launcher just like Android).
enum AppColorPalette { classicRed, modernBlue }

extension AppThemeModeLabel on AppThemeModeType {
  String get arabicLabel {
    switch (this) {
      case AppThemeModeType.bentoRed:
        return 'البينتو (الافتراضي)';
      case AppThemeModeType.modern:
        return 'الحديث (3 بطاقات)';
      case AppThemeModeType.tvLauncher:
        return 'لانشر التلفاز الكلاسيك';
    }
  }

  String get subtitle {
    switch (this) {
      case AppThemeModeType.bentoRed:
        return 'شبكة Bento الكاملة بالبطاقات الفنية';
      case AppThemeModeType.modern:
        return 'تصميم البطاقات الثلاث العائمة والشريط السفلي';
      case AppThemeModeType.tvLauncher:
        return 'شريط جانبي زجاجي ومنصة عرض رئيسية';
    }
  }
}

class AppTheme {
  static const String fontFamily = 'meme';

  static Color accentFor(
    AppThemeModeType mode, {
    AppColorPalette palette = AppColorPalette.classicRed,
  }) {
    if (mode == AppThemeModeType.modern || palette == AppColorPalette.modernBlue) {
      return AppColors.accentSky;
    }
    return AppColors.classicRed;
  }

  static Color primaryFor(
    AppThemeModeType mode, {
    AppColorPalette palette = AppColorPalette.classicRed,
  }) {
    if (mode == AppThemeModeType.modern || palette == AppColorPalette.modernBlue) {
      return AppColors.accentBlue;
    }
    return AppColors.classicRed;
  }

  static bool useRedWallpaper(
    AppThemeModeType mode, {
    AppColorPalette palette = AppColorPalette.classicRed,
  }) {
    if (mode == AppThemeModeType.modern) return false;
    return palette == AppColorPalette.classicRed;
  }

  static ThemeData build(
    AppThemeModeType mode, {
    AppColorPalette palette = AppColorPalette.classicRed,
  }) {
    final primary = primaryFor(mode, palette: palette);
    final secondary = accentFor(mode, palette: palette);

    final colorScheme = ColorScheme.dark(
      primary: primary,
      secondary: secondary,
      surface: AppColors.cardBg,
      error: AppColors.accentRed,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: AppColors.bgDark,
      colorScheme: colorScheme,
      cardTheme: CardThemeData(
        color: AppColors.cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xCC0C101D),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: secondary, width: 1.5),
        ),
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceCard,
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          color: Colors.white,
          fontSize: 13,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
