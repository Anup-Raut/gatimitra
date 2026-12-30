import 'package:mediapipe_vision/mediapipe_vision.dart';

import 'gait_feature_extractor.dart';
import 'pose_frame_bridge_stub.dart'
    if (dart.library.js_interop) 'pose_frame_bridge_web.dart' as platform_bridge;

/// Cross-platform helper wrapping MediaPipe `PoseLandmarker` creation and
/// RAM-only frame submission.
///
/// CRITICAL (AGENTS.md): Always uses [Delegate.cpu] on Android — never GPU
/// delegate in MediaPipe.
abstract final class PoseFrameBridge {
  static Future<PoseLandmarker> createPoseLandmarker() {
    return PoseLandmarker.create(
      PoseLandmarkerOptions(
        model: VisionModels.poseLandmarker,
        runningMode: RunningMode.liveStream,
        delegate: Delegate.cpu,
        numPoses: 1,
        minPoseDetectionConfidence: 0.5,
        minPosePresenceConfidence: 0.5,
        minTrackingConfidence: 0.5,
      ),
    );
  }

  static Future<void> submitWebFrame(
    PoseLandmarker landmarker,
    int timestampMs,
  ) {
    return platform_bridge.submitWebVideoFrame(landmarker, timestampMs);
  }

  static PoseFrame? toPoseFrame(PoseLandmarkerResult result) {
    if (result.poseLandmarks.isEmpty) return null;
    final raw = result.poseLandmarks.first;
    if (raw.length < 33) return null;

    final points = raw
        .map(
          (lm) => PoseLandmarkPoint(
            x: lm.x,
            y: lm.y,
            z: lm.z,
            visibility: lm.visibility ?? 0.9,
          ),
        )
        .toList(growable: false);

    return PoseFrame(
      timestampMs:
          result.timestampMilliseconds ?? DateTime.now().millisecondsSinceEpoch,
      landmarks: points,
    );
  }
}
