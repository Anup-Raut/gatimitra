import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/app_router.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import 'cognitive_models.dart';

/// Displays cognitive check-in results and posts numeric metrics
/// (`mode: 'cognitive_only'`) to `POST /api/sessions`.
class CognitiveResultView extends ConsumerStatefulWidget {
  const CognitiveResultView({
    super.key,
    required this.result,
    required this.onRunAgain,
  });

  final CognitiveResult result;
  final VoidCallback onRunAgain;

  @override
  ConsumerState<CognitiveResultView> createState() =>
      _CognitiveResultViewState();
}

enum _CogSaveState { saving, saved, failed }

class _CognitiveResultViewState extends ConsumerState<CognitiveResultView> {
  _CogSaveState _saveState = _CogSaveState.saving;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _persistResult());
  }

  Future<void> _persistResult() async {
    if (!mounted) return;
    setState(() => _saveState = _CogSaveState.saving);

    final userId = ref.read(activeSessionProvider).effectiveUserId;
    if (userId == null || userId.isEmpty) {
      if (mounted) setState(() => _saveState = _CogSaveState.failed);
      return;
    }

    try {
      await ref
          .read(apiServiceProvider)
          .saveAssessmentSession(widget.result.toSessionJson(userId));
      if (mounted) setState(() => _saveState = _CogSaveState.saved);
    } catch (_) {
      if (mounted) setState(() => _saveState = _CogSaveState.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final textTheme = Theme.of(context).textTheme;
    final r = widget.result;

    final statusBg =
        r.isSteadyFocus ? AppTheme.statusConnectedBg : AppTheme.statusOfflineBg;
    final statusFg =
        r.isSteadyFocus ? AppTheme.statusConnectedFg : AppTheme.statusOfflineFg;
    final statusBorder = r.isSteadyFocus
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
                  Text(s.cogResultTitle, style: textTheme.headlineMedium),
                  const SizedBox(height: 12),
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
                          r.isSteadyFocus
                              ? Icons.check_circle_rounded
                              : Icons.info_outline_rounded,
                          color: statusFg,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          r.isSteadyFocus ? s.steadyFocus : s.mildVariation,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: statusFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (r.reactionTime != null) ...[
            Row(
              children: [
                Expanded(
                  child: _CogMetricTile(
                    icon: Icons.flash_on_rounded,
                    label: s.metricMedianReaction,
                    value: r.medianReactionMs!.round().toString(),
                    unit: s.unitMs,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _CogMetricTile(
                    icon: Icons.tune_rounded,
                    label: s.metricConsistency,
                    value: r.reactionTime!.consistencyScore.toString(),
                    unit: '%',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],

          if (r.digitSpan != null) ...[
            Row(
              children: [
                Expanded(
                  child: _CogMetricTile(
                    icon: Icons.dialpad_rounded,
                    label: s.metricDigitSpan,
                    value: '${r.digitSpanMax}',
                    unit: s.unitDigits,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _CogMetricTile(
                    icon: Icons.check_circle_outline_rounded,
                    label: s.metricAccuracy,
                    value: r.recallAccuracyPct!.round().toString(),
                    unit: '%',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],

          // Save confirmation banner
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
      _CogSaveState.saving => (
          AppTheme.primaryContainer,
          AppTheme.primary,
          AppTheme.primary,
          Icons.sync_rounded,
          s.savingToLog,
        ),
      _CogSaveState.saved => (
          AppTheme.statusConnectedBg,
          AppTheme.statusConnectedFg,
          AppTheme.statusConnectedBorder,
          Icons.cloud_done_rounded,
          s.savedToLog,
        ),
      _CogSaveState.failed => (
          AppTheme.statusOfflineBg,
          AppTheme.statusOfflineFg,
          AppTheme.statusOfflineBorder,
          Icons.refresh_rounded,
          s.saveOfflineNotice,
        ),
    };

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _saveState == _CogSaveState.failed ? _persistResult : null,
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

class _CogMetricTile extends StatelessWidget {
  const _CogMetricTile({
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
