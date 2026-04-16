import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';

class VisionCameraSession {
  const VisionCameraSession({
    required this.controller,
    required this.cameras,
    required this.activeCameraIndex,
  });

  final CameraController controller;
  final List<CameraDescription> cameras;
  final int activeCameraIndex;
}

class VisionCameraService {
  Future<PermissionStatus> requestPermission() {
    return Permission.camera.request();
  }

  Future<VisionCameraSession> initializeCamera({
    required int preferredCameraIndex,
  }) async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      throw StateError('Tidak ada kamera yang terdeteksi di perangkat.');
    }

    var activeCameraIndex = preferredCameraIndex;
    if (activeCameraIndex == 0) {
      final backIndex = cameras.indexWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
      );
      if (backIndex != -1) {
        activeCameraIndex = backIndex;
      }
    }

    if (activeCameraIndex >= cameras.length) {
      activeCameraIndex = 0;
    }

    final controller = CameraController(
      cameras[activeCameraIndex],
      ResolutionPreset.medium,
      enableAudio: false,
    );

    await controller.initialize();

    return VisionCameraSession(
      controller: controller,
      cameras: cameras,
      activeCameraIndex: activeCameraIndex,
    );
  }

  Future<XFile?> takePhoto(CameraController? controller) async {
    if (controller == null || !controller.value.isInitialized) {
      return null;
    }
    return controller.takePicture();
  }

  Future<void> toggleFlash(CameraController? controller) async {
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final currentMode = controller.value.flashMode;
    final nextMode = currentMode == FlashMode.torch
        ? FlashMode.off
        : FlashMode.torch;
    await controller.setFlashMode(nextMode);
  }

  Future<void> disposeCamera(CameraController? controller) async {
    if (controller != null) {
      await controller.dispose();
    }
  }
}
