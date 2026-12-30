import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Compact square geometric "g" monogram for GatiMitra.
///
/// Includes a safe [errorBuilder] fallback so UI layout never breaks
/// even if assets are unavailable.
class GatiMitraIcon extends StatelessWidget {
  const GatiMitraIcon({
    super.key,
    this.size = 32,
    this.semanticLabel = 'GatiMitra',
  });

  final double size;
  final String semanticLabel;

  static const String assetPath = 'assets/logo/gatimitra_icon_clean.png';

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: semanticLabel,
      errorBuilder: (context, error, stackTrace) => Icon(
        Icons.spa_rounded,
        size: size * 0.78,
        color: AppTheme.forestPine,
      ),
    );
  }
}

/// Horizontal brand mark + "GatiMitra" wordmark lockup.
///
/// Includes a safe [errorBuilder] fallback so UI layout never breaks.
class GatiMitraLockup extends StatelessWidget {
  const GatiMitraLockup({
    super.key,
    this.height = 36,
    this.semanticLabel = 'GatiMitra',
  });

  final double height;
  final String semanticLabel;

  static const String assetPath = 'assets/logo/gatimitra_lockup_clean.png';

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: semanticLabel,
      errorBuilder: (context, error, stackTrace) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.spa_rounded,
            size: height * 0.75,
            color: AppTheme.forestPine,
          ),
          const SizedBox(width: 8),
          Text(
            'GatiMitra',
            style: TextStyle(
              fontSize: height * 0.58,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
