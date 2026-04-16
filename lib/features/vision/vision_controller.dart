import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import 'opencv_models.dart';
import 'opencv_service.dart';
import 'services/vision_camera_service.dart';
import 'services/vision_history_manager.dart';
import 'services/vision_image_io_service.dart';

/// Class ini ibarat inti untuk modul Vision utama aplikasi kita.
/// Di sini kita nyimpen state, ngatur kamera, komunikasi ke OpenCV (buat filter gambar),
/// dan nyimpen history editan. Pake ChangeNotifier biar UI (view) bisa dengar kalau ada update.
class VisionController extends ChangeNotifier with WidgetsBindingObserver {
  VisionController({
    OpenCvService? openCvService,
    VisionCameraService? cameraService,
    VisionImageIoService? imageIoService,
    VisionHistoryManager? historyManager,
  }) : _openCvService = openCvService ?? OpenCvService(),
       _cameraService = cameraService ?? VisionCameraService(),
       _imageIoService = imageIoService ?? VisionImageIoService(),
       _historyManager = historyManager ?? VisionHistoryManager() {
    WidgetsBinding.instance.addObserver(this);
  }

  final OpenCvService _openCvService;
  final VisionCameraService _cameraService;
  final VisionImageIoService _imageIoService;
  final VisionHistoryManager _historyManager;

  CameraController? controller;
  List<CameraDescription> cameras = [];
  int activeCameraIndex = 0;

  bool isInitialized = false;
  bool isInitializing = false;
  bool isProcessing = false;
  bool hasPermission = false;

  String? errorMessage;
  Uint8List? sourceImageBytes;
  Uint8List? referenceImageBytes;
  ProcessingReport? report;
  double arithmeticValue = 50.0;
  List<ProcessingHistoryEntry> get history => _historyManager.entries;

  // UI state for caching
  bool viewingRaw = true;
  String selectedPreviewSectionTitle = '';
  String activeGroup = '';
  bool isCameraMode = true;

  bool get isFlashlightOn => controller?.value.flashMode == FlashMode.torch;
  bool get canSwitchCamera => cameras.length > 1;
  bool get hasSourceImage => sourceImageBytes != null;
  bool get hasReferenceImage => referenceImageBytes != null;

  void setArithmeticValue(double value) {
    arithmeticValue = value.clamp(0.0, 255.0).toDouble();
    notifyListeners();
  }

  void setViewUIState({
    bool? viewingRaw,
    String? selectedPreviewSectionTitle,
    String? activeGroup,
    bool? isCameraMode,
  }) {
    if (viewingRaw != null) this.viewingRaw = viewingRaw;
    if (selectedPreviewSectionTitle != null) {
      this.selectedPreviewSectionTitle = selectedPreviewSectionTitle;
    }
    if (activeGroup != null) this.activeGroup = activeGroup;
    if (isCameraMode != null) this.isCameraMode = isCameraMode;
    notifyListeners();
  }

  void undo() {
    final entry = _historyManager.undo();
    if (entry != null) {
      _restoreStateFromHistory(entry);
    }
  }

  void redo() {
    final entry = _historyManager.redo();
    if (entry != null) {
      _restoreStateFromHistory(entry);
    }
  }

  void _restoreStateFromHistory(ProcessingHistoryEntry entry) {
    sourceImageBytes = entry.fullImageBytes;
    report = entry.report;
    notifyListeners();
  }

  Future<void> initialize() async {
    if (isInitializing) {
      return;
    }

    isInitializing = true;
    errorMessage = null;
    notifyListeners();

    final granted = await _ensureCameraPermission();
    if (!granted) {
      isInitialized = false;
      isInitializing = false;
      notifyListeners();
      return;
    }

    await _initializeCamera();

    isInitializing = false;
    notifyListeners();
  }

  Future<bool> _ensureCameraPermission() async {
    final status = await _cameraService.requestPermission();
    hasPermission = status.isGranted;

    if (status.isPermanentlyDenied) {
      errorMessage =
          'No Camera Access. Izin kamera ditolak permanen, buka Settings untuk mengaktifkannya lagi.';
      return false;
    }

    if (!status.isGranted) {
      errorMessage =
          'No Camera Access. Aplikasi membutuhkan izin kamera untuk capture dan pemrosesan OpenCV.';
      return false;
    }

    return true;
  }

  Future<void> _initializeCamera() async {
    try {
      await _disposeCamera();

      final session = await _cameraService.initializeCamera(
        preferredCameraIndex: activeCameraIndex,
      );
      controller = session.controller;
      cameras = session.cameras;
      activeCameraIndex = session.activeCameraIndex;
      isInitialized = true;
      hasPermission = true;
      errorMessage = null;
    } catch (e) {
      isInitialized = false;
      errorMessage = 'Gagal menginisialisasi kamera: $e';
    }
  }

  Future<void> switchCamera() async {
    if (cameras.length < 2 || isInitializing) {
      return;
    }

    activeCameraIndex = (activeCameraIndex + 1) % cameras.length;
    await initialize();
  }

  Future<XFile?> takePhoto() async {
    try {
      return await _cameraService.takePhoto(controller);
    } catch (e) {
      errorMessage = 'Gagal mengambil gambar: $e';
      notifyListeners();
      return null;
    }
  }

  Future<void> captureImage({required ImageTarget target}) async {
    final image = await takePhoto();
    if (image == null) {
      return;
    }

    final bytes = await _imageIoService.readFileBytes(image);
    _assignImageBytes(target, bytes);
  }

  Future<void> pickImageFromGallery({required ImageTarget target}) async {
    try {
      final image = await _imageIoService.pickImageFromGallery();
      if (image == null) {
        return;
      }

      final bytes = await _imageIoService.readFileBytes(image);
      _assignImageBytes(target, bytes);
      errorMessage = null;
      notifyListeners();
    } catch (e) {
      errorMessage = 'Gagal memilih gambar dari galeri: $e';
      notifyListeners();
    }
  }

  void _assignImageBytes(ImageTarget target, Uint8List bytes) {
    if (target == ImageTarget.original) {
      sourceImageBytes = bytes;
    } else {
      referenceImageBytes = bytes;
    }

    report = null;
    errorMessage = null;
    notifyListeners();
  }

  Future<void> captureSource() async {
    await captureImage(target: ImageTarget.original);
  }

  Future<void> captureReference() async {
    await captureImage(target: ImageTarget.reference);
  }

  Future<void> pickSourceFromGallery() async {
    await pickImageFromGallery(target: ImageTarget.original);
  }

  Future<void> pickReferenceFromGallery() async {
    await pickImageFromGallery(target: ImageTarget.reference);
  }

  Future<void> toggleFlashlight() async {
    try {
      await _cameraService.toggleFlash(controller);
      notifyListeners();
    } catch (e) {
      errorMessage = 'Gagal mengubah mode flash: $e';
      notifyListeners();
    }
  }

  Future<void> processImages() async {
    if (sourceImageBytes == null) {
      errorMessage = 'Ambil gambar utama terlebih dahulu.';
      notifyListeners();
      return;
    }

    isProcessing = true;
    errorMessage = null;
    notifyListeners();

    try {
      final cascadePath = await _imageIoService.ensureCascadeFile();
      report = await _openCvService.buildReport(
        sourceBytes: sourceImageBytes!,
        referenceBytes: referenceImageBytes,
        faceCascadePath: cascadePath,
        arithmeticValue: arithmeticValue,
      );

      _historyManager.add(
        ProcessingHistoryEntry(
          createdAt: DateTime.now(),
          thumbnailBytes: sourceImageBytes!,
          fullImageBytes: sourceImageBytes!,
          report: report!,
          title: 'Sesi PCD ${history.length + 1}',
          totalSections: report?.sections.length ?? 0,
        ),
      );
    } catch (e) {
      errorMessage = 'Pemrosesan OpenCV gagal: $e';
    } finally {
      isProcessing = false;
      notifyListeners();
    }
  }

  void clearCaptures() {
    sourceImageBytes = null;
    referenceImageBytes = null;
    report = null;
    errorMessage = null;
    notifyListeners();
  }

  void clearHistory() {
    _historyManager.clear();
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _disposeCamera();
      notifyListeners();
      return;
    }

    if (state == AppLifecycleState.resumed && hasPermission) {
      initialize();
    }
  }

  Future<void> _disposeCamera() async {
    final existingController = controller;
    controller = null;
    isInitialized = false;

    await _cameraService.disposeCamera(existingController);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeCamera();
    super.dispose();
  }
}
