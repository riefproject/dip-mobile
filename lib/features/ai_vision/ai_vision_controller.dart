import 'dart:async';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'models.dart';

enum AiVisionMode { human, pothole }

/// Dapur pacunya mode live camera AI (dummy saat ini).
/// Dia yang ngontrol frame input kamera, jalanin model (pura-puranya),
/// lalu *nge-push* list kotak (bounding box) `detections` buat dirender oleh Painter.
class AiVisionController extends ChangeNotifier with WidgetsBindingObserver {
  AiVisionController(this.mode);

  final AiVisionMode mode;

  CameraController? cameraController;
  List<CameraDescription>? cameras;
  List<DetectionResult> detections = [];
  Timer? _detectionTimer;
  final Random _random = Random();

  bool get isInitialized => cameraController?.value.isInitialized ?? false;

  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    cameras = await availableCameras();
    if (cameras!.isEmpty) return;

    cameraController = CameraController(
      cameras![0],
      ResolutionPreset.medium,
      enableAudio: false,
    );

    await cameraController!.initialize();
    notifyListeners();

    _startMockDetection();
  }

  void _startMockDetection() {
    _detectionTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      _generateMockDetection();
    });
    _generateMockDetection();
  }

  void _generateMockDetection() {
    if (mode == AiVisionMode.human) {
      detections = [
        DetectionResult(
          x: 0.2 + _random.nextDouble() * 0.4,
          y: 0.2 + _random.nextDouble() * 0.4,
          width: 0.2 + _random.nextDouble() * 0.2,
          height: 0.4 + _random.nextDouble() * 0.3,
          label: 'Human ${(_random.nextDouble() * 100).toStringAsFixed(0)}%',
          color: Colors.blue,
        ),
      ];
    } else {
      bool isPothole = _random.nextBool();
      detections = [
        DetectionResult(
          x: 0.1 + _random.nextDouble() * 0.6,
          y: 0.6 + _random.nextDouble() * 0.2,
          width: 0.15 + _random.nextDouble() * 0.15,
          height: 0.1 + _random.nextDouble() * 0.1,
          label: isPothole ? '[D40] POTHOLE' : '[D00] CRACK',
          color: isPothole ? Colors.red : Colors.yellow,
        ),
      ];
    }
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (cameraController == null || !cameraController!.value.isInitialized) {
      return;
    }

    if (state == AppLifecycleState.inactive) {
      cameraController?.dispose();
    } else if (state == AppLifecycleState.resumed) {
      init();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _detectionTimer?.cancel();
    cameraController?.dispose();
    super.dispose();
  }
}
