import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gatimitra/features/gait/gait_feature_extractor.dart';
import 'package:gatimitra/features/gait/sample_gait_stream.dart';

void main() {
  test('Sample 33-landmark walk stream yields valid gait metrics', () {
    final extractor = GaitFeatureExtractor(heightCm: 158.0);
    final frames = SampleGaitStream.generateWalkSequence(
      durationMs: 6000,
      frameIntervalMs: 33,
    );

    for (final frame in frames) {
      final smoothed = extractor.processFrame(frame);
      expect(smoothed.landmarks.length, 33);
    }

    final result = extractor.finalize(usedSampleData: true);

    expect(result.mode, 'camera_walk');
    expect(result.stepCount, greaterThanOrEqualTo(4));
    expect(result.cadenceSpm, inInclusiveRange(70.0, 140.0));
    expect(result.gaitSpeedMps, greaterThan(0.3));
    expect(result.stepSymmetryPct, inInclusiveRange(70.0, 100.0));
    expect(result.strideVariabilityCvPct, greaterThanOrEqualTo(0.0));
    expect(result.stabilityScore, inInclusiveRange(50, 100));

    final payload = result.toSessionJson('user-123');
    expect(payload['user_id'], 'user-123');
    expect(payload['mode'], 'camera_walk');
    expect(payload['wellness_score'], result.stabilityScore);
  });

  test('EMA smoothing dampens abrupt landmark jitter', () {
    final extractor = GaitFeatureExtractor(heightCm: 165.0, emaAlpha: 0.3);
    final base = SampleGaitStream.buildWalkFrame(0);
    extractor.processFrame(base);

    // Inject an abrupt spike on left ankle
    final spikedLandmarks = List<PoseLandmarkPoint>.from(base.landmarks);
    spikedLandmarks[PoseIndices.leftAnkle] =
        base.landmarks[PoseIndices.leftAnkle].copyWith(x: 0.90);
    final smoothed = extractor.processFrame(
      PoseFrame(timestampMs: 33, landmarks: spikedLandmarks),
    );

    final rawX = spikedLandmarks[PoseIndices.leftAnkle].x;
    final smoothedX = smoothed.landmarks[PoseIndices.leftAnkle].x;
    final baseX = base.landmarks[PoseIndices.leftAnkle].x;

    expect(smoothedX, greaterThan(baseX));
    expect(smoothedX, lessThan(rawX));
  });

  test('4th-order 5 Hz Butterworth filter attenuates 18 Hz noise vs 1 Hz sway',
      () {
    const fs = 50.0;
    final lowFilter = ButterworthLowPass4thOrder(cutoffHz: 5.0, sampleRateHz: fs);
    final highFilter = ButterworthLowPass4thOrder(cutoffHz: 5.0, sampleRateHz: fs);

    double maxLowOut = 0;
    double maxHighOut = 0;

    for (var i = 0; i < 150; i++) {
      final t = i / fs;
      final lowOut = lowFilter.filter(math.sin(2 * math.pi * 1.0 * t));
      final highOut = highFilter.filter(math.sin(2 * math.pi * 18.0 * t));
      if (i > 50) {
        maxLowOut = math.max(maxLowOut, lowOut.abs());
        maxHighOut = math.max(maxHighOut, highOut.abs());
      }
    }

    expect(maxLowOut, greaterThan(0.85));
    expect(maxHighOut, lessThan(0.10));
  });

  test('computeImuSwayResult returns bounded stability score and imu_sway mode',
      () {
    final burst = SampleGaitStream.generateImuBurst(
      startMs: 0,
      durationMs: 5000,
    );

    final res = GaitFeatureExtractor.computeImuSwayResult(
      accelSamples: burst.accel,
      gyroSamples: burst.gyro,
      durationSec: 5.0,
      usedSampleData: true,
    );

    expect(res.mode, 'imu_sway');
    expect(res.stabilityScore, inInclusiveRange(25, 100));
    expect(res.swayMagnitude, greaterThan(0.0));
    expect(res.gaitSpeedMps, isNull);
    expect(res.cadenceSpm, isNull);
  });
}
