import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bento_widgets.dart';
import '../gait/camera_gait_screen.dart';
import '../gait/gait_feature_extractor.dart';
import '../gait/sample_gait_stream.dart';
import 'dual_task_calculator.dart';
import 'dual_task_result_view.dart';

enum _DtStep {
  safety,
  baselineChoice,
  baselineWalk,
  dualWalk,
  dualSeated,
  result,
}

/// Safe Dual-Task Assessment Hub mounted at `/dual-task`.
///
/// Reuses Phase 3's `CameraGaitScreen`, `GaitFeatureExtractor`, and
/// `SampleGaitStream` without duplicating any biomechanics code.
class DualTaskHubScreen extends ConsumerStatefulWidget {
  const DualTaskHubScreen({super.key});

  @override
  ConsumerState<DualTaskHubScreen> createState() => _DualTaskHubScreenState();
}

class _DualTaskHubScreenState extends ConsumerState<DualTaskHubScreen> {
  _DtStep _step = _DtStep.safety;
  bool _floorClear = false;
  bool _caregiverNearby = false;
  bool _useSampleStream = true;

  double? _savedBaselineSpeed;
  bool _loadingBaseline = false;
  double? _activeSingleSpeed;

  int _correctCount = 0;
  int _missedCount = 0;
  int _promptIndex = 0;

  final FlutterTts _tts = FlutterTts();

  // Seated fallback state
  StreamSubscription<UserAccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  Timer? _seatedTimer;
  Timer? _simTimer;
  final List<ImuSample> _accelSamples = [];
  final List<ImuSample> _gyroSamples = [];
  bool _seatedRunning = false;
  int _seatedRemaining = 8;

  DualTaskResult? _finalResult;

  @override
  void initState() {
    super.initState();
    _promptIndex = Random().nextInt(3);
  }

  @override
  void dispose() {
    _stopSeatedCapture();
    _tts.stop();
    super.dispose();
  }

  String _currentPrompt(AppStrings s) {
    return switch (_promptIndex % 3) {
      0 => s.dtPrompt1,
      1 => s.dtPrompt2,
      _ => s.dtPrompt3,
    };
  }

  Future<void> _speakPrompt() async {
    try {
      final s = ref.read(appStringsProvider);
      final lang = ref.read(localeProvider);
      final ttsLocale = switch (lang) {
        AppLanguage.hi => 'hi-IN',
        AppLanguage.mr => 'mr-IN',
        AppLanguage.en => 'en-IN',
      };
      await _tts.stop();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      if (!mounted) return;
      await _tts.awaitSpeakCompletion(false);
      await _tts.setLanguage(ttsLocale);
      await _tts.setSpeechRate(kIsWeb ? 0.95 : 0.45);
      await _tts.speak(_currentPrompt(s));
    } catch (_) {
      // Visual prompt always remains visible.
    }
  }

  Future<void> _loadLatestBaseline() async {
    setState(() => _loadingBaseline = true);
    final userId = ref.read(activeSessionProvider).effectiveUserId;
    double? speed;
    if (userId != null && userId.isNotEmpty) {
      speed = await ref.read(apiServiceProvider).getLatestWalkBaseline(userId);
    }
    if (!mounted) return;
    setState(() {
      _savedBaselineSpeed = speed;
      _loadingBaseline = false;
    });
  }

  void _enterWalkingBaseline() {
    setState(() {
      _step = _DtStep.baselineChoice;
      _correctCount = 0;
      _missedCount = 0;
    });
    _loadLatestBaseline();
  }

  void _enterDualWalk(double singleSpeed) {
    setState(() {
      _activeSingleSpeed = singleSpeed;
      _correctCount = 0;
      _missedCount = 0;
      _step = _DtStep.dualWalk;
    });
    _speakPrompt();
  }

  void _onDualWalkCompleted(GaitResult dualGait) {
    final res = DualTaskCalculator.buildWalkingResult(
      singleTaskSpeedMps: _activeSingleSpeed ?? 0.90,
      dualGaitResult: dualGait,
      correctAnswers: _correctCount,
      missedAnswers: _missedCount,
    );
    setState(() {
      _finalResult = res;
      _step = _DtStep.result;
    });
  }

  void _startSeatedCapture() {
    _stopSeatedCapture();
    _accelSamples.clear();
    _gyroSamples.clear();
    setState(() {
      _seatedRunning = true;
      _seatedRemaining = 8;
      _correctCount = 0;
      _missedCount = 0;
    });
    _speakPrompt();

    var hasHardware = false;
    try {
      _accelSub = userAccelerometerEventStream().listen(
        (e) {
          hasHardware = true;
          _accelSamples.add(
            ImuSample(
              timestampMs: DateTime.now().millisecondsSinceEpoch,
              x: e.x,
              y: e.y,
              z: e.z,
            ),
          );
        },
        onError: (_) {},
      );
      _gyroSub = gyroscopeEventStream().listen(
        (e) {
          _gyroSamples.add(
            ImuSample(
              timestampMs: DateTime.now().millisecondsSinceEpoch,
              x: e.x,
              y: e.y,
              z: e.z,
            ),
          );
        },
        onError: (_) {},
      );
    } catch (_) {}

    // Fallback simulated IMU burst when hardware motion sensors are absent.
    var elapsedMs = 0;
    _simTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!hasHardware) {
        final burst = SampleGaitStream.generateImuBurst(
          startMs: elapsedMs,
          durationMs: 200,
        );
        _accelSamples.addAll(burst.accel);
        _gyroSamples.addAll(burst.gyro);
      }
      elapsedMs += 200;
    });

    _seatedTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_seatedRemaining > 1) {
        setState(() => _seatedRemaining--);
      } else {
        timer.cancel();
        _finishSeatedCapture(!hasHardware);
      }
    });
  }

  void _finishSeatedCapture(bool usedSample) {
    _stopSeatedCapture();
    final sway = GaitFeatureExtractor.computeImuSwayResult(
      accelSamples: _accelSamples,
      gyroSamples: _gyroSamples,
      durationSec: 8.0,
      usedSampleData: usedSample,
    );
    final res = DualTaskCalculator.buildSeatedResult(
      seatedSwayResult: sway,
      correctAnswers: _correctCount,
      missedAnswers: _missedCount,
    );
    setState(() {
      _seatedRunning = false;
      _finalResult = res;
      _step = _DtStep.result;
    });
  }

  void _stopSeatedCapture() {
    _seatedTimer?.cancel();
    _simTimer?.cancel();
    _accelSub?.cancel();
    _gyroSub?.cancel();
    _accelSub = null;
    _gyroSub = null;
  }

  void _resetFlow() {
    _stopSeatedCapture();
    setState(() {
      _step = _DtStep.safety;
      _floorClear = false;
      _caregiverNearby = false;
      _correctCount = 0;
      _missedCount = 0;
      _finalResult = null;
      _promptIndex = (_promptIndex + 1) % 3;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        leading: buildSafeBackButton(
          context,
          customBack: _step == _DtStep.safety ? null : _resetFlow,
        ),
        title: Row(
          children: [
            Hero(
              tag: 'hero-dualtask',
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppTheme.pastelPeach,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.alt_route_rounded,
                  color: AppTheme.textPrimary,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                s.dtHubTitle,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (_step == _DtStep.baselineWalk || _step == _DtStep.dualWalk)
            TextButton.icon(
              onPressed: () =>
                  setState(() => _useSampleStream = !_useSampleStream),
              icon: Icon(
                _useSampleStream
                    ? Icons.stop_circle_outlined
                    : Icons.science_rounded,
                color:
                    _useSampleStream ? AppTheme.secondary : AppTheme.primary,
                size: 22,
              ),
              label: Text(
                _useSampleStream ? 'Sample ON' : 'Sample',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color:
                      _useSampleStream ? AppTheme.secondary : AppTheme.primary,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: switch (_step) {
          _DtStep.safety => _buildSafetyStep(s),
          _DtStep.baselineChoice => _buildBaselineChoice(s),
          _DtStep.baselineWalk => CameraGaitScreen(
              useSampleStream: _useSampleStream,
              startButtonLabel: s.dtRunFreshBaseline,
              onResult: (gaitRes) {
                final speed = (gaitRes.gaitSpeedMps ?? 0.0) > 0
                    ? gaitRes.gaitSpeedMps!
                    : 0.90;
                _enterDualWalk(speed);
              },
            ),
          _DtStep.dualWalk => _buildDualWalkStep(s),
          _DtStep.dualSeated => _buildDualSeatedStep(s),
          _DtStep.result => DualTaskResultView(
              result: _finalResult!,
              onRunAgain: _resetFlow,
            ),
        },
      ),
    );
  }

  Widget _buildSafetyStep(AppStrings s) {
    final textTheme = Theme.of(context).textTheme;
    final bothConfirmed = _floorClear && _caregiverNearby;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            color: AppTheme.statusOfflineBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(
                color: AppTheme.statusOfflineBorder,
                width: 1.6,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  const Icon(
                    Icons.health_and_safety_rounded,
                    size: 36,
                    color: AppTheme.statusOfflineFg,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.dtSafetyTitle,
                      style: textTheme.headlineMedium?.copyWith(
                        color: AppTheme.statusOfflineFg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          _SafetyCheckTile(
            checked: _floorClear,
            label: s.dtSafetyCheckFloor,
            onToggle: () => setState(() => _floorClear = !_floorClear),
          ),
          const SizedBox(height: 12),
          _SafetyCheckTile(
            checked: _caregiverNearby,
            label: s.dtSafetyCheckCaregiver,
            onToggle: () => setState(() => _caregiverNearby = !_caregiverNearby),
          ),
          const SizedBox(height: 24),

          FilledButton.icon(
            onPressed: bothConfirmed ? _enterWalkingBaseline : null,
            icon: const Icon(Icons.directions_walk_rounded, size: 24),
            label: Text(
              s.dtStartWalking,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.secondary,
              side: const BorderSide(color: AppTheme.secondary, width: 1.8),
            ),
            onPressed: () => setState(() => _step = _DtStep.dualSeated),
            icon: const Icon(Icons.event_seat_rounded, size: 24),
            label: Text(
              s.dtSwitchSeated,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBaselineChoice(AppStrings s) {
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.dtBaselineTitle, style: textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  Text(s.dtBaselineSubtitle, style: textTheme.bodyLarge),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          if (_loadingBaseline)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            ),

          if (!_loadingBaseline && _savedBaselineSpeed != null) ...[
            FilledButton.icon(
              onPressed: () => _enterDualWalk(_savedBaselineSpeed!),
              icon: const Icon(Icons.check_circle_rounded, size: 24),
              label: Text(
                '${s.dtUseTodayBaseline} (${_savedBaselineSpeed!.toStringAsFixed(2)} ${s.unitMps})',
              ),
            ),
            const SizedBox(height: 14),
          ],

          OutlinedButton.icon(
            onPressed: () => setState(() => _step = _DtStep.baselineWalk),
            icon: const Icon(Icons.videocam_rounded, size: 24),
            label: Text(s.dtRunFreshBaseline),
          ),
        ],
      ),
    );
  }

  Widget _buildDualWalkStep(AppStrings s) {
    return Column(
      children: [
        // Active TTS speaking prompt banner
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(20, 10, 20, 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.primaryContainer,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.primary, width: 1.4),
          ),
          child: Row(
            children: [
              const Icon(Icons.record_voice_over_rounded,
                  color: AppTheme.primary, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _currentPrompt(s),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: CameraGaitScreen(
            useSampleStream: _useSampleStream,
            onResult: _onDualWalkCompleted,
          ),
        ),
        // Bottom live caregiver verbal answer scoring buttons
        _caregiverScoringBar(s),
      ],
    );
  }

  Widget _buildDualSeatedStep(AppStrings s) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  color: AppTheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.dtSeatedStepTitle,
                          style: textTheme.headlineMedium?.copyWith(
                            color: AppTheme.primary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${s.dtPromptLabel}: ${_currentPrompt(s)}',
                          style: textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Center(
                  child: Container(
                    width: 164,
                    height: 164,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _seatedRunning
                          ? AppTheme.primaryContainer
                          : AppTheme.surface,
                      border: Border.all(
                        color: _seatedRunning
                            ? AppTheme.primary
                            : AppTheme.border,
                        width: 6,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        '${_seatedRemaining}s',
                        style: const TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                if (!_seatedRunning)
                  FilledButton.icon(
                    onPressed: _startSeatedCapture,
                    icon: const Icon(Icons.play_arrow_rounded, size: 28),
                    label: Text(s.dtStartSeatedBtn),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: () => _finishSeatedCapture(true),
                    icon: const Icon(Icons.check_rounded, size: 24),
                    label: Text(s.dtFinishBtn),
                  ),
              ],
            ),
          ),
        ),
        _caregiverScoringBar(s),
      ],
    );
  }

  Widget _caregiverScoringBar(AppStrings s) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.border, width: 1.2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0E5A2B),
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 58),
              ),
              onPressed: () => setState(() => _correctCount++),
              icon: const Icon(Icons.check_rounded, size: 24),
              label: Text('${s.dtCorrectBtn} ($_correctCount)'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.statusOfflineFg,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 58),
              ),
              onPressed: () => setState(() => _missedCount++),
              icon: const Icon(Icons.close_rounded, size: 24),
              label: Text('${s.dtMissedBtn} ($_missedCount)'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SafetyCheckTile extends StatelessWidget {
  const _SafetyCheckTile({
    required this.checked,
    required this.label,
    required this.onToggle,
  });

  final bool checked;
  final String label;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onToggle,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: checked ? AppTheme.primary : AppTheme.border,
            width: checked ? 2.0 : 1.4,
          ),
        ),
        child: Row(
          children: [
            Checkbox(
              value: checked,
              activeColor: AppTheme.primary,
              onChanged: (_) => onToggle(),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
