import 'dart:math' as math;

import 'gait_feature_extractor.dart';

/// Generates realistic synthetic 33-landmark walking pose frames and 50 Hz
/// IMU sway samples so developers and demo judges can verify the exact
/// `GaitFeatureExtractor` + `PoseOverlayPainter` pipeline anywhere.
abstract final class SampleGaitStream {
  /// Builds a single walking frame at [elapsedMs] (~100 steps/min baseline).
  static PoseFrame buildWalkFrame(int elapsedMs) {
    final t = elapsedMs / 1000.0;
    const stepFreqHz = 1.70; // ~102 steps/min
    final phase = 2.0 * math.pi * (stepFreqHz / 2.0) * t; // full gait cycle

    final sinP = math.sin(phase);
    final cosP = math.cos(phase);
    final bob = 0.012 * math.sin(2.0 * phase).abs();

    const cx = 0.50;
    final shoulderY = 0.25 + bob;
    final hipY = 0.50 + bob;
    final noseY = 0.14 + bob;

    // Alternating left & right leg swing (horizontal spread + vertical lift).
    final leftSwingX = 0.115 * sinP;
    final rightSwingX = -0.115 * sinP;
    final leftLift = 0.045 * math.max(0.0, cosP);
    final rightLift = 0.045 * math.max(0.0, -cosP);

    final leftKneeX = cx - 0.035 + leftSwingX * 0.55;
    final rightKneeX = cx + 0.035 + rightSwingX * 0.55;
    final leftKneeY = 0.69 + bob - leftLift * 0.45;
    final rightKneeY = 0.69 + bob - rightLift * 0.45;

    final leftAnkleX = cx - 0.035 + leftSwingX;
    final rightAnkleX = cx + 0.035 + rightSwingX;
    final leftAnkleY = 0.87 - leftLift;
    final rightAnkleY = 0.87 - rightLift;

    final leftHeelY = leftAnkleY + 0.025;
    final rightHeelY = rightAnkleY + 0.025;

    final landmarks = List<PoseLandmarkPoint>.filled(
      33,
      const PoseLandmarkPoint(x: cx, y: 0.5, visibility: 0.85),
    );

    // Head
    landmarks[PoseIndices.nose] = PoseLandmarkPoint(x: cx, y: noseY, visibility: 0.98);
    // Shoulders
    landmarks[PoseIndices.leftShoulder] =
        PoseLandmarkPoint(x: cx - 0.10, y: shoulderY, visibility: 0.96);
    landmarks[PoseIndices.rightShoulder] =
        PoseLandmarkPoint(x: cx + 0.10, y: shoulderY, visibility: 0.96);
    // Elbows (13, 14) & wrists (15, 16) counter-swinging
    landmarks[13] = PoseLandmarkPoint(
      x: cx - 0.14 - leftSwingX * 0.25,
      y: shoulderY + 0.12,
      visibility: 0.90,
    );
    landmarks[14] = PoseLandmarkPoint(
      x: cx + 0.14 - rightSwingX * 0.25,
      y: shoulderY + 0.12,
      visibility: 0.90,
    );
    landmarks[15] = PoseLandmarkPoint(
      x: cx - 0.15 - leftSwingX * 0.45,
      y: shoulderY + 0.23,
      visibility: 0.88,
    );
    landmarks[16] = PoseLandmarkPoint(
      x: cx + 0.15 - rightSwingX * 0.45,
      y: shoulderY + 0.23,
      visibility: 0.88,
    );
    // Hips
    landmarks[PoseIndices.leftHip] =
        PoseLandmarkPoint(x: cx - 0.065, y: hipY, visibility: 0.96);
    landmarks[PoseIndices.rightHip] =
        PoseLandmarkPoint(x: cx + 0.065, y: hipY, visibility: 0.96);
    // Knees
    landmarks[PoseIndices.leftKnee] =
        PoseLandmarkPoint(x: leftKneeX, y: leftKneeY, visibility: 0.95);
    landmarks[PoseIndices.rightKnee] =
        PoseLandmarkPoint(x: rightKneeX, y: rightKneeY, visibility: 0.95);
    // Ankles
    landmarks[PoseIndices.leftAnkle] =
        PoseLandmarkPoint(x: leftAnkleX, y: leftAnkleY, visibility: 0.95);
    landmarks[PoseIndices.rightAnkle] =
        PoseLandmarkPoint(x: rightAnkleX, y: rightAnkleY, visibility: 0.95);
    // Heels
    landmarks[PoseIndices.leftHeel] =
        PoseLandmarkPoint(x: leftAnkleX - 0.015, y: leftHeelY, visibility: 0.93);
    landmarks[PoseIndices.rightHeel] =
        PoseLandmarkPoint(x: rightAnkleX - 0.015, y: rightHeelY, visibility: 0.93);
    // Foot indices
    landmarks[PoseIndices.leftFootIndex] =
        PoseLandmarkPoint(x: leftAnkleX + 0.032, y: leftHeelY + 0.005, visibility: 0.92);
    landmarks[PoseIndices.rightFootIndex] =
        PoseLandmarkPoint(x: rightAnkleX + 0.032, y: rightHeelY + 0.005, visibility: 0.92);

    return PoseFrame(timestampMs: elapsedMs, landmarks: landmarks);
  }

  /// Generates a complete realistic walk stream for unit testing.
  static List<PoseFrame> generateWalkSequence({
    int durationMs = 5000,
    int frameIntervalMs = 33,
  }) {
    final frames = <PoseFrame>[];
    for (var ms = 0; ms <= durationMs; ms += frameIntervalMs) {
      frames.add(buildWalkFrame(ms));
    }
    return frames;
  }

  /// Generates simulated 50 Hz IMU sway samples with gentle low-frequency sway
  /// plus small high-frequency sensor noise (filtered by the 5 Hz Butterworth).
  static ({List<ImuSample> accel, List<ImuSample> gyro}) generateImuBurst({
    required int startMs,
    required int durationMs,
    int intervalMs = 20,
  }) {
    final accel = <ImuSample>[];
    final gyro = <ImuSample>[];

    for (var dt = 0; dt < durationMs; dt += intervalMs) {
      final ms = startMs + dt;
      final t = ms / 1000.0;
      accel.add(
        ImuSample(
          timestampMs: ms,
          x: 0.14 * math.sin(2.0 * math.pi * 0.55 * t) +
              0.04 * math.sin(2.0 * math.pi * 16.0 * t),
          y: 0.11 * math.cos(2.0 * math.pi * 0.42 * t) +
              0.03 * math.cos(2.0 * math.pi * 19.0 * t),
          z: 0.08 * math.sin(2.0 * math.pi * 0.31 * t),
        ),
      );
      gyro.add(
        ImuSample(
          timestampMs: ms,
          x: 0.06 * math.sin(2.0 * math.pi * 0.48 * t),
          y: 0.05 * math.cos(2.0 * math.pi * 0.38 * t),
          z: 0.03 * math.sin(2.0 * math.pi * 0.27 * t),
        ),
      );
    }

    return (accel: accel, gyro: gyro);
  }
}
