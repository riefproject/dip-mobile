import 'package:flutter/material.dart';

import 'models.dart';

class DetectionOverlayPainter extends CustomPainter {
  final List<DetectionResult> detections;

  DetectionOverlayPainter({required this.detections});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    for (final detection in detections) {
      paint.color = detection.color;

      final left = detection.x * size.width;
      final top = detection.y * size.height;
      final width = detection.width * size.width;
      final height = detection.height * size.height;

      final rect = Rect.fromLTWH(left, top, width, height);
      canvas.drawRect(rect, paint);

      final textSpan = TextSpan(
        text: detection.label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      );

      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();

      final textBgRect = Rect.fromLTWH(
        left,
        top - textPainter.height - 4,
        textPainter.width + 8,
        textPainter.height + 4,
      );

      final bgPaint = Paint()
        ..color = detection.color
        ..style = PaintingStyle.fill;
      canvas.drawRect(textBgRect, bgPaint);

      textPainter.paint(canvas, Offset(left + 4, top - textPainter.height - 2));
    }
  }

  @override
  bool shouldRepaint(covariant DetectionOverlayPainter oldDelegate) {
    return oldDelegate.detections != detections;
  }
}
