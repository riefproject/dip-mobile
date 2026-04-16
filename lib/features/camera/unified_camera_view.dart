import 'dart:async';
import 'dart:ui' as ui;
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../ai_vision/detection_painter.dart';
import '../ai_vision/models.dart';

/// Widget serbaguna (Unified) buat nampilin *Live Camera*.
/// Bisa dipakai modul AI (AI Vision) buat ngerender *bounding boxes* di atas frame,
/// atau dipake sama modul Basic PCD (VisionView) buat milihin filter (Shader) sambil foto.
class UnifiedCameraView extends StatefulWidget {
  final CameraController controller;
  final List<DetectionResult> detections;
  final VoidCallback onCapture;
  final VoidCallback onFlashToggle;
  final VoidCallback onSwitchCamera;
  final VoidCallback onBackPressed;
  final bool isFlashOn;
  final bool canSwitchCamera;
  final ValueChanged<String>? onEffectSelected;
  final String? selectedEffect;
  final List<String>? availableFilters;
  final double filterIntensity;
  final ValueChanged<double>? onIntensityChanged;

  const UnifiedCameraView({
    super.key,
    required this.controller,
    required this.detections,
    required this.onCapture,
    required this.onFlashToggle,
    required this.onSwitchCamera,
    required this.onBackPressed,
    this.isFlashOn = false,
    this.canSwitchCamera = true,
    this.onEffectSelected,
    this.selectedEffect,
    this.availableFilters,
    this.filterIntensity = 0.5,
    this.onIntensityChanged,
  });

  @override
  State<UnifiedCameraView> createState() => _UnifiedCameraViewState();
}

class _UnifiedCameraViewState extends State<UnifiedCameraView> {
  double _minZoom = 1.0;
  double _maxZoom = 1.0;
  double _currentZoom = 1.0;
  double _baseZoom = 1.0;

  bool _showZoomIndicator = false;
  Timer? _zoomTimer;
  bool _showFilters = false;

  void _toggleFilters() {
    setState(() {
      _showFilters = !_showFilters;
    });
  }

  List<String> get _activeFilters =>
      widget.availableFilters ?? ['Original', 'Grayscale', 'Sharpen', 'Blur'];

  @override
  void initState() {
    super.initState();
    _initZoom();
  }

  @override
  void didUpdateWidget(covariant UnifiedCameraView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _initZoom();
    }
  }

  Future<void> _initZoom() async {
    if (!widget.controller.value.isInitialized) return;
    try {
      _minZoom = await widget.controller.getMinZoomLevel();
      _maxZoom = await widget.controller.getMaxZoomLevel();
    } catch (e) {
      debugPrint('Error getting zoom levels: $e');
    }
  }

  void _handleScaleStart(ScaleStartDetails details) {
    _baseZoom = _currentZoom;
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) async {
    if (!widget.controller.value.isInitialized) return;
    double targetZoom = _baseZoom * details.scale;
    targetZoom = targetZoom.clamp(_minZoom, _maxZoom);
    if (_currentZoom != targetZoom) {
      if (mounted) {
        setState(() {
          _currentZoom = targetZoom;
          _showZoomIndicator = true;
        });
      }

      _zoomTimer?.cancel();
      _zoomTimer = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) {
          setState(() {
            _showZoomIndicator = false;
          });
        }
      });

      try {
        await widget.controller.setZoomLevel(_currentZoom);
      } catch (e) {
        debugPrint('Error setting zoom: $e');
      }
    }
  }

  bool _needsSlider(String? effect) {
    if (effect == null) return false;
    final l = effect.toLowerCase();
    return l.contains('blur') ||
        l.contains('brightness') ||
        l.contains('add') ||
        l.contains('grayscale') ||
        l.contains('sharpen') ||
        l.contains('sepia') ||
        l.contains('invert');
  }

  Widget _applyFilter(
    Widget child, {
    String? effectName,
    double? intensityAmount,
  }) {
    final selected = effectName ?? widget.selectedEffect;
    if (selected == null ||
        selected.toLowerCase() == 'original' ||
        selected.toLowerCase() == 'none') {
      return child;
    }

    final effect = selected.toLowerCase();
    final double intensity = intensityAmount ?? widget.filterIntensity;

    if (effect.contains('grayscale')) {
      final double i = intensity; // 0.0 to 1.0 mix
      const double r = 0.2126;
      const double g = 0.7152;
      const double b = 0.0722;
      return ColorFiltered(
        colorFilter: ui.ColorFilter.matrix(<double>[
          (1 - i) + i * r,
          i * g,
          i * b,
          0,
          0,
          i * r,
          (1 - i) + i * g,
          i * b,
          0,
          0,
          i * r,
          i * g,
          (1 - i) + i * b,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: child,
      );
    }

    if (effect.contains('sepia')) {
      final double i = intensity;
      return ColorFiltered(
        colorFilter: ui.ColorFilter.matrix(<double>[
          (1 - i) + i * 0.393,
          i * 0.769,
          i * 0.189,
          0,
          0,
          i * 0.349,
          (1 - i) + i * 0.686,
          i * 0.168,
          0,
          0,
          i * 0.272,
          i * 0.534,
          (1 - i) + i * 0.131,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: child,
      );
    }

    if (effect.contains('invert')) {
      final double i = intensity;
      return ColorFiltered(
        colorFilter: ui.ColorFilter.matrix(<double>[
          1 - (2 * i),
          0,
          0,
          0,
          255 * i,
          0,
          1 - (2 * i),
          0,
          0,
          255 * i,
          0,
          0,
          1 - (2 * i),
          0,
          255 * i,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: child,
      );
    }

    if (effect.contains('brightness')) {
      // 0.5 is neutral. <0.5 darker, >0.5 brighter.
      final double offset = (intensity - 0.5) * 500;
      return ColorFiltered(
        colorFilter: ui.ColorFilter.matrix(<double>[
          1,
          0,
          0,
          0,
          offset,
          0,
          1,
          0,
          0,
          offset,
          0,
          0,
          1,
          0,
          offset,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: child,
      );
    }

    if (effect.contains('blur')) {
      return ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: intensity * 10,
          sigmaY: intensity * 10,
        ),
        child: child,
      );
    }

    if (effect.contains('sharpen')) {
      // Approximate sharpen using contrast boost based on intensity
      // Intensity 0.0 -> no contrast, 1.0 -> high contrast
      final double c = 1.0 + (intensity * 2.0);
      final double t = (1.0 - c) / 2.0 * 255.0;
      return ColorFiltered(
        colorFilter: ui.ColorFilter.matrix(<double>[
          c,
          0,
          0,
          0,
          t,
          0,
          c,
          0,
          0,
          t,
          0,
          0,
          c,
          0,
          t,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: child,
      );
    }

    if (effect.contains('add')) {
      // Add implies some form of tint or warmth
      return ColorFiltered(
        colorFilter: ui.ColorFilter.matrix(<double>[
          1 + (0.5 * intensity),
          0,
          0,
          0,
          0,
          0,
          1 + (0.2 * intensity),
          0,
          0,
          0,
          0,
          0,
          1 - (0.3 * intensity),
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: child,
      );
    }

    return child;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Row 1: Top Controls
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back,
                      color: Colors.white,
                      size: 28,
                    ),
                    onPressed: widget.onBackPressed,
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          _showFilters
                              ? Icons.color_lens
                              : Icons.color_lens_outlined,
                          color: _showFilters ? Colors.blue : Colors.white,
                          size: 28,
                        ),
                        onPressed: _toggleFilters,
                      ),
                      IconButton(
                        icon: Icon(
                          widget.isFlashOn ? Icons.flash_on : Icons.flash_off,
                          color: Colors.white,
                          size: 28,
                        ),
                        onPressed: widget.onFlashToggle,
                      ),
                      if (widget.canSwitchCamera)
                        IconButton(
                          icon: const Icon(
                            Icons.cameraswitch,
                            color: Colors.white,
                            size: 28,
                          ),
                          onPressed: widget.onSwitchCamera,
                        ),
                    ],
                  ),
                ],
              ),
            ),

            // Row 2: Camera Preview
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: GestureDetector(
                  onScaleStart: _handleScaleStart,
                  onScaleUpdate: _handleScaleUpdate,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: Colors.white.withAlpha(20)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        Center(
                          child: AspectRatio(
                            aspectRatio:
                                1 / widget.controller.value.aspectRatio,
                            child: ClipRect(
                              child: _applyFilter(
                                CameraPreview(widget.controller),
                              ),
                            ),
                          ),
                        ),
                        if (widget.detections.isNotEmpty)
                          Positioned.fill(
                            child: Center(
                              child: AspectRatio(
                                aspectRatio:
                                    1 / widget.controller.value.aspectRatio,
                                child: ClipRect(
                                  child: CustomPaint(
                                    painter: DetectionOverlayPainter(
                                      detections: widget.detections,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (_showZoomIndicator)
                          Center(
                            child: AnimatedOpacity(
                              opacity: _showZoomIndicator ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 300),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16.0,
                                  vertical: 8.0,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${_currentZoom.toStringAsFixed(1)}x',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (_showFilters && widget.onEffectSelected != null)
                          Positioned(
                            bottom: 16,
                            left: 0,
                            right: 0,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_needsSlider(widget.selectedEffect) &&
                                    widget.onIntensityChanged != null)
                                  Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 32,
                                      vertical: 8,
                                    ),
                                    decoration: const BoxDecoration(
                                      color: Colors.transparent,
                                    ),
                                    child: Slider(
                                      value: widget.filterIntensity,
                                      min: 0.0,
                                      max: 1.0,
                                      activeColor: Colors.white,
                                      inactiveColor: Colors.white30,
                                      onChanged: widget.onIntensityChanged,
                                    ),
                                  ),
                                SizedBox(
                                  height: 80,
                                  child: ListView.builder(
                                    scrollDirection: Axis.horizontal,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16.0,
                                    ),
                                    itemCount: _activeFilters.length,
                                    itemBuilder: (context, index) {
                                      final value = _activeFilters[index];
                                      final isSelected =
                                          widget.selectedEffect == value;
                                      final isNone =
                                          value.toLowerCase() == 'original' ||
                                          value.toLowerCase() == 'none';

                                      return GestureDetector(
                                        onTap: () =>
                                            widget.onEffectSelected!(value),
                                        child: Container(
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 8.0,
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Container(
                                                width: 50,
                                                height: 50,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: isSelected
                                                      ? Colors.white
                                                      : Colors.black54,
                                                  border: Border.all(
                                                    color: isSelected
                                                        ? Colors.blue
                                                        : Colors.white24,
                                                    width: 2,
                                                  ),
                                                ),
                                                clipBehavior: Clip.antiAlias,
                                                child: Stack(
                                                  children: [
                                                    Positioned.fill(
                                                      child: FittedBox(
                                                        fit: BoxFit.cover,
                                                        child: SizedBox(
                                                          width: 100,
                                                          height:
                                                              100 *
                                                              widget
                                                                  .controller
                                                                  .value
                                                                  .aspectRatio,
                                                          child: _applyFilter(
                                                            CameraPreview(
                                                              widget.controller,
                                                            ),
                                                            effectName: value,
                                                            intensityAmount:
                                                                0.5,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    if (isNone)
                                                      Center(
                                                        child: Icon(
                                                          Icons.block,
                                                          color: Colors.white,
                                                          size: 24,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                value,
                                                style: TextStyle(
                                                  color: isSelected
                                                      ? Colors.white
                                                      : Colors.white70,
                                                  fontSize: 12,
                                                  fontWeight: isSelected
                                                      ? FontWeight.bold
                                                      : FontWeight.normal,
                                                  shadows: const [
                                                    Shadow(
                                                      offset: Offset(0, 1),
                                                      blurRadius: 2,
                                                      color: Colors.black,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Row 3: Capture Button
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24.0),
              child: GestureDetector(
                onTap: widget.onCapture,
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                  ),
                  child: Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
