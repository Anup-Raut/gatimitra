import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/app_router.dart';
import '../../core/services/api_service.dart';
import '../../core/services/wellness_scorer_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bento_widgets.dart';
import '../../core/widgets/gatimitra_brand.dart';
import 'demo_switcher_sheet.dart';

/// Bento Home Hub for GatiMitra.
///
/// Every metric (`Check-ins`, `Weekly Streak`, `Avg Speed`, `Wellness Index`,
/// `10-segment pill bar`, `This Week` S-M-T-W-T-F-S strip) is computed directly
/// from live Riverpod/SQLite session data with zero hardcoded mock numbers.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _localizedTier(AppStrings s, String tier) {
    return switch (tier) {
      'Baseline Steady' => s.tierBaselineSteady,
      'Watch Trend' => s.tierWatchTrend,
      _ => s.tierConsultSpecialist,
    };
  }

  /// Computes real session day dates (`YYYY-MM-DD`) in local time.
  static Set<String> _sessionDateKeys(List<Map<String, dynamic>> sessions) {
    final keys = <String>{};
    for (final row in sessions) {
      final raw = row['created_at'] as String?;
      if (raw == null || raw.isEmpty) continue;
      final dt = DateTime.tryParse(raw)?.toLocal();
      if (dt != null) {
        keys.add('${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}');
      } else if (raw.length >= 10) {
        keys.add(raw.substring(0, 10));
      }
    }
    return keys;
  }

  static String _dayKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  /// Counts consecutive active days ending today (or yesterday).
  static int _computeStreak(Set<String> dateKeys) {
    if (dateKeys.isEmpty) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var cursor = dateKeys.contains(_dayKey(today))
        ? today
        : today.subtract(const Duration(days: 1));
    var streak = 0;
    while (dateKeys.contains(_dayKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static double? _computeAvgSpeed(List<Map<String, dynamic>> sessions) {
    double sum = 0;
    int count = 0;
    for (final row in sessions) {
      final v = row['gait_speed_mps'];
      if (v is num && v > 0) {
        sum += v.toDouble();
        count++;
      }
    }
    return count > 0 ? sum / count : null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final session = ref.watch(activeSessionProvider);
    final profile = session.profile;
    final healthAsync = ref.watch(backendHealthProvider);
    final sessionsAsync = ref.watch(userSessionsProvider);
    final scorerAsync = ref.watch(wellnessScorerProvider);

    final sessions = sessionsAsync.asData?.value ?? const <Map<String, dynamic>>[];
    final scorer = scorerAsync.asData?.value ?? WellnessScorerService.fallback();
    final composites = WellnessScorerService.buildCompositeMaps(sessions);
    final WellnessScoreSummary? summary = sessions.isNotEmpty
        ? scorer.scoreSession(
            composites.latest,
            baseline: composites.baseline,
          )
        : null;

    final dateKeys = _sessionDateKeys(sessions);
    final streakDays = _computeStreak(dateKeys);
    final avgSpeed = _computeAvgSpeed(sessions);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekDays = List.generate(
      7,
      (i) => today.subtract(Duration(days: 6 - i)),
    );
    const weekdayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final activeWeekCount =
        weekDays.where((d) => dateKeys.contains(_dayKey(d))).length;

    final isConnected = healthAsync.asData?.value.isConnected ?? false;
    final statusLabel = healthAsync.isLoading
        ? s.backendChecking
        : (isConnected ? s.onDeviceAiReady : s.backendOffline);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                20,
                16,
                20,
                AppTheme.floatingNavClearance,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Greeting Header (long-press app name opens Demo Switcher)
                  StaggeredEntrance(
                    index: 0,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        GestureDetector(
                          onLongPress: () {
                            HapticFeedback.selectionClick();
                            showDemoSwitcherSheet(context);
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppTheme.pastelMint.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppTheme.border.withValues(alpha: 0.7),
                              ),
                            ),
                            child: const Center(
                              child: GatiMitraIcon(size: 32),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onLongPress: () {
                              HapticFeedback.selectionClick();
                              showDemoSwitcherSheet(context);
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile != null
                                      ? '${s.greetingPrefix}, ${profile.firstName}'
                                      : s.appTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                GestureDetector(
                                  onLongPress: () {
                                    HapticFeedback.selectionClick();
                                    showDemoSwitcherSheet(context);
                                  },
                                  child: Text(
                                    s.appTitle,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Compact status chip (tap to retry backend check)
                        Material(
                          color: isConnected
                              ? AppTheme.surface
                              : AppTheme.statusOfflineBg,
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            onTap: () => ref.invalidate(backendHealthProvider),
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: isConnected
                                      ? AppTheme.border
                                      : AppTheme.statusOfflineBorder,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: isConnected
                                          ? AppTheme.forestPine
                                          : AppTheme.statusOfflineFg,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 112),
                                    child: Text(
                                      statusLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: isConnected
                                            ? AppTheme.textPrimary
                                            : AppTheme.statusOfflineFg,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 3 compact real-data stat cards
                  StaggeredEntrance(
                    index: 1,
                    child: Row(
                      children: [
                        Expanded(
                          child: _CompactStatCard(
                            label: s.statCheckIns,
                            value: '${sessions.length}',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CompactStatCard(
                            label: s.statWeeklyStreak,
                            value: '$streakDays ${s.daysUnit}',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CompactStatCard(
                            label: s.statAvgSpeed,
                            value: avgSpeed != null
                                ? avgSpeed.toStringAsFixed(2)
                                : '—',
                            suffix: avgSpeed != null ? ' ${s.unitMps}' : '',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Hero Wellness Index card with 10-segment vertical pill bar
                  StaggeredEntrance(
                    index: 2,
                    child: BentoCard(
                      padding: const EdgeInsets.all(20),
                      onTap: () => context.push(AppRoutes.dashboard),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      s.wellnessIndexShort,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                    if (summary != null)
                                      _TierPill(
                                        tier: summary.tier,
                                        label: _localizedTier(s, summary.tier),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      summary != null
                                          ? '${summary.score}'
                                          : '—',
                                      style: const TextStyle(
                                        fontSize: 48,
                                        height: 1.0,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -1.2,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    if (summary != null)
                                      const Padding(
                                        padding:
                                            EdgeInsets.only(left: 4, bottom: 7),
                                        child: Text(
                                          '/100',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  summary != null
                                      ? s.wellnessIndexTitle
                                      : s.dashNoDataPrompt,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    height: 1.38,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          VerticalSegmentedWellnessBar(
                            score: summary?.score ?? 0,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Real 7-day consistency strip
                  StaggeredEntrance(
                    index: 3,
                    child: BentoCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  s.thisWeekLabel,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                '$activeWeekCount / 7 ${s.daysUnit}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.forestPine,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: weekDays.map((day) {
                              final isActive =
                                  dateKeys.contains(_dayKey(day));
                              final isToday = _dayKey(day) == _dayKey(today);
                              final letter = weekdayLetters[day.weekday - 1];
                              return Column(
                                children: [
                                  Text(
                                    letter,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: isToday
                                          ? AppTheme.forestPine
                                          : AppTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isActive
                                          ? AppTheme.forestPine
                                          : (isToday
                                              ? AppTheme.pastelMint
                                              : AppTheme.background),
                                      border: isToday && !isActive
                                          ? Border.all(
                                              color: AppTheme.forestPine,
                                              width: 1.5,
                                            )
                                          : null,
                                    ),
                                    child: isActive
                                        ? const Icon(
                                            Icons.check_rounded,
                                            size: 18,
                                            color: Colors.white,
                                          )
                                        : (isToday
                                            ? Center(
                                                child: Container(
                                                  width: 7,
                                                  height: 7,
                                                  decoration:
                                                      const BoxDecoration(
                                                    color: AppTheme.forestPine,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                              )
                                            : null),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2x2 Bento Action Grid with pastel icon squares & diagonal arrows
                  StaggeredEntrance(
                    index: 4,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _BentoGridActionCard(
                                heroTag: 'hero-gait',
                                icon: Icons.directions_walk_rounded,
                                iconBg: AppTheme.pastelMint,
                                title: s.shortWalkCheck,
                                subtitle: s.modeCameraTab,
                                onTap: () => context.push(AppRoutes.gait),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _BentoGridActionCard(
                                heroTag: 'hero-cognitive',
                                icon: Icons.psychology_alt_rounded,
                                iconBg: AppTheme.pastelLavender,
                                title: s.shortCognitive,
                                subtitle: s.cogReactionTitle,
                                onTap: () => context.push(AppRoutes.cognitive),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _BentoGridActionCard(
                                heroTag: 'hero-dualtask',
                                icon: Icons.alt_route_rounded,
                                iconBg: AppTheme.pastelPeach,
                                title: s.shortDualTask,
                                subtitle: s.dtCostLabel,
                                onTap: () => context.push(AppRoutes.dualTask),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _BentoGridActionCard(
                                heroTag: 'hero-trends',
                                icon: Icons.show_chart_rounded,
                                iconBg: AppTheme.pastelSky,
                                title: s.shortTrendsPdf,
                                subtitle: s.dashPersonalBaseline,
                                onTap: () => context.push(AppRoutes.dashboard),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),
                  Text(
                    s.disclaimerFooter,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Floating bottom nav dock
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: FloatingBentoNavBar(
                currentRoute: AppRoutes.home,
                s: s,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactStatCard extends StatelessWidget {
  const _CompactStatCard({
    required this.label,
    required this.value,
    this.suffix = '',
  });

  final String label;
  final String value;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return BentoCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$value$suffix',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _TierPill extends StatelessWidget {
  const _TierPill({required this.tier, required this.label});
  final String tier;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tier) {
      'Baseline Steady' => (
          AppTheme.statusConnectedBg,
          AppTheme.statusConnectedFg,
        ),
      'Watch Trend' => (AppTheme.statusOfflineBg, AppTheme.statusOfflineFg),
      _ => (AppTheme.statusAlertBg, AppTheme.statusAlertFg),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _BentoGridActionCard extends StatelessWidget {
  const _BentoGridActionCard({
    required this.heroTag,
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String heroTag;
  final IconData icon;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BentoCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 118),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Hero(
                  tag: heroTag,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: AppTheme.textPrimary, size: 24),
                  ),
                ),
                const Spacer(),
                const Icon(
                  Icons.north_east_rounded,
                  size: 18,
                  color: AppTheme.textSecondary,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
