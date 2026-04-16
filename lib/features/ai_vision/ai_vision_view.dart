import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../camera/unified_camera_view.dart';
import '../camera/camera_overlay_processor.dart';
import 'ai_vision_controller.dart';

class AiVisionView extends StatefulWidget {
  const AiVisionView({super.key, required this.mode});

  final AiVisionMode mode;

  @override
  State<AiVisionView> createState() => _AiVisionViewState();
}

class _AiVisionViewState extends State<AiVisionView> {
  late final AiVisionController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AiVisionController(widget.mode);
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          widget.mode == AiVisionMode.human
              ? 'Human Detection'
              : 'Cari Jalan Berlubang',
        ),
        centerTitle: true,
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          if (!_controller.isInitialized) {
            return const Center(child: CircularProgressIndicator());
          }

          final cameraProvider = _controller.cameraController!;

          return UnifiedCameraView(
            controller: cameraProvider,
            detections: _controller.detections,
            onCapture: () async {
              try {
                final file = await cameraProvider.takePicture();
                final bytes = await file.readAsBytes();
                final finalBytes = await CameraOverlayProcessor.burnOverlay(
                  bytes,
                  _controller.detections,
                );

                // Show captured image
                if (!context.mounted) return;
                showDialog(
                  context: context,
                  builder: (ctx) => Dialog(
                    child: Stack(
                      children: [
                        Image.memory(finalBytes),
                        Positioned(
                          right: 8,
                          top: 8,
                          child: IconButton(
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              } catch (e) {
                debugPrint('Capture error: $e');
              }
            },
            onFlashToggle: () async {
              if (cameraProvider.value.flashMode == FlashMode.off) {
                await cameraProvider.setFlashMode(FlashMode.torch);
              } else {
                await cameraProvider.setFlashMode(FlashMode.off);
              }
              setState(() {});
            },
            isFlashOn:
                cameraProvider.value.flashMode == FlashMode.torch ||
                cameraProvider.value.flashMode == FlashMode.always,
            onSwitchCamera: () async {
              if (_controller.cameras != null &&
                  _controller.cameras!.length > 1) {
                final currentLens = cameraProvider.description.lensDirection;
                final newCam = _controller.cameras!.firstWhere(
                  (c) => c.lensDirection != currentLens,
                  orElse: () => _controller.cameras!.first,
                );
                await cameraProvider.dispose();
                _controller.cameraController = CameraController(
                  newCam,
                  ResolutionPreset.medium,
                  enableAudio: false,
                );
                await _controller.cameraController!.initialize();
                setState(() {});
              }
            },
            canSwitchCamera:
                _controller.cameras != null && _controller.cameras!.length > 1,
            onBackPressed: () => Navigator.pop(context),
          );
        },
      ),
    );
  }
}
