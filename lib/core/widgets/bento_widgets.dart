import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../router/app_router.dart';
import '../theme/app_theme.dart';

/// Shared Bento card surface (`24px` radius, subtle hairline border).
class BentoCard extends StatelessWidget {
  const BentoCard({
    super.key,
    required this.child,
    this.color = AppTheme.surface,
    this.borderColor,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.radius = AppTheme.cardRadius,
  });

  final Widget child;
  final Color color;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final effectiveBorder = borderColor ??
        (color == AppTheme.surface ? AppTheme.border : Colors.transparent);

    return Material(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: effectiveBorder == Colors.transparent
                ? null
                : Border.all(color: effectiveBorder, width: 1.0),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Subtle staggered card entrance animation respecting `MediaQuery.disableAnimations`.
class StaggeredEntrance extends StatelessWidget {
  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
    this.baseDuration = const Duration(milliseconds: 300),
  });

  final int index;
  final Widget child;
  final Duration baseDuration;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final delayMs = (index * 55).clamp(0, 320);
    final total = Duration(milliseconds: baseDuration.inMilliseconds + delayMs);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: total,
      curve: const Cubic(0.2, 0.0, 0.0, 1.0),
      builder: (context, value, child) {
        final offset = (1.0 - value) * 14.0;
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, offset),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Animated 10-segment vertical pill bar transitioning from soft sage to deep
/// forest pine (`#2A4E46`).
class VerticalSegmentedWellnessBar extends StatelessWidget {
  const VerticalSegmentedWellnessBar({
    super.key,
    required this.score,
    this.segments = 10,
  });

  final int score;
  final int segments;

  static const List<Color> _ramp = [
    Color(0xFFC3EBE0),
    Color(0xFFA8CFC4),
    Color(0xFF96C0B5),
    Color(0xFF7FA99E),
    Color(0xFF6A9489),
    Color(0xFF5A7E75),
    Color(0xFF4B7067),
    Color(0xFF41655D),
    Color(0xFF335850),
    Color(0xFF2A4E46),
  ];

  @override
  Widget build(BuildContext context) {
    final targetFraction = (score.clamp(0, 100) / 100.0);
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    Widget buildBar(double progress) {
      final activeCount = (progress * segments).round().clamp(0, segments);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(segments, (i) {
          // Top segment is highest index
          final rankFromBottom = segments - 1 - i;
          final isActive = rankFromBottom < activeCount;
          final colorIndex = ((rankFromBottom / (segments - 1)) * (_ramp.length - 1))
              .round()
              .clamp(0, _ramp.length - 1);
          return Container(
            width: 18,
            height: 7,
            margin: EdgeInsets.only(bottom: i == segments - 1 ? 0 : 4),
            decoration: BoxDecoration(
              color: isActive ? _ramp[colorIndex] : const Color(0xFFECEEEB),
              borderRadius: BorderRadius.circular(999),
            ),
          );
        }),
      );
    }

    if (disableAnim) {
      return buildBar(targetFraction);
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: targetFraction),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => buildBar(value),
    );
  }
}

/// Soft breathing pulse wrapper respecting `MediaQuery.disableAnimations`.
class BreathingPulse extends StatefulWidget {
  const BreathingPulse({
    super.key,
    required this.active,
    required this.child,
    this.minScale = 0.97,
    this.maxScale = 1.03,
    this.duration = const Duration(milliseconds: 1400),
  });

  final bool active;
  final Widget child;
  final double minScale;
  final double maxScale;
  final Duration duration;

  @override
  State<BreathingPulse> createState() => _BreathingPulseState();
}

class _BreathingPulseState extends State<BreathingPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant BreathingPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    if (widget.active && !disableAnim) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
        _controller.value = 0.5;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_controller.value);
        final scale = widget.minScale + (widget.maxScale - widget.minScale) * t;
        return Transform.scale(scale: scale, child: child);
      },
      child: widget.child,
    );
  }
}

/// Opens the calm Quick Check-In bottom sheet from the centered `+` nav button.
Future<void> showQuickCheckInSheet(
  BuildContext context,
  AppStrings s,
) async {
  HapticFeedback.selectionClick();
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppTheme.surface,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.quickCheckInTitle,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              _QuickSheetTile(
                icon: Icons.directions_walk_rounded,
                tint: AppTheme.pastelMint,
                title: s.shortWalkCheck,
                subtitle: s.modeCameraTab,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.push(AppRoutes.gait);
                },
              ),
              const SizedBox(height: 10),
              _QuickSheetTile(
                icon: Icons.balance_rounded,
                tint: AppTheme.pastelSky,
                title: s.modeImuTab,
                subtitle: s.imuTitle,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.push('${AppRoutes.gait}?tab=sway');
                },
              ),
              const SizedBox(height: 10),
              _QuickSheetTile(
                icon: Icons.psychology_alt_rounded,
                tint: AppTheme.pastelLavender,
                title: s.shortCognitive,
                subtitle: s.cogCombinedTitle,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.push(AppRoutes.cognitive);
                },
              ),
              const SizedBox(height: 10),
              _QuickSheetTile(
                icon: Icons.alt_route_rounded,
                tint: AppTheme.pastelPeach,
                title: s.shortDualTask,
                subtitle: s.cardDualTaskTitle,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.push(AppRoutes.dualTask);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _QuickSheetTile extends StatelessWidget {
  const _QuickSheetTile({
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BentoCard(
      color: tint,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      radius: 20,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppTheme.forestPine, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.north_east_rounded,
            size: 20,
            color: AppTheme.textPrimary,
          ),
        ],
      ),
    );
  }
}

/// Floating Bento bottom navigation dock mapped strictly to real routes:
/// Home (`/home`), Trends (`/dashboard`), `+` (Quick Check-In sheet),
/// Games (`/cognitive`), Settings (`/settings`).
class FloatingBentoNavBar extends StatelessWidget {
  const FloatingBentoNavBar({
    super.key,
    required this.currentRoute,
    required this.s,
  });

  final String currentRoute;
  final AppStrings s;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Container(
        height: 74,
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppTheme.border, width: 1.0),
          boxShadow: const [AppTheme.floatingNavShadow],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            Expanded(
              child: _NavTabItem(
                icon: Icons.home_rounded,
                label: s.navHome,
                active: currentRoute == AppRoutes.home,
                onTap: () {
                  if (currentRoute != AppRoutes.home) {
                    context.go(AppRoutes.home);
                  }
                },
              ),
            ),
            Expanded(
              child: _NavTabItem(
                icon: Icons.show_chart_rounded,
                label: s.navTrends,
                active: currentRoute == AppRoutes.dashboard,
                onTap: () {
                  if (currentRoute != AppRoutes.dashboard) {
                    context.push(AppRoutes.dashboard);
                  }
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Semantics(
                button: true,
                label: s.quickCheckInTitle,
                child: Material(
                  color: AppTheme.forestPine,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: () => showQuickCheckInSheet(context, s),
                    customBorder: const CircleBorder(),
                    child: const SizedBox(
                      width: 56,
                      height: 56,
                      child: Icon(
                        Icons.add_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _NavTabItem(
                icon: Icons.psychology_alt_rounded,
                label: s.navGames,
                active: currentRoute == AppRoutes.cognitive,
                onTap: () {
                  if (currentRoute != AppRoutes.cognitive) {
                    context.push(AppRoutes.cognitive);
                  }
                },
              ),
            ),
            Expanded(
              child: _NavTabItem(
                icon: Icons.settings_rounded,
                label: s.navSettings,
                active: currentRoute == AppRoutes.settings,
                onTap: () {
                  if (currentRoute != AppRoutes.settings) {
                    context.push(AppRoutes.settings);
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = active ? AppTheme.forestPine : AppTheme.textSecondary;
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 56,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: fg, size: 24),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Safe back button helper preserving stack navigation and falling back to `/home`.
Widget buildSafeBackButton(
  BuildContext context, {
  VoidCallback? customBack,
}) {
  return Padding(
    padding: const EdgeInsets.only(left: 8),
    child: Center(
      child: Material(
        color: AppTheme.surface,
        shape: const CircleBorder(
          side: BorderSide(color: AppTheme.border, width: 1.0),
        ),
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            if (customBack != null) {
              customBack();
            } else if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.home);
            }
          },
          customBorder: const CircleBorder(),
          child: const SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              Icons.arrow_back_rounded,
              color: AppTheme.textPrimary,
              size: 24,
            ),
          ),
        ),
      ),
    ),
  );
}
