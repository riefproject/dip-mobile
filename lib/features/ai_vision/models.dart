import 'package:flutter/material.dart';

class DetectionResult {
  final double x;
  final double y;
  final double width;
  final double height;
  final String label;
  final Color color;

  DetectionResult({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.label,
    required this.color,
  });
}
