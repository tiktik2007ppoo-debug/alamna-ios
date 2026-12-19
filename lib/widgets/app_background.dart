import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';
import '../core/theme.dart';

class AppBackground extends StatelessWidget {
  final Widget child;
  final AppThemeModeType themeMode;
  final AppColorPalette palette;
  final double overlayOpacity;

  const AppBackground({
    super.key,
    required this.child,
    this.themeMode = AppThemeModeType.bentoRed,
    this.palette = AppColorPalette.classicRed,
    this.overlayOpacity = 0.55,
  });

  @override
  Widget build(BuildContext context) {
    final useRed = AppTheme.useRedWallpaper(themeMode, palette: palette);
    final bgAsset = useRed
        ? 'assets/images/bg_classic_red_wallpaper.webp'
        : 'assets/images/app_bg.webp';

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          bgAsset,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(color: AppColors.bgDark),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.bgDark.withValues(alpha: overlayOpacity * 0.8),
                AppColors.bgDark.withValues(alpha: overlayOpacity),
                AppColors.bgDark.withValues(alpha: (overlayOpacity + 0.25).clamp(0.0, 0.96)),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class GlassPill extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final Color? fillColor;
  final double radius;

  const GlassPill({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.borderColor,
    this.fillColor,
    this.radius = 999,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fillColor ?? const Color(0xB80D1421),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? const Color(0x2EFFFFFF),
          width: 1,
        ),
      ),
      child: child,
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: content,
      ),
    );
  }
}

class NetImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double borderRadius;
  final IconData fallbackIcon;

  const NetImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.borderRadius = 12,
    this.fallbackIcon = Icons.live_tv_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final clean = url.trim();
    if (clean.isEmpty || !clean.startsWith('http')) {
      return _fallback();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: CachedNetworkImage(
        imageUrl: clean,
        fit: fit,
        placeholder: (_, _) => Shimmer.fromColors(
          baseColor: AppColors.surfaceCard,
          highlightColor: const Color(0xFF22335C),
          child: Container(color: AppColors.surfaceCard),
        ),
        errorWidget: (_, _, _) => _fallback(),
      ),
    );
  }

  Widget _fallback() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      alignment: Alignment.center,
      child: Icon(
        fallbackIcon,
        color: AppColors.textMuted.withValues(alpha: 0.7),
        size: 32,
      ),
    );
  }
}
