import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/services/api_service.dart';
import '../../core/services/wellness_scorer_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bento_widgets.dart';
import '../../core/widgets/gatimitra_brand.dart';

/// Public read-only clinician view mounted at `/share/:token`.
///
/// Requires no onboarding or login and displays only the first name and
/// numeric wellness sessions returned by `GET /api/share/{token}`.
class ClinicianShareScreen extends ConsumerWidget {
  const ClinicianShareScreen({
    super.key,
    required this.token,
  });

  final String token;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final api = ref.watch(apiServiceProvider);
    final scorerAsync = ref.watch(wellnessScorerProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: Text(s.shareScreenTitle),
      ),
      body: SafeArea(
        child: FutureBuilder<Map<String, dynamic>>(
          future: api.getShareSnapshot(token),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    snapshot.error?.toString() ?? s.genericError,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyLarge,
                  ),
                ),
              );
            }

            final data = snapshot.data!;
            final firstName = (data['first_name'] as String?) ?? 'Member';
            final expiresAt = (data['expires_at'] as String?) ?? '';
            final expiresDate =
                expiresAt.length >= 10 ? expiresAt.substring(0, 10) : expiresAt;
            final rawSessions = (data['sessions'] as List?) ?? const [];
            final sessions = rawSessions
                .whereType<Map<String, dynamic>>()
                .toList(growable: false);

            final scorer =
                scorerAsync.asData?.value ?? WellnessScorerService.fallback();
            final composites = WellnessScorerService.buildCompositeMaps(sessions);
            final summary = scorer.scoreSession(
              composites.latest,
              baseline: composites.baseline,
            );

            final chronological = List<Map<String, dynamic>>.from(sessions)
              ..sort((a, b) => ((a['created_at'] as String?) ?? '')
                  .compareTo((b['created_at'] as String?) ?? ''));
            final spots = <FlSpot>[];
            for (final row in chronological) {
              final sc = row['wellness_score'];
              if (sc is num) {
                spots.add(FlSpot(spots.length.toDouble(), sc.toDouble()));
              }
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Flexible(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: GatiMitraLockup(height: 30),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.pastelMint,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          s.shareReadOnlyBadge,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.forestPine,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  BentoCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$firstName — ${s.wellnessIndexTitle}',
                          style: textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${s.shareExpiresLabel}: $expiresDate',
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Text(
                              '${summary.score} / 100',
                              style: const TextStyle(
                                fontSize: 38,
                                fontWeight: FontWeight.w800,
                                fontFeatures: [FontFeature.tabularFigures()],
                                color: AppTheme.forestPine,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                summary.tier,
                                style: textTheme.titleLarge,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (spots.length >= 2) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: SizedBox(
                          height: 180,
                          child: LineChart(
                            LineChartData(
                              minY: 0,
                              maxY: 100,
                              gridData: const FlGridData(show: true),
                              borderData: FlBorderData(show: false),
                              titlesData: FlTitlesData(
                                topTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                rightTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                bottomTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 46,
                                    interval: 25,
                                    getTitlesWidget: (value, meta) {
                                      if ((value - meta.min).abs() < 1 &&
                                          value != 0) {
                                        return const SizedBox.shrink();
                                      }
                                      if ((value - meta.max).abs() < 1 &&
                                          value != 100) {
                                        return const SizedBox.shrink();
                                      }
                                      return SideTitleWidget(
                                        meta: meta,
                                        child: Text(
                                          value.round().toString(),
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: spots,
                                  isCurved: true,
                                  color: AppTheme.primary,
                                  barWidth: 3.5,
                                  dotData: const FlDotData(show: true),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  Text(s.dashRecentActivity, style: textTheme.titleLarge),
                  const SizedBox(height: 10),
                  for (final row in sessions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${row['mode']}  •  Score: ${row['wellness_score'] ?? '-'}',
                                style: textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                [
                                  if (row['gait_speed_mps'] is num)
                                    'Speed ${(row['gait_speed_mps'] as num).toStringAsFixed(2)} m/s',
                                  if (row['dual_task_cost_pct'] is num)
                                    'DTC ${(row['dual_task_cost_pct'] as num).toStringAsFixed(1)}%',
                                  if (row['reaction_ms'] is num)
                                    'RT ${(row['reaction_ms'] as num).round()} ms',
                                  if (row['digit_span_max'] is num)
                                    'Span ${row['digit_span_max']}',
                                ].join('  |  '),
                                style: textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 18),
                  Text(
                    s.shareDisclaimer,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
