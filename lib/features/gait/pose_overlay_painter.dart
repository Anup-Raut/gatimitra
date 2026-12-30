import 'package:material_ui/material_ui.dart';

import 'gait_feature_extractor.dart';

/// Draws the translucent framing silhouette guide (turning green when a full
/// person from head to ankles is detected) and glowing lower-body & torso
/// skeleton connectors.
class PoseOverlayPainter extends CustomPainter {
  const PoseOverlayPainter({
    required this.landmarks,
    required this.isFullBodyFramed,
  });

  final List<PoseLandmarkPoint>? landmarks;
  final bool isFullBodyFramed;

  static const List<(int, int)> _connections = [
    // Shoulders & torso
    (PoseIndices.leftShoulder, PoseIndices.rightShoulder),
    (PoseIndices.leftShoulder, PoseIndices.leftHip),
    (PoseIndices.rightShoulder, PoseIndices.rightHip),
    (PoseIndices.leftHip, PoseIndices.rightHip),
    // Arms (subtle upper context)
    (PoseIndices.leftShoulder, 13),
    (13, 15),
    (PoseIndices.rightShoulder, 14),
    (14, 16),
    // Legs
    (PoseIndices.leftHip, PoseIndices.leftKnee),
    (PoseIndices.leftKnee, PoseIndices.leftAnkle),
    (PoseIndices.rightHip, PoseIndices.rightKnee),
    (PoseIndices.rightKnee, PoseIndices.rightAnkle),
    // Feet & heels
    (PoseIndices.leftAnkle, PoseIndices.leftHeel),
    (PoseIndices.leftHeel, PoseIndices.leftFootIndex),
    (PoseIndices.leftAnkle, PoseIndices.leftFootIndex),
    (PoseIndices.rightAnkle, PoseIndices.rightHeel),
    (PoseIndices.rightHeel, PoseIndices.rightFootIndex),
    (PoseIndices.rightAnkle, PoseIndices.rightFootIndex),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    _paintFramingSilhouette(canvas, size);

    final pts = landmarks;
    if (pts == null || pts.length < 33) return;

    Offset toCanvas(PoseLandmarkPoint p) => Offset(p.x * size.width, p.y * size.height);

    // Outer glow connectors
    final glowPaint = Paint()
      ..color = const Color(0xFF2CE59B).withValues(alpha: 0.35)
      ..strokeWidth = 8.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Crisp core connectors
    final bonePaint = Paint()
      ..color = const Color(0xFF5CFFB8)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final (aIdx, bIdx) in _connections) {
      if (aIdx >= pts.length || bIdx >= pts.length) continue;
      final a = pts[aIdx];
      final b = pts[bIdx];
      if (a.visibility < 0.35 || b.visibility < 0.35) continue;
      final pa = toCanvas(a);
      final pb = toCanvas(b);
      canvas.drawLine(pa, pb, glowPaint);
      canvas.drawLine(pa, pb, bonePaint);
    }

    // Joint nodes for tracked keypoints + nose
    final nodeGlow = Paint()
      ..color = const Color(0xFF2CE59B).withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;
    final nodeCore = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final nodeBorder = Paint()
      ..color = const Color(0xFF0E5A2B)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    for (final idx in [PoseIndices.nose, ...PoseIndices.trackedKeypoints]) {
      if (idx >= pts.length) continue;
      final p = pts[idx];
      if (p.visibility < 0.35) continue;
      final c = toCanvas(p);
      canvas.drawCircle(c, 8.5, nodeGlow);
      canvas.drawCircle(c, 4.6, nodeCore);
      canvas.drawCircle(c, 4.6, nodeBorder);
    }
  }

  void _paintFramingSilhouette(Canvas canvas, Size size) {
    final guideColor = isFullBodyFramed
        ? const Color(0xFF2CE59B)
        : const Color(0xFFFFCF70);

    final rect = Rect.fromLTWH(
      size.width * 0.14,
      size.height * 0.06,
      size.width * 0.72,
      size.height * 0.88,
    );

    final guideBorder = Paint()
      ..color = guideColor.withValues(alpha: isFullBodyFramed ? 0.85 : 0.65)
      ..strokeWidth = isFullBodyFramed ? 3.0 : 2.2
      ..style = PaintingStyle.stroke;

    final cornerLen = size.width * 0.09;
    // Top-left
    canvas.drawLine(rect.topLeft, rect.topLeft + Offset(cornerLen, 0), guideBorder);
    canvas.drawLine(rect.topLeft, rect.topLeft + Offset(0, cornerLen), guideBorder);
    // Top-right
    canvas.drawLine(rect.topRight, rect.topRight + Offset(-cornerLen, 0), guideBorder);
    canvas.drawLine(rect.topRight, rect.topRight + Offset(0, cornerLen), guideBorder);
    // Bottom-left
    canvas.drawLine(rect.bottomLeft, rect.bottomLeft + Offset(cornerLen, 0), guideBorder);
    canvas.drawLine(rect.bottomLeft, rect.bottomLeft + Offset(0, -cornerLen), guideBorder);
    // Bottom-right
    canvas.drawLine(rect.bottomRight, rect.bottomRight + Offset(-cornerLen, 0), guideBorder);
    canvas.drawLine(rect.bottomRight, rect.bottomRight + Offset(0, -cornerLen), guideBorder);

    // Subtle human silhouette guide when no pose is locked yet
    final silPaint = Paint()
      ..color = guideColor.withValues(alpha: isFullBodyFramed ? 0.16 : 0.12)
      ..style = PaintingStyle.fill;

    final cx = size.width * 0.5;
    // Head oval
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, size.height * 0.15),
        width: size.width * 0.13,
        height: size.height * 0.11,
      ),
      silPaint,
    );
    // Torso rounded rect
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, size.height * 0.40),
          width: size.width * 0.24,
          height: size.height * 0.30,
        ),
        const Radius.circular(24),
      ),
      silPaint,
    );
    // Left / right leg silhouettes
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          cx - size.width * 0.11,
          size.height * 0.54,
          size.width * 0.09,
          size.height * 0.36,
        ),
        const Radius.circular(18),
      ),
      silPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          cx + size.width * 0.02,
          size.height * 0.54,
          size.width * 0.09,
          size.height * 0.36,
        ),
        const Radius.circular(18),
      ),
      silPaint,
    );
  }

  @override
  bool shouldRepaint(covariant PoseOverlayPainter oldDelegate) {
    return oldDelegate.landmarks != landmarks ||
        oldDelegate.isFullBodyFramed != isFullBodyFramed;
  }
}
