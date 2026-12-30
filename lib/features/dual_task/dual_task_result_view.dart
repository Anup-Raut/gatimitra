import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/app_router.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import 'dual_task_calculator.dart';

/// Displays side-by-side Single-Task vs Dual-Task speed comparison, Dual-Task
/// Cost (%), Cognitive Accuracy (%), and persists `mode: 'dual_task'` to
/// `POST /api/sessions`.
class DualTaskResultView extends ConsumerStatefulWidget {
  const DualTaskResultView({
    super.key,
    required this.result,
    required this.onRunAgain,
  });

  final DualTaskResult result;
  final VoidCallback onRunAgain;

  @override
  ConsumerState<DualTaskResultView> createState() => _DualTaskResultViewState();
}

enum _DtSaveState { saving, saved, failed }

class _DualTaskResultViewState extends ConsumerState<DualTaskResultView> {
  _DtSaveState _saveState = _DtSaveState.saving;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _persistResult());
  }

  Future<void> _persistResult() async {
    if (!mounted) return;
    setState(() => _saveState = _DtSaveState.saving);

    final userId = ref.read(activeSessionProvider).effectiveUserId;
    if (userId == null || userId.isEmpty) {
      if (mounted) setState(() => _saveState = _DtSaveState.failed);
      return;
    }

    try {
      await ref
          .read(apiServiceProvider)
          .saveAssessmentSession(widget.result.toSessionJson(userId));
      if (mounted) setState(() => _saveState = _DtSaveState.saved);
    } catch (_) {
      if (mounted) setState(() => _saveState = _DtSaveState.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final textTheme = Theme.of(context).textTheme;
    final r = widget.result;

    final statusBg =
        r.isLowLoad ? AppTheme.statusConnectedBg : AppTheme.statusOfflineBg;
    final statusFg =
        r.isLowLoad ? AppTheme.statusConnectedFg : AppTheme.statusOfflineFg;
    final statusBorder = r.isLowLoad
        ? AppTheme.statusConnectedBorder
        : AppTheme.statusOfflineBorder;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.dtResultTitle, style: textTheme.headlineMedium),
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
                              r.isLowLoad
                                  ? Icons.check_circle_rounded
                                  : Icons.trending_flat_rounded,
                              color: statusFg,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                r.isLowLoad
                                    ? s.dtLowLoadPill
                                    : s.dtModerateLoadPill,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: statusFg,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (r.isSeatedFallback)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            s.dtSeatedTag,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (!r.isSeatedFallback) ...[
            // Side-by-side Single vs Dual speed comparison card
            Row(
              children: [
                Expanded(
                  child: _DtTile(
                    icon: Icons.directions_walk_rounded,
                    label: s.dtSingleSpeed,
                    value: r.singleTaskSpeedMps?.toStringAsFixed(2) ?? '—',
                    unit: s.unitMps,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DtTile(
                    icon: Icons.alt_route_rounded,
                    label: s.dtDualSpeed,
                    value: r.dualTaskSpeedMps?.toStringAsFixed(2) ?? '—',
                    unit: s.unitMps,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],

          Row(
            children: [
              Expanded(
                child: _DtTile(
                  icon: Icons.percent_rounded,
                  label: s.dtCostLabel,
                  value: r.dualTaskCostPct.toStringAsFixed(1),
                  unit: '%',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DtTile(
                  icon: Icons.psychology_alt_rounded,
                  label: s.dtCogAccuracy,
                  value: r.cognitiveAccuracyPct.round().toString(),
                  unit: '%',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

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
    final (bg, fg, border, icon, label) = switch (_saveState) {
      _DtSaveState.saving => (
          AppTheme.primaryContainer,
          AppTheme.primary,
          AppTheme.primary,
          Icons.sync_rounded,
          s.savingToLog,
        ),
      _DtSaveState.saved => (
          AppTheme.statusConnectedBg,
          AppTheme.statusConnectedFg,
          AppTheme.statusConnectedBorder,
          Icons.cloud_done_rounded,
          s.savedToLog,
        ),
      _DtSaveState.failed => (
          AppTheme.statusOfflineBg,
          AppTheme.statusOfflineFg,
          AppTheme.statusOfflineBorder,
          Icons.refresh_rounded,
          s.saveOfflineNotice,
        ),
    };

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _saveState == _DtSaveState.failed ? _persistResult : null,
      child: Container(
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
      ),
    );
  }
}

class _DtTile extends StatelessWidget {
  const _DtTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;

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
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    unit,
                    style: const TextStyle(
                      fontSize: 18,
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
