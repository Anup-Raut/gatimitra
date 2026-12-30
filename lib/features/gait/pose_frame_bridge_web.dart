import 'dart:js_interop';

import 'package:mediapipe_vision/mediapipe_vision.dart';
import 'package:web/web.dart' as web;

/// Web-only zero-copy frame capture from the active `<video>` element created
/// by `camera_web`. Never calls `cameraController.startImageStream()`.
///
/// The `ImageBitmap` stays strictly in memory and is closed by the MediaPipe
/// worker after inference (or immediately if dropped).
Future<void> submitWebVideoFrame(
  PoseLandmarker landmarker,
  int timestampMs,
) async {
  final element = web.document.querySelector('video');
  if (element == null) return;

  final video = element as web.HTMLVideoElement;
  if (video.readyState < 2 || video.videoWidth == 0 || video.videoHeight == 0) {
    return;
  }

  final bitmap = await web.window.createImageBitmap(video).toDart;
  landmarker.detectAsync(
    VisionImage.fromBrowserFrame(
      bitmap,
      width: bitmap.width,
      height: bitmap.height,
    ),
    timestampMilliseconds: timestampMs,
  );
}
