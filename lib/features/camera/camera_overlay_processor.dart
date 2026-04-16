import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../ai_vision/models.dart';

/// Class helper yang ibarat 'tukang sablon'. Tugasnya gampang:
/// nyetak hasil deteksi (kotak-kotak merah/biru & tulisan) *permanently*
/// tembus ke file fotonya lewat `Canvas`. Jadi pas disave, laporannya udah ada markingnya.
class CameraOverlayProcessor {
  /// Burns normalized bounding boxes and labels entirely into the `originalBytes`
  /// (e.g., from an XFile) and returns a new JPEG/PNG image as `Uint8List`.
  static Future<Uint8List> burnOverlay(
    Uint8List originalBytes,
    List<DetectionResult> detections,
  ) async {
    final ui.Codec codec = await ui.instantiateImageCodec(originalBytes);
    final ui.FrameInfo frameInfo = await codec.getNextFrame();
    final ui.Image image = frameInfo.image;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Draw the original image taking the whole bounds
    canvas.drawImage(image, Offset.zero, Paint());

    final imageWidth = image.width.toDouble();
    final imageHeight = image.height.toDouble();

    final boxPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0;

    for (final detection in detections) {
      boxPaint.color = detection.color;

      // Detection comes in normalized coords (0.0 - 1.0)
      final left = detection.x * imageWidth;
      final top = detection.y * imageHeight;
      final width = detection.width * imageWidth;
      final height = detection.height * imageHeight;

      final rect = Rect.fromLTWH(left, top, width, height);
      canvas.drawRect(rect, boxPaint);

      // Draw label background and text overlay
      final textSpan = TextSpan(
        text: detection.label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 32, // Increase font size for high-res captured image
          fontWeight: FontWeight.bold,
        ),
      );

      final textPainter = TextPainter(
        text: textSpan,
        textDirection: ui.TextDirection.ltr,
      );
      textPainter.layout();

      final textBgRect = Rect.fromLTWH(
        left,
        top - textPainter.height - 8,
        textPainter.width + 16,
        textPainter.height + 8,
      );

      final bgPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = detection.color;

      canvas.drawRect(textBgRect, bgPaint);
      textPainter.paint(canvas, Offset(left + 8, top - textPainter.height - 4));
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage(image.width, image.height);
    final ByteData? byteData = await img.toByteData(
      format: ui.ImageByteFormat.png,
    );
    return byteData!.buffer.asUint8List();
  }
}
