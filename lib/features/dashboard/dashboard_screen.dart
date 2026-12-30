import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/app_router.dart';
import '../../core/services/api_service.dart';
import '../../core/services/wellness_scorer_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bento_widgets.dart';
import '../../core/widgets/gatimitra_brand.dart';
import 'doctor_pdf_service.dart';

enum _TrendMetric { gaitSpeed, dualTaskCost, reactionTime }

/// Bento Wellness Trends Dashboard mounted at `/dashboard`.
///
/// All numbers, sparklines, dot-matrix grids, longitudinal trend charts, and
/// stacked factor bars are bound directly to live Riverpod/SQLite data.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  _TrendMetric _selectedMetric = _TrendMetric.gaitSpeed;
  bool _creatingShare = false;
  String? _lastShareToken;

  // Caregiver summary + Web-safe TTS state (String-keyed cache prevents loop/blink)
  final FlutterTts _tts = FlutterTts();
  bool _isSpeaking = false;
  bool _loadingSummary = false;
  List<String> _summaryBullets = const [];
  String _summarySource = 'on-device-rules';
  String? _lastSummarySignature;

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  Future<void> _toggleSpeakSummary() async {
    HapticFeedback.selectionClick();
    if (_isSpeaking) {
      await _tts.stop();
      if (mounted) setState(() => _isSpeaking = false);
      return;
    }
    if (_summaryBullets.isEmpty) return;

    final lang = ref.read(localeProvider);
    final ttsLocale = switch (lang) {
      AppLanguage.hi => 'hi-IN',
      AppLanguage.mr => 'mr-IN',
      AppLanguage.en => 'en-IN',
    };

    try {
      setState(() => _isSpeaking = true);
      await _tts.stop();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      if (!mounted) return;
      await _tts.awaitSpeakCompletion(false);
      await _tts.setLanguage(ttsLocale);
      await _tts.setSpeechRate(kIsWeb ? 0.95 : 0.45);
      _tts.setCompletionHandler(() {
        if (mounted) setState(() => _isSpeaking = false);
      });
      await _tts.speak(_summaryBullets.join('. '));
    } catch (_) {
      if (mounted) setState(() => _isSpeaking = false);
    }
  }

  Future<void> _loadCaregiverSummary({
    required WellnessScoreSummary summary,
    required Map<String, dynamic> latestMap,
    required Map<String, dynamic> baselineMap,
    required AppLanguage lang,
    required int sessionCount,
    required String latestSessionId,
    bool force = false,
  }) async {
    final userId = ref.read(activeSessionProvider).effectiveUserId ?? '';
    final sig =
        '$userId|${lang.code}|$sessionCount|$latestSessionId|${summary.score}|${summary.tier}';
    if (!force && (_loadingSummary || sig == _lastSummarySignature)) return;
    _lastSummarySignature = sig;

    if (_summaryBullets.isEmpty || force) {
      setState(() => _loadingSummary = true);
    }
    try {
      final res = await ref.read(apiServiceProvider).fetchCaregiverSummary(
            wellnessScore: summary.score,
            tier: summary.tier,
            topFactors: summary.factors.map((f) => f.deltaText).toList(),
            latestMetrics: latestMap,
            baselineMetrics: baselineMap,
            lang: lang.code,
          );
      if (!mounted) return;
      setState(() {
        _summaryBullets = res.bullets;
        _summarySource = res.source;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _summaryBullets = [
          'Current Mobility & Cognitive Wellness Index is ${summary.score}/100 (${summary.tier}).',
          if (summary.factors.isNotEmpty) summary.factors.first.deltaText,
          'Continue calm weekly check-ins and share this summary with your doctor.',
        ];
        _summarySource = 'on-device-rules';
      });
    } finally {
      if (mounted) setState(() => _loadingSummary = false);
    }
  }

  Future<void> _handleDownloadPdf(
    WellnessScoreSummary summary,
    Map<String, dynamic> baselineMap,
    Map<String, dynamic> latestMap,
    int totalSessions,
  ) async {
    HapticFeedback.selectionClick();
    final profile = ref.read(activeSessionProvider).profile;
    if (profile == null) return;
    await DoctorPdfService.exportAndPrint(
      profile: profile,
      summary: summary,
      baselineMap: baselineMap,
      latestMap: latestMap,
      totalSessions: totalSessions,
    );
  }

  Future<void> _handleShareWithDoctor() async {
    HapticFeedback.selectionClick();
    final s = ref.read(appStringsProvider);
    final userId = ref.read(activeSessionProvider).effectiveUserId;
    if (userId == null || userId.isEmpty) return;

    setState(() => _creatingShare = true);
    try {
      final res = await ref.read(apiServiceProvider).createShareToken(userId);
      final token = (res['token'] as String?) ?? '';
      if (token.isNotEmpty) {
        final shareUrl = '${Uri.base.origin}/#/share/$token';
        await Clipboard.setData(ClipboardData(text: shareUrl));
        if (!mounted) return;
        setState(() => _lastShareToken = token);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.dashLinkCopied)),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.genericError)),
      );
    } finally {
      if (mounted) setState(() => _creatingShare = false);
    }
  }

  String _localizedTier(AppStrings s, String tier) {
    return switch (tier) {
      'Baseline Steady' => s.tierBaselineSteady,
      'Watch Trend' => s.tierWatchTrend,
      _ => s.tierConsultSpecialist,
    };
  }

  List<double> _extractSeries(
    List<Map<String, dynamic>> chronological,
    String key,
  ) {
    final out = <double>[];
    for (final row in chronological) {
      final v = row[key];
      if (v is num) out.add(v.toDouble());
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final lang = ref.watch(localeProvider);
    final profile = ref.watch(activeSessionProvider).profile;
    final sessionsAsync = ref.watch(userSessionsProvider);
    final scorerAsync = ref.watch(wellnessScorerProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        toolbarHeight: 68,
        leading: buildSafeBackButton(context),
        title: Row(
          children: [
            Hero(
              tag: 'hero-trends',
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppTheme.pastelSky,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.show_chart_rounded,
                  color: AppTheme.textPrimary,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.dashTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  if (profile != null)
                    Text(
                      '${profile.firstName} • ${s.dashPersonalBaseline}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              _lastSummarySignature = null;
              ref.invalidate(userSessionsProvider);
            },
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.forestPine),
          ),
        ],
      ),
      body: SafeArea(
        child: sessionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(s.genericError, style: textTheme.bodyLarge),
            ),
          ),
          data: (sessions) {
            final scorer =
                scorerAsync.asData?.value ?? WellnessScorerService.fallback();
            final composites = WellnessScorerService.buildCompositeMaps(sessions);
            final summary = scorer.scoreSession(
              composites.latest,
              baseline: composites.baseline,
            );

            if (sessions.isNotEmpty) {
              final latestSessionId =
                  (sessions.first['id'] as String?) ??
                      (sessions.first['created_at'] as String?) ??
                      '';
              final userId =
                  ref.read(activeSessionProvider).effectiveUserId ?? '';
              final nextSig =
                  '$userId|${lang.code}|${sessions.length}|$latestSessionId|${summary.score}|${summary.tier}';
              if (nextSig != _lastSummarySignature && !_loadingSummary) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    unawaited(
                      _loadCaregiverSummary(
                        summary: summary,
                        latestMap: composites.latest,
                        baselineMap: composites.baseline,
                        lang: lang,
                        sessionCount: sessions.length,
                        latestSessionId: latestSessionId,
                      ),
                    );
                  }
                });
              }
            }

            final chronological = List<Map<String, dynamic>>.from(sessions)
              ..sort((a, b) => ((a['created_at'] as String?) ?? '')
                  .compareTo((b['created_at'] as String?) ?? ''));

            final speedSeries = _extractSeries(chronological, 'gait_speed_mps');
            final dtcSeries =
                _extractSeries(chronological, 'dual_task_cost_pct');

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (sessions.isEmpty)
                    BentoCard(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AppTheme.pastelMint,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: const Icon(
                              Icons.insights_rounded,
                              size: 30,
                              color: AppTheme.forestPine,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            s.dashNoDataPrompt,
                            textAlign: TextAlign.center,
                            style: textTheme.bodyLarge,
                          ),
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: () => context.go(AppRoutes.gait),
                            icon: const Icon(Icons.directions_walk_rounded),
                            label: Text(s.cardGaitTitle),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    // Segmented pill toggle (Gait Speed | Dual-Task | Reaction)
                    StaggeredEntrance(
                      index: 0,
                      child: _MetricSegmentedPill(
                        selected: _selectedMetric,
                        s: s,
                        onSelect: (m) {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedMetric = m);
                        },
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 2-column Pastel Bento Row (Mint Gait Speed + Peach Dual-Task Cost)
                    StaggeredEntrance(
                      index: 1,
                      child: Row(
                        children: [
                          Expanded(
                            child: _MintSpeedCard(
                              label: s.chipGaitSpeed,
                              unit: s.unitMps,
                              values: speedSeries,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _PeachDotMatrixCard(
                              label: s.dtCostLabel,
                              values: dtcSeries,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // White Longitudinal Chart Card with Personal Baseline band
                    StaggeredEntrance(
                      index: 2,
                      child: _LongitudinalChartCard(
                        s: s,
                        sessions: chronological,
                        selectedMetric: _selectedMetric,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Soft Lavender Factor Breakdown Card with animated stacked bar
                    StaggeredEntrance(
                      index: 3,
                      child: _LavenderFactorCard(
                        s: s,
                        summary: summary,
                        tierLabel: _localizedTier(s, summary.tier),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Calm Assistant-Style Caregiver Wellness Summary Card
                    StaggeredEntrance(
                      index: 4,
                      child: BentoCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: AppTheme.pastelMint.withValues(alpha: 0.7),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppTheme.border.withValues(alpha: 0.7),
                                    ),
                                  ),
                                  child: const Center(
                                    child: GatiMitraIcon(size: 22),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    s.caregiverSummaryTitle,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.pastelMint,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.shield_outlined,
                                        size: 15,
                                        color: AppTheme.statusConnectedFg,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        s.zeroPiiChip,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.statusConnectedFg,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.background,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: AppTheme.border),
                                  ),
                                  child: Text(
                                    _summarySource,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (_loadingSummary && _summaryBullets.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 14),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            else
                              for (final bullet in _summaryBullets)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        '•  ',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.forestPine,
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          bullet,
                                          style: textTheme.bodyLarge?.copyWith(
                                            fontSize: 16.5,
                                            height: 1.45,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: BreathingPulse(
                                active: _isSpeaking,
                                minScale: 0.98,
                                maxScale: 1.03,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 48),
                                    backgroundColor: _isSpeaking
                                        ? AppTheme.pastelMint
                                        : AppTheme.background,
                                    side: BorderSide(
                                      color: _isSpeaking
                                          ? AppTheme.forestPine
                                          : AppTheme.border,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 10,
                                    ),
                                  ),
                                  onPressed: _summaryBullets.isEmpty
                                      ? null
                                      : _toggleSpeakSummary,
                                  icon: Icon(
                                    _isSpeaking
                                        ? Icons.stop_rounded
                                        : Icons.volume_up_rounded,
                                    size: 20,
                                    color: AppTheme.forestPine,
                                  ),
                                  label: Text(
                                    _isSpeaking
                                        ? s.stopListening
                                        : s.listenAloud,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Bottom Button Pair: Share with Doctor (outlined) + Download Doctor PDF (charcoal)
                    StaggeredEntrance(
                      index: 5,
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                              ),
                              onPressed: _creatingShare
                                  ? null
                                  : _handleShareWithDoctor,
                              icon: const Icon(Icons.share_rounded, size: 19),
                              label: Text(
                                _creatingShare ? s.saving : s.dashShareDoctor,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 15),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.darkCharcoal,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                              ),
                              onPressed: () => _handleDownloadPdf(
                                summary,
                                composites.baseline,
                                composites.latest,
                                sessions.length,
                              ),
                              icon: const Icon(
                                Icons.picture_as_pdf_rounded,
                                size: 19,
                              ),
                              label: Text(
                                s.dashDownloadPdf,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 15),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_lastShareToken != null) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.forestPine,
                          side: const BorderSide(
                            color: AppTheme.forestPine,
                            width: 1.4,
                          ),
                        ),
                        onPressed: () =>
                            context.push('/share/$_lastShareToken'),
                        icon: const Icon(Icons.visibility_rounded, size: 20),
                        label: Text(s.dashPreviewDoctorView),
                      ),
                    ],
                    const SizedBox(height: 22),

                    // Recent Activity Log (preserved)
                    Text(s.dashRecentActivity, style: textTheme.titleLarge),
                    const SizedBox(height: 10),
                    for (final item in sessions.take(10))
                      _ActivityLogTile(session: item),
                  ],

                  const SizedBox(height: 16),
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
            );
          },
        ),
      ),
    );
  }
}

class _MetricSegmentedPill extends StatelessWidget {
  const _MetricSegmentedPill({
    required this.selected,
    required this.s,
    required this.onSelect,
  });

  final _TrendMetric selected;
  final AppStrings s;
  final ValueChanged<_TrendMetric> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget seg(_TrendMetric metric, String label) {
      final active = selected == metric;
      return Expanded(
        child: GestureDetector(
          onTap: () => onSelect(metric),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minHeight: 46),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              color: active ? AppTheme.darkCharcoal : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : AppTheme.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          seg(_TrendMetric.gaitSpeed, s.chipGaitSpeed),
          seg(_TrendMetric.dualTaskCost, s.tabDualTask),
          seg(_TrendMetric.reactionTime, s.tabReaction),
        ],
      ),
    );
  }
}

class _MintSpeedCard extends StatelessWidget {
  const _MintSpeedCard({
    required this.label,
    required this.unit,
    required this.values,
  });

  final String label;
  final String unit;
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final latest = values.isNotEmpty ? values.last : null;
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    return BentoCard(
      color: AppTheme.pastelMint,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            latest != null ? '${latest.toStringAsFixed(2)} $unit' : '—',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            width: double.infinity,
            child: disableAnim
                ? CustomPaint(painter: _SparklinePainter(values: values, t: 1.0))
                : TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 650),
                    curve: Curves.easeOutCubic,
                    builder: (_, t, _) => CustomPaint(
                      painter: _SparklinePainter(values: values, t: t),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({required this.values, required this.t});
  final List<double> values;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) {
      final p = Paint()
        ..color = AppTheme.primary70
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        Offset(0, size.height * 0.65),
        Offset(size.width, size.height * 0.65),
        p,
      );
      return;
    }

    final pts = <Offset>[];
    if (values.length == 1) {
      pts.add(Offset(size.width * 0.5, size.height * 0.5));
    } else {
      final minV = values.reduce(math.min);
      final maxV = values.reduce(math.max);
      final span = math.max(0.05, maxV - minV);
      for (var i = 0; i < values.length; i++) {
        final x = (i / (values.length - 1)) * (size.width - 8) + 4;
        final norm = (values[i] - minV) / span;
        final y = size.height - 8 - norm * (size.height - 16);
        pts.add(Offset(x, y));
      }
    }

    final linePaint = Paint()
      ..color = AppTheme.forestPine
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    if (pts.length == 1) {
      canvas.drawCircle(pts.first, 5, Paint()..color = AppTheme.forestPine);
      return;
    }

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final midX = (pts[i].dx + pts[i + 1].dx) / 2;
      path.cubicTo(midX, pts[i].dy, midX, pts[i + 1].dy, pts[i + 1].dx, pts[i + 1].dy);
    }

    final fillPath = Path.from(path)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * t.clamp(0.0, 1.0), size.height));
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppTheme.forestPine.withValues(alpha: 0.22),
            AppTheme.forestPine.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(path, linePaint);
    canvas.drawCircle(pts.last, 4.2, Paint()..color = AppTheme.forestPine);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.t != t;
}

class _PeachDotMatrixCard extends StatelessWidget {
  const _PeachDotMatrixCard({
    required this.label,
    required this.values,
  });

  final String label;
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final latest = values.isNotEmpty ? values.last : null;
    // Build an 18-dot (3x6) intensity matrix strictly from real values
    final recent = values.length > 6 ? values.sublist(values.length - 6) : values;

    return BentoCard(
      color: AppTheme.pastelPeach,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            latest != null ? '${latest.toStringAsFixed(1)}%' : '—',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(3, (row) {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(6, (col) {
                    Color dotColor = const Color(0xFFEED2CA);
                    if (recent.isNotEmpty) {
                      final idx = col < recent.length ? col : recent.length - 1;
                      final val = recent[idx].clamp(0.0, 30.0);
                      final level = (val / 10.0).ceil().clamp(1, 3); // 1..3
                      final isLit = (2 - row) < level;
                      if (isLit) {
                        dotColor = level == 3
                            ? AppTheme.secondary
                            : (level == 2
                                ? AppTheme.forestPine
                                : AppTheme.primary70);
                      }
                    }
                    return Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    );
                  }),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _LongitudinalChartCard extends StatelessWidget {
  const _LongitudinalChartCard({
    required this.s,
    required this.sessions,
    required this.selectedMetric,
  });

  final AppStrings s;
  final List<Map<String, dynamic>> sessions;
  final _TrendMetric selectedMetric;

  @override
  Widget build(BuildContext context) {
    final (fieldKey, unit, isDecimal) = switch (selectedMetric) {
      _TrendMetric.gaitSpeed => ('gait_speed_mps', s.unitMps, true),
      _TrendMetric.dualTaskCost => ('dual_task_cost_pct', '%', false),
      _TrendMetric.reactionTime => ('reaction_ms', s.unitMs, false),
    };

    final points = <FlSpot>[];
    for (final row in sessions) {
      final raw = row[fieldKey];
      if (raw is num) {
        points.add(FlSpot(points.length.toDouble(), raw.toDouble()));
      }
    }

    double? interval;
    double minY = 0;
    double maxY = 1;
    double baseVal = 0;
    double deltaVal = 0;
    if (points.isNotEmpty) {
      baseVal = points.first.y;
      deltaVal = points.last.y - baseVal;
    }
    if (points.length >= 2) {
      final ys = points.map((p) => p.y).toList();
      final lo = ys.reduce(math.min);
      final hi = ys.reduce(math.max);
      final span = math.max(isDecimal ? 0.2 : 10.0, hi - lo);
      minY = lo - span * 0.22;
      maxY = hi + span * 0.22;
      interval = (maxY - minY) / 3.0;
    }

    final latestLabel = points.isNotEmpty
        ? (isDecimal
            ? '${points.last.y.toStringAsFixed(2)} $unit'
            : '${points.last.y.round()} $unit')
        : '—';
    final deltaPrefix = deltaVal >= 0 ? '+' : '';
    final deltaLabel = isDecimal
        ? '$deltaPrefix${deltaVal.toStringAsFixed(2)} vs base'
        : '$deltaPrefix${deltaVal.round()} vs base';

    return BentoCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.dashLongitudinalTrends,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    latestLabel,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()],
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
              ),
              if (points.length >= 2) ...[
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.pastelMint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    deltaLabel,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.forestPine,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          if (points.length < 2)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: Text(
                s.dashNeedMoreForTrend,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  color: AppTheme.textSecondary,
                ),
              ),
            )
          else
            SizedBox(
              height: 196,
              child: LineChart(
                LineChartData(
                  minY: minY,
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppTheme.border,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  rangeAnnotations: RangeAnnotations(
                    horizontalRangeAnnotations: [
                      HorizontalRangeAnnotation(
                        y1: baseVal - (maxY - minY) * 0.08,
                        y2: baseVal + (maxY - minY) * 0.08,
                        color: AppTheme.pastelMint.withValues(alpha: 0.72),
                      ),
                    ],
                  ),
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
                        interval: interval,
                        getTitlesWidget: (value, meta) {
                          final step = interval ?? 1.0;
                          if ((value - meta.min).abs() < step * 0.25 &&
                              (value - meta.min).abs() > 0.0001) {
                            return const SizedBox.shrink();
                          }
                          if ((meta.max - value).abs() < step * 0.25 &&
                              (meta.max - value).abs() > 0.0001) {
                            return const SizedBox.shrink();
                          }
                          final label = isDecimal
                              ? value.toStringAsFixed(1)
                              : value.round().toString();
                          return SideTitleWidget(
                            meta: meta,
                            child: Text(
                              label,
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
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      HorizontalLine(
                        y: baseVal,
                        color: AppTheme.forestPine.withValues(alpha: 0.6),
                        strokeWidth: 1.8,
                        dashArray: [6, 4],
                        label: HorizontalLineLabel(
                          show: true,
                          alignment: Alignment.topRight,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.forestPine,
                          ),
                          labelResolver: (_) => s.dashPersonalBaseline,
                        ),
                      ),
                    ],
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: points,
                      isCurved: true,
                      color: AppTheme.forestPine,
                      barWidth: 3.2,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppTheme.forestPine.withValues(alpha: 0.08),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LavenderFactorCard extends StatelessWidget {
  const _LavenderFactorCard({
    required this.s,
    required this.summary,
    required this.tierLabel,
  });

  final AppStrings s;
  final WellnessScoreSummary summary;
  final String tierLabel;

  static const List<Color> _segColors = [
    AppTheme.forestPine,
    AppTheme.primary40,
    AppTheme.primary50,
    AppTheme.primary70,
    AppTheme.darkCharcoal,
  ];

  @override
  Widget build(BuildContext context) {
    final factors = summary.factors;
    final totalWeight = factors.fold<double>(
      0.0,
      (acc, f) => acc + math.max(0.15, f.contribution.abs()),
    );
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    final (tierBg, tierFg) = switch (summary.tier) {
      'Baseline Steady' => (
          AppTheme.statusConnectedBg,
          AppTheme.statusConnectedFg,
        ),
      'Watch Trend' => (AppTheme.statusOfflineBg, AppTheme.statusOfflineFg),
      _ => (AppTheme.statusAlertBg, AppTheme.statusAlertFg),
    };

    return BentoCard(
      color: AppTheme.pastelLavender,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.factorBreakdownShort,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      '${s.weightedIndexLabel} • ${summary.score}/100',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: tierBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  tierLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: tierFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (factors.isNotEmpty) ...[
            // Animated horizontal stacked bar
            TweenAnimationBuilder<double>(
              tween: Tween(begin: disableAnim ? 1.0 : 0.0, end: 1.0),
              duration: Duration(milliseconds: disableAnim ? 0 : 700),
              curve: Curves.easeOutCubic,
              builder: (context, progress, _) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 14,
                    child: Row(
                      children: List.generate(factors.length, (i) {
                        final raw = math.max(0.15, factors[i].contribution.abs());
                        final flex = math.max(
                          1,
                          ((raw / totalWeight) * 100 * progress).round(),
                        );
                        return Expanded(
                          flex: flex,
                          child: Container(
                            margin: EdgeInsets.only(
                              right: i == factors.length - 1 ? 0 : 3,
                            ),
                            decoration: BoxDecoration(
                              color: _segColors[i % _segColors.length],
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < factors.length; i++) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: _segColors[i % _segColors.length],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        factors[i].deltaText,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      '${((math.max(0.15, factors[i].contribution.abs()) / totalWeight) * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _ActivityLogTile extends StatelessWidget {
  const _ActivityLogTile({required this.session});
  final Map<String, dynamic> session;

  @override
  Widget build(BuildContext context) {
    final mode = (session['mode'] as String?) ?? 'session';
    final score = session['wellness_score'];
    final createdAt = (session['created_at'] as String?) ?? '';
    final datePart =
        createdAt.length >= 10 ? createdAt.substring(0, 10) : createdAt;

    final (modeLabel, tint) = switch (mode) {
      'camera_walk' => ('Walk Check', AppTheme.pastelMint),
      'imu_sway' => ('Balance Sway', AppTheme.pastelSky),
      'cognitive_only' => ('Cognitive', AppTheme.pastelLavender),
      'dual_task' => ('Dual-Task', AppTheme.pastelPeach),
      _ => (mode, AppTheme.background),
    };

    String metricText = '';
    if (session['gait_speed_mps'] is num) {
      metricText =
          '${(session['gait_speed_mps'] as num).toStringAsFixed(2)} m/s';
    } else if (session['reaction_ms'] is num) {
      metricText = '${(session['reaction_ms'] as num).round()} ms';
    } else if (session['dual_task_cost_pct'] is num) {
      metricText =
          'DTC ${(session['dual_task_cost_pct'] as num).toStringAsFixed(1)}%';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: BentoCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        radius: 20,
        child: Row(
          children: [
            Container(
              width: 10,
              height: 38,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    modeLabel,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$datePart${metricText.isNotEmpty ? ' • $metricText' : ''}',
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (score is num)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.pastelMint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${score.round()}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                    color: AppTheme.forestPine,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
