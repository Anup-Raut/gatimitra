import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/app_router.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import 'gait_feature_extractor.dart';

/// Displays numeric-only gait/sway results and automatically persists them to
/// `POST /api/sessions` on the FastAPI backend.
class GaitResultView extends ConsumerStatefulWidget {
  const GaitResultView({
    super.key,
    required this.result,
    required this.onRunAgain,
  });

  final GaitResult result;
  final VoidCallback onRunAgain;

  @override
  ConsumerState<GaitResultView> createState() => _GaitResultViewState();
}

enum _SaveState { saving, saved, failed }

class _GaitResultViewState extends ConsumerState<GaitResultView> {
  _SaveState _saveState = _SaveState.saving;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _persistResult());
  }

  Future<void> _persistResult() async {
    if (!mounted) return;
    setState(() => _saveState = _SaveState.saving);

    final userId = ref.read(activeSessionProvider).effectiveUserId;
    if (userId == null || userId.isEmpty) {
      if (mounted) setState(() => _saveState = _SaveState.failed);
      return;
    }

    try {
      await ref
          .read(apiServiceProvider)
          .saveAssessmentSession(widget.result.toSessionJson(userId));
      if (mounted) setState(() => _saveState = _SaveState.saved);
    } catch (_) {
      if (mounted) setState(() => _saveState = _SaveState.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final textTheme = Theme.of(context).textTheme;
    final r = widget.result;
    final isWalk = r.mode == 'camera_walk';

    final statusBg =
        r.isSteadyBaseline ? AppTheme.statusConnectedBg : AppTheme.statusOfflineBg;
    final statusFg =
        r.isSteadyBaseline ? AppTheme.statusConnectedFg : AppTheme.statusOfflineFg;
    final statusBorder = r.isSteadyBaseline
        ? AppTheme.statusConnectedBorder
        : AppTheme.statusOfflineBorder;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header card with wellness status pill
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isWalk ? s.resultTitleWalk : s.resultTitleSway,
                    style: textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: statusBorder, width: 1.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              r.isSteadyBaseline
                                  ? Icons.check_circle_rounded
                                  : Icons.info_outline_rounded,
                              color: statusFg,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              r.isSteadyBaseline
                                  ? s.steadyBaseline
                                  : s.mildVariation,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: statusFg,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (r.usedSampleData)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFDE6D9),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            s.sampleDataTag,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.secondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${r.stabilityScore}',
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primary,
                          height: 1.0,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 6, bottom: 6),
                        child: Text(
                          '/ 100',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        s.metricStability,
                        style: textTheme.titleMedium?.copyWith(
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Metric grid
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: s.metricGaitSpeed,
                  value: r.gaitSpeedMps != null
                      ? r.gaitSpeedMps!.toStringAsFixed(2)
                      : '—',
                  unit: r.gaitSpeedMps != null ? s.unitMps : '',
                  icon: Icons.speed_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricTile(
                  label: s.metricCadence,
                  value: r.cadenceSpm != null
                      ? r.cadenceSpm!.round().toString()
                      : '—',
                  unit: r.cadenceSpm != null ? s.unitSpm : '',
                  icon: Icons.directions_walk_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: s.metricSymmetry,
                  value: r.stepSymmetryPct != null
                      ? r.stepSymmetryPct!.round().toString()
                      : '—',
                  unit: r.stepSymmetryPct != null ? '%' : '',
                  icon: Icons.balance_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricTile(
                  label: s.metricStrideCv,
                  value: r.strideVariabilityCvPct != null
                      ? r.strideVariabilityCvPct!.toStringAsFixed(1)
                      : '—',
                  unit: r.strideVariabilityCvPct != null ? '%' : '',
                  icon: Icons.timeline_rounded,
                ),
              ),
            ],
          ),
          if (isWalk && r.stepCount > 0) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    const Icon(Icons.directions_walk_rounded,
                        color: AppTheme.primary, size: 26),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(s.metricSteps, style: textTheme.titleMedium),
                    ),
                    Text(
                      '${r.stepCount}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),

          // Backend save confirmation pill
          _buildSaveBanner(s),
          const SizedBox(height: 20),

          FilledButton.icon(
            onPressed: widget.onRunAgain,
            icon: const Icon(Icons.replay_rounded, size: 24),
            label: Text(s.runAgain),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => context.go(AppRoutes.home),
            icon: const Icon(Icons.home_rounded, size: 24),
            label: Text(s.backToHome),
          ),
          const SizedBox(height: 14),
          Text(
            s.disclaimerFooter,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildSaveBanner(AppStrings s) {
    switch (_saveState) {
      case _SaveState.saving:
        return _banner(
          bg: AppTheme.primaryContainer,
          fg: AppTheme.primary,
          border: AppTheme.primary,
          icon: Icons.sync_rounded,
          label: s.savingToLog,
        );
      case _SaveState.saved:
        return _banner(
          bg: AppTheme.statusConnectedBg,
          fg: AppTheme.statusConnectedFg,
          border: AppTheme.statusConnectedBorder,
          icon: Icons.cloud_done_rounded,
          label: s.savedToLog,
        );
      case _SaveState.failed:
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _persistResult,
          child: _banner(
            bg: AppTheme.statusOfflineBg,
            fg: AppTheme.statusOfflineFg,
            border: AppTheme.statusOfflineBorder,
            icon: Icons.refresh_rounded,
            label: s.saveOfflineNotice,
          ),
        );
    }
  }

  Widget _banner({
    required Color bg,
    required Color fg,
    required Color border,
    required IconData icon,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: 1.4),
      ),
      child: Row(
        children: [
          Icon(icon, color: fg, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
  });

  final String label;
  final String value;
  final String unit;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppTheme.primary, size: 24),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 4,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                    height: 1.05,
                  ),
                ),
                if (unit.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      unit,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textSecondary,
                      ),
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
