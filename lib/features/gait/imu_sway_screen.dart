import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import 'gait_feature_extractor.dart';
import 'gait_result_view.dart';
import 'sample_gait_stream.dart';

/// Mode B — 15-second Seated / Pocket Balance Sway Fallback using
/// `sensors_plus` (`userAccelerometerEventStream` & `gyroscopeEventStream`),
/// passed through a 4th-order 5 Hz Butterworth low-pass filter.
///
/// Automatically detects when desktop browsers lack hardware motion sensors
/// and offers a **Simulate Phone Sensor Test** button.
class ImuSwayScreen extends ConsumerStatefulWidget {
  const ImuSwayScreen({super.key});

  @override
  ConsumerState<ImuSwayScreen> createState() => _ImuSwayScreenState();
}

class _ImuSwayScreenState extends ConsumerState<ImuSwayScreen> {
  static const int _captureSeconds = 15;

  StreamSubscription<UserAccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  Timer? _probeTimer;
  Timer? _countdownTimer;
  Timer? _simTimer;

  final List<ImuSample> _accelSamples = [];
  final List<ImuSample> _gyroSamples = [];

  bool _sensorAvailable = false;
  bool _sensorChecked = false;
  bool _isRunning = false;
  bool _isSimulated = false;
  int _remainingSec = _captureSeconds;
  GaitResult? _result;

  @override
  void initState() {
    super.initState();
    _probeSensors();
  }

  @override
  void dispose() {
    _cancelAll();
    super.dispose();
  }

  void _cancelAll() {
    _probeTimer?.cancel();
    _countdownTimer?.cancel();
    _simTimer?.cancel();
    _accelSub?.cancel();
    _gyroSub?.cancel();
    _accelSub = null;
    _gyroSub = null;
  }

  void _probeSensors() {
    _probeTimer?.cancel();
    var received = false;

    try {
      _accelSub = userAccelerometerEventStream().listen(
        (event) {
          if (!received) {
            received = true;
            if (mounted) {
              setState(() {
                _sensorAvailable = true;
                _sensorChecked = true;
              });
            }
          }
          if (_isRunning && !_isSimulated) {
            _accelSamples.add(
              ImuSample(
                timestampMs: DateTime.now().millisecondsSinceEpoch,
                x: event.x,
                y: event.y,
                z: event.z,
              ),
            );
          }
        },
        onError: (_) {
          if (mounted) {
            setState(() {
              _sensorAvailable = false;
              _sensorChecked = true;
            });
          }
        },
      );

      _gyroSub = gyroscopeEventStream().listen(
        (event) {
          if (_isRunning && !_isSimulated) {
            _gyroSamples.add(
              ImuSample(
                timestampMs: DateTime.now().millisecondsSinceEpoch,
                x: event.x,
                y: event.y,
                z: event.z,
              ),
            );
          }
        },
        onError: (_) {},
      );
    } catch (_) {
      setState(() {
        _sensorAvailable = false;
        _sensorChecked = true;
      });
      return;
    }

    _probeTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!received && mounted) {
        setState(() {
          _sensorAvailable = false;
          _sensorChecked = true;
        });
      }
    });
  }

  void _startCapture({required bool simulate}) {
    _countdownTimer?.cancel();
    _simTimer?.cancel();
    _accelSamples.clear();
    _gyroSamples.clear();

    final durationSec = simulate ? 5 : _captureSeconds;
    setState(() {
      _isRunning = true;
      _isSimulated = simulate;
      _remainingSec = durationSec;
      _result = null;
    });

    if (simulate) {
      var elapsedMs = 0;
      _simTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        final burst = SampleGaitStream.generateImuBurst(
          startMs: elapsedMs,
          durationMs: 200,
        );
        _accelSamples.addAll(burst.accel);
        _gyroSamples.addAll(burst.gyro);
        elapsedMs += 200;
      });
    }

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSec > 1) {
        setState(() => _remainingSec--);
      } else {
        timer.cancel();
        _finishCapture(durationSec.toDouble());
      }
    });
  }

  void _stopCapture() {
    _countdownTimer?.cancel();
    _simTimer?.cancel();
    setState(() {
      _isRunning = false;
      _remainingSec = _captureSeconds;
    });
  }

  void _finishCapture(double durationSec) {
    _simTimer?.cancel();
    final res = GaitFeatureExtractor.computeImuSwayResult(
      accelSamples: _accelSamples,
      gyroSamples: _gyroSamples,
      durationSec: durationSec,
      usedSampleData: _isSimulated,
    );
    setState(() {
      _isRunning = false;
      _result = res;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final textTheme = Theme.of(context).textTheme;

    if (_result != null) {
      return GaitResultView(
        result: _result!,
        onRunAgain: () {
          setState(() {
            _result = null;
            _remainingSec = _captureSeconds;
          });
        },
      );
    }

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
                  Text(s.imuTitle, style: textTheme.headlineMedium),
                  const SizedBox(height: 10),
                  Text(s.imuInstructions, style: textTheme.bodyLarge),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Centered timer ring
          Center(
            child: Container(
              width: 184,
              height: 184,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _isRunning
                    ? AppTheme.primaryContainer
                    : AppTheme.surface,
                border: Border.all(
                  color: _isRunning ? AppTheme.primary : AppTheme.border,
                  width: _isRunning ? 8 : 5,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.balance_rounded,
                    color: AppTheme.primary,
                    size: _isRunning ? 32 : 40,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_remainingSec}s',
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          if (_sensorChecked && !_sensorAvailable) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.statusOfflineBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppTheme.statusOfflineBorder,
                  width: 1.4,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.sensors_off_rounded,
                    color: AppTheme.statusOfflineFg,
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.sensorUnavailableNotice,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.statusOfflineFg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          if (!_isRunning) ...[
            if (_sensorAvailable)
              FilledButton.icon(
                onPressed: () => _startCapture(simulate: false),
                icon: const Icon(Icons.play_arrow_rounded, size: 28),
                label: Text(s.startSwayCheck),
              )
            else
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.secondary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => _startCapture(simulate: true),
                icon: const Icon(Icons.sensors_rounded, size: 26),
                label: Text(s.simulateSensorButton),
              ),
            if (_sensorAvailable) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _startCapture(simulate: true),
                icon: const Icon(Icons.science_outlined, size: 24),
                label: Text(s.simulateSensorButton),
              ),
            ],
          ] else
            OutlinedButton.icon(
              onPressed: _stopCapture,
              icon: const Icon(Icons.stop_rounded, size: 26),
              label: Text(s.stopCheck),
            ),
        ],
      ),
    );
  }
}
