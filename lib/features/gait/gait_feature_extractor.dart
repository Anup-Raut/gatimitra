import 'dart:math' as math;

/// A single normalized body landmark (0..1 image coordinates).
class PoseLandmarkPoint {
  const PoseLandmarkPoint({
    required this.x,
    required this.y,
    this.z = 0.0,
    this.visibility = 1.0,
  });

  final double x;
  final double y;
  final double z;
  final double visibility;

  PoseLandmarkPoint copyWith({
    double? x,
    double? y,
    double? z,
    double? visibility,
  }) {
    return PoseLandmarkPoint(
      x: x ?? this.x,
      y: y ?? this.y,
      z: z ?? this.z,
      visibility: visibility ?? this.visibility,
    );
  }
}

/// Strongly typed 33-landmark pose frame paired with a millisecond timestamp.
class PoseFrame {
  const PoseFrame({
    required this.timestampMs,
    required this.landmarks,
  });

  final int timestampMs;
  final List<PoseLandmarkPoint> landmarks;

  bool get hasFullPose => landmarks.length >= 33;
}

/// A single 3-axis IMU reading (accelerometer or gyroscope) with timestamp.
class ImuSample {
  const ImuSample({
    required this.timestampMs,
    required this.x,
    required this.y,
    required this.z,
  });

  final int timestampMs;
  final double x;
  final double y;
  final double z;
}

/// Numeric-only gait or balance sway wellness summary.
class GaitResult {
  const GaitResult({
    required this.mode,
    this.gaitSpeedMps,
    this.cadenceSpm,
    this.stepSymmetryPct,
    this.strideVariabilityCvPct,
    required this.stabilityScore,
    this.stepCount = 0,
    required this.durationSec,
    this.swayMagnitude,
    this.usedSampleData = false,
  });

  /// `'camera_walk'` or `'imu_sway'`.
  final String mode;
  final double? gaitSpeedMps;
  final double? cadenceSpm;
  final double? stepSymmetryPct;
  final double? strideVariabilityCvPct;

  /// Normalized 0..100 stability / wellness score.
  final int stabilityScore;
  final int stepCount;
  final double durationSec;
  final double? swayMagnitude;
  final bool usedSampleData;

  /// Friendly non-diagnostic baseline label.
  bool get isSteadyBaseline => stabilityScore >= 75;

  Map<String, dynamic> toSessionJson(String userId) {
    return {
      'user_id': userId,
      'mode': mode,
      'gait_speed_mps': gaitSpeedMps != null
          ? double.parse(gaitSpeedMps!.toStringAsFixed(3))
          : null,
      'cadence_spm':
          cadenceSpm != null ? double.parse(cadenceSpm!.toStringAsFixed(1)) : null,
      'symmetry_pct': stepSymmetryPct != null
          ? double.parse(stepSymmetryPct!.toStringAsFixed(1))
          : null,
      'stride_cv_pct': strideVariabilityCvPct != null
          ? double.parse(strideVariabilityCvPct!.toStringAsFixed(1))
          : null,
      'wellness_score': stabilityScore.clamp(0, 100),
      'factor_breakdown': {
        'step_count': stepCount,
        'duration_sec': double.parse(durationSec.toStringAsFixed(2)),
        'sway_magnitude': swayMagnitude != null
            ? double.parse(swayMagnitude!.toStringAsFixed(4))
            : null,
        'sample_stream': usedSampleData,
      },
    };
  }
}

/// Key MediaPipe Pose landmark indices for lower-body & torso tracking.
abstract final class PoseIndices {
  static const int nose = 0;
  static const int leftShoulder = 11;
  static const int rightShoulder = 12;
  static const int leftHip = 23;
  static const int rightHip = 24;
  static const int leftKnee = 25;
  static const int rightKnee = 26;
  static const int leftAnkle = 27;
  static const int rightAnkle = 28;
  static const int leftHeel = 29;
  static const int rightHeel = 30;
  static const int leftFootIndex = 31;
  static const int rightFootIndex = 32;

  static const List<int> trackedKeypoints = [
    leftShoulder,
    rightShoulder,
    leftHip,
    rightHip,
    leftKnee,
    rightKnee,
    leftAnkle,
    rightAnkle,
    leftHeel,
    rightHeel,
    leftFootIndex,
    rightFootIndex,
  ];
}

class _HeelStrikeEvent {
  const _HeelStrikeEvent({
    required this.timestampMs,
    required this.isLeft,
    required this.ankleSeparationNorm,
    required this.bodySpanNorm,
  });

  final int timestampMs;
  final bool isLeft;
  final double ankleSeparationNorm;
  final double bodySpanNorm;
}

/// Pure Dart biomechanics engine for Pose Walk & IMU Sway wellness analysis.
///
/// Raw camera frames are never stored or retained; only numeric coordinates
/// are smoothed in RAM to compute summary wellness metrics.
class GaitFeatureExtractor {
  GaitFeatureExtractor({
    required this.heightCm,
    this.emaAlpha = 0.35,
  });

  final double heightCm;
  final double emaAlpha;

  List<PoseLandmarkPoint>? _smoothed;
  PoseFrame? _previousFrame;
  double? _prevLeftHeelVy;
  double? _prevRightHeelVy;
  int _lastLeftStrikeMs = -1000;
  int _lastRightStrikeMs = -1000;
  int _lastAnyStrikeMs = -1000;

  final List<_HeelStrikeEvent> _strikes = [];
  final List<double> _bodySpans = [];
  int? _firstTimestampMs;
  int? _lastTimestampMs;
  int _frameCount = 0;

  List<PoseLandmarkPoint>? get lastSmoothedLandmarks => _smoothed;

  int get frameCount => _frameCount;

  int get detectedStepCount => _strikes.length;

  /// Reset accumulated state for a new capture.
  void reset() {
    _smoothed = null;
    _previousFrame = null;
    _prevLeftHeelVy = null;
    _prevRightHeelVy = null;
    _lastLeftStrikeMs = -1000;
    _lastRightStrikeMs = -1000;
    _lastAnyStrikeMs = -1000;
    _strikes.clear();
    _bodySpans.clear();
    _firstTimestampMs = null;
    _lastTimestampMs = null;
    _frameCount = 0;
  }

  /// Checks whether a person's head-to-ankles are clearly framed.
  static bool isFullBodyFramed(List<PoseLandmarkPoint> landmarks) {
    if (landmarks.length < 33) return false;
    final nose = landmarks[PoseIndices.nose];
    final leftAnkle = landmarks[PoseIndices.leftAnkle];
    final rightAnkle = landmarks[PoseIndices.rightAnkle];

    final noseOk = nose.visibility >= 0.45 && nose.y >= 0.03 && nose.y <= 0.60;
    final anklesVisible =
        leftAnkle.visibility >= 0.40 && rightAnkle.visibility >= 0.40;
    final anklesInFrame = leftAnkle.y <= 0.97 && rightAnkle.y <= 0.97;
    final avgAnkleY = (leftAnkle.y + rightAnkle.y) * 0.5;
    final sufficientSpan = (avgAnkleY - nose.y) >= 0.30;

    return noseOk && anklesVisible && anklesInFrame && sufficientSpan;
  }

  /// Applies EMA smoothing on key lower-body & torso landmarks and records
  /// heel-strike events from ankle separation + vertical heel velocity.
  PoseFrame processFrame(PoseFrame raw) {
    if (!raw.hasFullPose) return raw;

    final next = List<PoseLandmarkPoint>.generate(raw.landmarks.length, (i) {
      final p = raw.landmarks[i];
      if (_smoothed == null || i >= _smoothed!.length) return p;
      final isKey = PoseIndices.trackedKeypoints.contains(i) ||
          i == PoseIndices.nose;
      if (!isKey) return p;
      final prev = _smoothed![i];
      return PoseLandmarkPoint(
        x: prev.x + emaAlpha * (p.x - prev.x),
        y: prev.y + emaAlpha * (p.y - prev.y),
        z: prev.z + emaAlpha * (p.z - prev.z),
        visibility: prev.visibility + emaAlpha * (p.visibility - prev.visibility),
      );
    });

    _smoothed = next;
    _firstTimestampMs ??= raw.timestampMs;
    _lastTimestampMs = raw.timestampMs;
    _frameCount++;

    final nose = next[PoseIndices.nose];
    final leftAnkle = next[PoseIndices.leftAnkle];
    final rightAnkle = next[PoseIndices.rightAnkle];
    final leftHeel = next[PoseIndices.leftHeel];
    final rightHeel = next[PoseIndices.rightHeel];

    final bodySpan = math.max(
      0.15,
      ((leftAnkle.y + rightAnkle.y) * 0.5) - nose.y,
    );
    _bodySpans.add(bodySpan);

    final prevFrame = _previousFrame;
    if (prevFrame != null) {
      final dtSec = (raw.timestampMs - prevFrame.timestampMs) / 1000.0;
      if (dtSec > 0.004 && dtSec < 0.5) {
        final leftVy =
            (leftHeel.y - prevFrame.landmarks[PoseIndices.leftHeel].y) / dtSec;
        final rightVy =
            (rightHeel.y - prevFrame.landmarks[PoseIndices.rightHeel].y) / dtSec;

        final ankleSepX = (leftAnkle.x - rightAnkle.x).abs();
        final minAnkleSep = bodySpan * 0.055;

        // Vertical heel velocity drops from positive (descending) to <= 0 (stance contact).
        final leftLanding = _prevLeftHeelVy != null &&
            _prevLeftHeelVy! > 0.025 &&
            leftVy <= 0.025 &&
            leftHeel.y >= rightHeel.y - 0.015;
        final rightLanding = _prevRightHeelVy != null &&
            _prevRightHeelVy! > 0.025 &&
            rightVy <= 0.025 &&
            rightHeel.y >= leftHeel.y - 0.015;

        const minSameFootMs = 520;
        const minAnyStepMs = 260;

        if (leftLanding &&
            ankleSepX >= minAnkleSep &&
            raw.timestampMs - _lastLeftStrikeMs >= minSameFootMs &&
            raw.timestampMs - _lastAnyStrikeMs >= minAnyStepMs) {
          _lastLeftStrikeMs = raw.timestampMs;
          _lastAnyStrikeMs = raw.timestampMs;
          _strikes.add(
            _HeelStrikeEvent(
              timestampMs: raw.timestampMs,
              isLeft: true,
              ankleSeparationNorm: ankleSepX,
              bodySpanNorm: bodySpan,
            ),
          );
        } else if (rightLanding &&
            ankleSepX >= minAnkleSep &&
            raw.timestampMs - _lastRightStrikeMs >= minSameFootMs &&
            raw.timestampMs - _lastAnyStrikeMs >= minAnyStepMs) {
          _lastRightStrikeMs = raw.timestampMs;
          _lastAnyStrikeMs = raw.timestampMs;
          _strikes.add(
            _HeelStrikeEvent(
              timestampMs: raw.timestampMs,
              isLeft: false,
              ankleSeparationNorm: ankleSepX,
              bodySpanNorm: bodySpan,
            ),
          );
        }

        _prevLeftHeelVy = leftVy;
        _prevRightHeelVy = rightVy;
      }
    }

    final smoothedFrame = PoseFrame(
      timestampMs: raw.timestampMs,
      landmarks: next,
    );
    _previousFrame = smoothedFrame;
    return smoothedFrame;
  }

  /// Computes final gait biomechanics metrics from accumulated heel strikes.
  GaitResult finalize({bool usedSampleData = false}) {
    final durationSec = _firstTimestampMs != null && _lastTimestampMs != null
        ? math.max(1.0, (_lastTimestampMs! - _firstTimestampMs!) / 1000.0)
        : 5.0;

    // Effective nose-to-ankle span in meters (~88% of crown-to-sole height).
    final effectiveHeightM = (heightCm.clamp(100.0, 220.0) / 100.0) * 0.88;
    final medianSpan = _median(_bodySpans) ?? 0.65;
    final metersPerNormUnit = effectiveHeightM / math.max(0.20, medianSpan);

    final stepIntervalsSec = <double>[];
    final leftStanceSec = <double>[];
    final rightStanceSec = <double>[];
    final stepLengthsM = <double>[];

    for (var i = 1; i < _strikes.length; i++) {
      final prev = _strikes[i - 1];
      final curr = _strikes[i];
      final dt = (curr.timestampMs - prev.timestampMs) / 1000.0;
      if (dt >= 0.25 && dt <= 2.0) {
        stepIntervalsSec.add(dt);
        if (prev.isLeft) {
          leftStanceSec.add(dt);
        } else {
          rightStanceSec.add(dt);
        }
        final stepLen = (curr.ankleSeparationNorm * metersPerNormUnit)
            .clamp(0.25, 1.10);
        stepLengthsM.add(stepLen);
      }
    }

    double cadenceSpm;
    double gaitSpeedMps;
    double symmetryPct;
    double strideCvPct;

    if (stepIntervalsSec.isNotEmpty) {
      final meanStepTime = _mean(stepIntervalsSec);
      cadenceSpm = (60.0 / meanStepTime).clamp(40.0, 160.0);

      final meanStepLength = _mean(stepLengthsM);
      gaitSpeedMps = (meanStepLength / meanStepTime).clamp(0.25, 2.2);

      // Step symmetry from left vs right stance duration ratio.
      if (leftStanceSec.isNotEmpty && rightStanceSec.isNotEmpty) {
        final leftMean = _mean(leftStanceSec);
        final rightMean = _mean(rightStanceSec);
        final longer = math.max(leftMean, rightMean);
        final shorter = math.min(leftMean, rightMean);
        symmetryPct = ((shorter / longer) * 100.0).clamp(50.0, 100.0);
      } else {
        symmetryPct = 92.0;
      }

      // Stride variability CV = (std / mean) * 100.
      if (stepIntervalsSec.length >= 2 && meanStepTime > 0) {
        final variance = stepIntervalsSec
                .map((x) => (x - meanStepTime) * (x - meanStepTime))
                .reduce((a, b) => a + b) /
            stepIntervalsSec.length;
        strideCvPct = ((math.sqrt(variance) / meanStepTime) * 100.0)
            .clamp(0.5, 40.0);
      } else {
        strideCvPct = 3.2;
      }
    } else {
      // Conservative fallback when too few heel-strikes were captured.
      cadenceSpm = 0.0;
      gaitSpeedMps = 0.0;
      symmetryPct = 0.0;
      strideCvPct = 0.0;
    }

    // Wellness stability index (0..100), non-diagnostic.
    int stabilityScore;
    if (stepIntervalsSec.isEmpty) {
      stabilityScore = 50;
    } else {
      final symScore = symmetryPct; // 50..100
      final cvScore = (100.0 - strideCvPct * 4.5).clamp(20.0, 100.0);
      final cadenceScore =
          (100.0 - (cadenceSpm - 102.0).abs() * 0.9).clamp(40.0, 100.0);
      stabilityScore =
          (symScore * 0.45 + cvScore * 0.35 + cadenceScore * 0.20)
              .round()
              .clamp(0, 100);
    }

    return GaitResult(
      mode: 'camera_walk',
      gaitSpeedMps: gaitSpeedMps,
      cadenceSpm: cadenceSpm,
      stepSymmetryPct: symmetryPct,
      strideVariabilityCvPct: strideCvPct,
      stabilityScore: stabilityScore,
      stepCount: _strikes.length,
      durationSec: durationSec,
      usedSampleData: usedSampleData,
    );
  }

  /// Computes a balance/sway wellness result from 3-axis accelerometer and
  /// gyroscope samples filtered through a 4th-order 5 Hz Butterworth low-pass filter.
  static GaitResult computeImuSwayResult({
    required List<ImuSample> accelSamples,
    required List<ImuSample> gyroSamples,
    required double durationSec,
    double sampleRateHz = 50.0,
    bool usedSampleData = false,
  }) {
    final axFilter = ButterworthLowPass4thOrder(
      cutoffHz: 5.0,
      sampleRateHz: sampleRateHz,
    );
    final ayFilter = ButterworthLowPass4thOrder(
      cutoffHz: 5.0,
      sampleRateHz: sampleRateHz,
    );
    final azFilter = ButterworthLowPass4thOrder(
      cutoffHz: 5.0,
      sampleRateHz: sampleRateHz,
    );

    final filteredAccelMag = <double>[];
    for (final s in accelSamples) {
      final fx = axFilter.filter(s.x);
      final fy = ayFilter.filter(s.y);
      final fz = azFilter.filter(s.z);
      filteredAccelMag.add(math.sqrt(fx * fx + fy * fy + fz * fz));
    }

    final gxFilter = ButterworthLowPass4thOrder(
      cutoffHz: 5.0,
      sampleRateHz: sampleRateHz,
    );
    final gyFilter = ButterworthLowPass4thOrder(
      cutoffHz: 5.0,
      sampleRateHz: sampleRateHz,
    );
    final gzFilter = ButterworthLowPass4thOrder(
      cutoffHz: 5.0,
      sampleRateHz: sampleRateHz,
    );

    final filteredGyroMag = <double>[];
    for (final s in gyroSamples) {
      final fx = gxFilter.filter(s.x);
      final fy = gyFilter.filter(s.y);
      final fz = gzFilter.filter(s.z);
      filteredGyroMag.add(math.sqrt(fx * fx + fy * fy + fz * fz));
    }

    final accelRms = _rms(filteredAccelMag);
    final gyroRms = _rms(filteredGyroMag);
    final swayMagnitude = accelRms + gyroRms * 0.6;

    // Higher RMS sway -> lower stability score, bounded 0..100.
    final stabilityScore = (100.0 - (swayMagnitude * 42.0)).round().clamp(25, 100);
    final estimatedSymmetry =
        (96.0 - (swayMagnitude * 8.0)).clamp(70.0, 99.0);
    final estimatedCv = (2.2 + (swayMagnitude * 4.0)).clamp(1.5, 22.0);

    return GaitResult(
      mode: 'imu_sway',
      gaitSpeedMps: null,
      cadenceSpm: null,
      stepSymmetryPct: estimatedSymmetry,
      strideVariabilityCvPct: estimatedCv,
      stabilityScore: stabilityScore,
      stepCount: 0,
      durationSec: math.max(1.0, durationSec),
      swayMagnitude: swayMagnitude,
      usedSampleData: usedSampleData,
    );
  }

  static double _mean(List<double> values) {
    if (values.isEmpty) return 0.0;
    return values.reduce((a, b) => a + b) / values.length;
  }

  static double _rms(List<double> values) {
    if (values.isEmpty) return 0.0;
    final sumSq = values.map((v) => v * v).reduce((a, b) => a + b);
    return math.sqrt(sumSq / values.length);
  }

  static double? _median(List<double> values) {
    if (values.isEmpty) return null;
    final sorted = List<double>.from(values)..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) * 0.5;
  }
}

/// 4th-order low-pass Butterworth filter implemented as two cascaded biquad
/// (Direct Form II transposed) sections with bilinear transform coefficients.
class ButterworthLowPass4thOrder {
  ButterworthLowPass4thOrder({
    this.cutoffHz = 5.0,
    this.sampleRateHz = 50.0,
  }) {
    final safeFs = math.max(sampleRateHz, cutoffHz * 2.2);
    final safeFc = cutoffHz.clamp(0.1, safeFs * 0.45);
    // Butterworth 4th-order quality factors for two cascaded 2nd-order sections.
    _s1 = _BiquadLowPass(fc: safeFc, fs: safeFs, q: 0.5411961);
    _s2 = _BiquadLowPass(fc: safeFc, fs: safeFs, q: 1.3065630);
  }

  final double cutoffHz;
  final double sampleRateHz;
  late final _BiquadLowPass _s1;
  late final _BiquadLowPass _s2;

  double filter(double input) => _s2.process(_s1.process(input));

  void reset() {
    _s1.reset();
    _s2.reset();
  }
}

class _BiquadLowPass {
  _BiquadLowPass({
    required double fc,
    required double fs,
    required double q,
  }) {
    final omega = 2.0 * math.pi * (fc / fs);
    final sinW = math.sin(omega);
    final cosW = math.cos(omega);
    final alpha = sinW / (2.0 * q);
    final a0 = 1.0 + alpha;

    b0 = ((1.0 - cosW) / 2.0) / a0;
    b1 = (1.0 - cosW) / a0;
    b2 = ((1.0 - cosW) / 2.0) / a0;
    a1 = (-2.0 * cosW) / a0;
    a2 = (1.0 - alpha) / a0;
  }

  late final double b0;
  late final double b1;
  late final double b2;
  late final double a1;
  late final double a2;

  double _z1 = 0.0;
  double _z2 = 0.0;

  double process(double x) {
    final y = b0 * x + _z1;
    _z1 = b1 * x - a1 * y + _z2;
    _z2 = b2 * x - a2 * y;
    return y;
  }

  void reset() {
    _z1 = 0.0;
    _z2 = 0.0;
  }
}
