import 'package:mediapipe_vision/mediapipe_vision.dart';

/// Non-web stub for browser frame capture.
Future<void> submitWebVideoFrame(
  PoseLandmarker landmarker,
  int timestampMs,
) async {
  // No-op off Web; native platforms use CPU-delegate RAM buffers directly.
}
