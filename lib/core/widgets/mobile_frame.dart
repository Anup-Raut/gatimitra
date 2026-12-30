import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Mobile-first frame: full-bleed on phones, centered max-width 480px on desktop.
class MobileFrame extends StatelessWidget {
  const MobileFrame({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth > AppTheme.maxMobileFrameWidth;
        if (!isDesktop) {
          return child;
        }
        return ColoredBox(
          color: AppTheme.desktopBackdrop,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppTheme.maxMobileFrameWidth,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 28,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}
