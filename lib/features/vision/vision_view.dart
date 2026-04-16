import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../camera/unified_camera_view.dart';
import 'opencv_models.dart';
import 'vision_controller.dart';

/// Screen utama buat modul Vision (Edit gambar, manipulasi pixel, dsb).
/// Di sini ada logika layout yang responsif:
/// - Kalau belum ada gambar, muncul layarnya `_buildEmptyChooser`
/// - Kalau lagi buka kamera, masuk `_buildCameraMode`
/// - Kalau udah ada gambar, masuk editor yang isinya `_buildResultPreview` & slider.
class VisionView extends StatefulWidget {
  const VisionView({super.key, required this.controller});

  final VisionController controller;

  @override
  State<VisionView> createState() => _VisionViewState();
}

class _VisionViewState extends State<VisionView>
    with SingleTickerProviderStateMixin {
  static const _groups = <_ProcessingGroup>[
    _ProcessingGroup(
      label: 'RGB',
      icon: Icons.palette_outlined,
      keywords: ['RGB'],
      emptyState: 'Preview channel RGB akan muncul di sini.',
    ),
    _ProcessingGroup(
      label: 'Aritmatika',
      icon: Icons.functions_outlined,
      keywords: ['Add', 'Subtract', 'Max', 'Min', 'Inverse', 'Logic'],
      emptyState: 'Operasi penambahan, pengurangan, logika, dan invers.',
    ),
    _ProcessingGroup(
      label: 'Histogram',
      icon: Icons.bar_chart_outlined,
      keywords: ['Grayscale', 'Histogram', 'Equalization', 'Statistik'],
      emptyState: 'Grayscale, histogram, equalization, dan statistik citra.',
    ),
    _ProcessingGroup(
      label: 'Filter',
      icon: Icons.blur_linear,
      keywords: [
        'Convolution',
        'Padding',
        'Low Pass',
        'High Pass',
        'Band Pass',
      ],
      emptyState: 'Kernel dan filter dasar pengolahan citra.',
    ),
    _ProcessingGroup(
      label: 'Transformasi',
      icon: Icons.auto_graph_outlined,
      keywords: ['Fourier', 'Periodic Noise'],
      emptyState: 'Transformasi domain frekuensi dan reduksi noise.',
    ),
    _ProcessingGroup(
      label: 'Deteksi',
      icon: Icons.face_outlined,
      keywords: ['Face Detection', 'Salt', 'Denoise', 'Sharpening'],
      emptyState: 'Deteksi wajah dan operasi restorasi sederhana.',
    ),
  ];

  ImageTarget _inputTarget = ImageTarget.original;
  bool _isCompareHeld = false;
  double _menuHeight = 350.0;

  String _selectedCameraEffect = 'Original';
  double _cameraEffectIntensity = 0.5;

  _ProcessingGroup? get _activeGroup {
    final name = _visionController.activeGroup;
    if (name.isEmpty) return null;
    return _groups.firstWhere(
      (g) => g.label == name,
      orElse: () => _groups.first,
    );
  }

  bool get _isCameraMode => _visionController.isCameraMode;
  bool get _viewingRaw => _visionController.viewingRaw;

  String? get _selectedPreviewSectionTitle =>
      _visionController.selectedPreviewSectionTitle.isEmpty
      ? null
      : _visionController.selectedPreviewSectionTitle;

  VisionController get _visionController => widget.controller;

  @override
  void initState() {
    super.initState();
    _visionController.initialize();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: Theme.of(context).textTheme.apply(fontSizeFactor: 0.85),
      ),
      child: ListenableBuilder(
        listenable: _visionController,
        builder: (context, _) {
          if (_isCameraMode) {
            return _buildCameraMode(context);
          }

          if (!_visionController.hasSourceImage) {
            return _buildEmptyChooser(context);
          }

          return LayoutBuilder(
            builder: (context, constraints) {
              final isCompact =
                  constraints.maxWidth < 760 || constraints.maxHeight < 820;
              final report = _visionController.report;
              final previewSection = _resolvePreviewSection(report);
              final previewBytes = previewSection == null
                  ? (_inputTarget == ImageTarget.reference
                        ? _visionController.referenceImageBytes
                        : _visionController.sourceImageBytes)
                  : previewSection.hasImage
                  ? (_isCompareHeld
                        ? _visionController.sourceImageBytes
                        : previewSection.imageBytes ??
                              _visionController.sourceImageBytes)
                  : null;

              return PopScope(
                canPop: false,
                onPopInvokedWithResult: (didPop, dynamic result) async {
                  if (didPop) return;
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: const Color(0xFF16161A),
                      title: const Text(
                        'Keluar dari Editor?',
                        style: TextStyle(color: Colors.white),
                      ),
                      content: const Text(
                        'Gambar saat ini akan hilang jika Anda belum menyimpannya. Yakin ingin keluar?',
                        style: TextStyle(color: Colors.white70),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text(
                            'Batal',
                            style: TextStyle(color: Colors.white54),
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                          ),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Keluar'),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true && context.mounted) {
                    Navigator.pop(context);
                  }
                },
                child: Scaffold(
                  backgroundColor: Colors.transparent,
                  body: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFF050608),
                          Color(0xFF090B10),
                          Color(0xFF111827),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                    child: Stack(
                      children: [
                        const IgnorePointer(child: _EditorBackdrop()),
                        SafeArea(
                          bottom: false,
                          child: Column(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    14,
                                    16,
                                    12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _buildTopEditorBar(
                                        context,
                                        canCompare:
                                            _visionController
                                                    .sourceImageBytes !=
                                                null &&
                                            previewSection?.hasImage == true,
                                        previewBytes: previewBytes,
                                      ),
                                      const SizedBox(height: 12),
                                      Expanded(
                                        child: _buildResultPreview(
                                          context,
                                          isCompact: isCompact,
                                          previewBytes: previewBytes,
                                          previewSection: previewSection,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              _buildDynamicBottomPanel(context),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyChooser(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF050608), Color(0xFF090B10), Color(0xFF111827)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          children: [
            const IgnorePointer(child: _EditorBackdrop()),
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 420),
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10151B),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: Colors.white.withAlpha(20)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.image_search_outlined,
                          size: 44,
                          color: Colors.white70,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Masukkan Gambar',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pilih salah satu sumber untuk memulai.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: Colors.white70, height: 1.45),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _openCamera,
                                icon: const Icon(Icons.camera_alt_outlined),
                                label: const Text('Buka Kamera'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickSourceFromGallery,
                                icon: const Icon(Icons.photo_library_outlined),
                                label: const Text('Buka Galeri'),
                              ),
                            ),
                          ],
                        ),
                        if (_visionController.errorMessage != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            _visionController.errorMessage!,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                          ),
                        ],
                      ],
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

  Widget _buildCameraMode(BuildContext context) {
    if (_visionController.isInitializing) {
      return const DecoratedBox(
        decoration: BoxDecoration(color: Colors.black),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final cameraController = _visionController.controller;
    if (cameraController == null || !cameraController.value.isInitialized) {
      return const DecoratedBox(
        decoration: BoxDecoration(color: Colors.black),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.no_photography_outlined,
                size: 42,
                color: Colors.white70,
              ),
              SizedBox(height: 10),
              Text('Kamera belum siap', style: TextStyle(color: Colors.white)),
            ],
          ),
        ),
      );
    }

    return UnifiedCameraView(
      controller: cameraController,
      detections: const [],
      onCapture: _captureCurrentTarget,
      onFlashToggle: _visionController.toggleFlashlight,
      onSwitchCamera: _visionController.switchCamera,
      onBackPressed: () =>
          _visionController.setViewUIState(isCameraMode: false),
      isFlashOn: _visionController.isFlashlightOn,
      canSwitchCamera: _visionController.canSwitchCamera,
      availableFilters: const [
        'Original',
        'Grayscale',
        'Sepia',
        'Invert',
        'Sharpen',
        'Blur',
        'Brightness',
        'Add',
      ],
      selectedEffect: _selectedCameraEffect,
      filterIntensity: _cameraEffectIntensity,
      onIntensityChanged: (val) {
        setState(() {
          _cameraEffectIntensity = val;
        });
      },
      onEffectSelected: (val) {
        setState(() {
          _selectedCameraEffect = val;
        });
      },
    );
  }

  Widget _buildTopEditorBar(
    BuildContext context, {
    required bool canCompare,
    required Uint8List? previewBytes,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: const Color(0xFF16161A),
                  title: const Text(
                    'Keluar dari Editor?',
                    style: TextStyle(color: Colors.white),
                  ),
                  content: const Text(
                    'Gambar saat ini akan hilang jika Anda belum menyimpannya. Yakin ingin keluar?',
                    style: TextStyle(color: Colors.white70),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text(
                        'Batal',
                        style: TextStyle(color: Colors.white54),
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                      ),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Keluar'),
                    ),
                  ],
                ),
              );
              if (confirm == true && context.mounted) {
                Navigator.pop(context);
              }
            },
            icon: const Icon(Icons.arrow_back, color: Colors.white, size: 26),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true, // Align children to the right
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () => _visionController.undo(),
                    icon: const Icon(
                      Icons.undo_rounded,
                      color: Colors.white70,
                      size: 24,
                    ),
                    tooltip: 'Undo',
                  ),
                  IconButton(
                    onPressed: () => _visionController.redo(),
                    icon: const Icon(
                      Icons.redo_rounded,
                      color: Colors.white70,
                      size: 24,
                    ),
                    tooltip: 'Redo',
                  ),
                  const SizedBox(width: 4),
                  _buildTargetToggle(context),
                  const SizedBox(width: 4),
                  // Compare button logic mapped to layout icon
                  Listener(
                    onPointerDown: canCompare
                        ? (_) => setState(() => _isCompareHeld = true)
                        : null,
                    onPointerUp: canCompare
                        ? (_) => setState(() => _isCompareHeld = false)
                        : null,
                    onPointerCancel: canCompare
                        ? (_) => setState(() => _isCompareHeld = false)
                        : null,
                    child: IconButton(
                      onPressed: null,
                      icon: Icon(
                        Icons.view_array_outlined,
                        color: canCompare
                            ? (_isCompareHeld
                                  ? const Color(0xFF14B8A6)
                                  : Colors.white)
                            : Colors.white30,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: previewBytes == null
                        ? null
                        : () async {
                            try {
                              // Menggunakan download direktori publik untuk kemudahan akses
                              Directory? dir;
                              if (Platform.isAndroid) {
                                dir = Directory('/storage/emulated/0/Download');
                                if (!await dir.exists()) {
                                  dir = await getExternalStorageDirectory();
                                }
                              } else {
                                dir = await getApplicationDocumentsDirectory();
                              }

                              final file = File(
                                '${dir!.path}/PCD_${DateTime.now().millisecondsSinceEpoch}.png',
                              );
                              await file.writeAsBytes(previewBytes);

                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Tersimpan di ${file.path}'),
                                    backgroundColor: const Color(0xFF14B8A6),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Gagal menyimpan: $e'),
                                    backgroundColor: Colors.redAccent,
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            }
                          },
                    tooltip: 'Unduh Gambar',
                    icon: Icon(
                      Icons.download_rounded,
                      color: previewBytes != null
                          ? const Color(0xFFC4B5FD)
                          : Colors.white30,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTargetToggle(BuildContext context) {
    final theme = Theme.of(context);
    final isOriginal = _inputTarget == ImageTarget.original;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF111318).withAlpha(244),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withAlpha(20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildTogglePill(
            context,
            label: 'ORI',
            active: isOriginal,
            onTap: () {
              setState(() {
                _inputTarget = ImageTarget.original;
              });
              _visionController.setViewUIState(
                selectedPreviewSectionTitle: '',
                viewingRaw: true,
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '|',
              style: theme.textTheme.labelLarge?.copyWith(
                color: Colors.white54,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _buildTogglePill(
            context,
            label: 'REF',
            active: !isOriginal,
            onTap: () {
              setState(() {
                _inputTarget = ImageTarget.reference;
              });
              _visionController.setViewUIState(
                selectedPreviewSectionTitle: '',
                viewingRaw: true,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTogglePill(
    BuildContext context, {
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: active
                ? const Color(0xFF12383B)
                : const Color(0xFF111318).withAlpha(89),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active
                  ? const Color(0xFF14B8A6).withAlpha(191)
                  : Colors.white.withAlpha(10),
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: active ? const Color(0xFFCCFBF1) : Colors.white70,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultPreview(
    BuildContext context, {
    required bool isCompact,
    required Uint8List? previewBytes,
    required ProcessingSection? previewSection,
  }) {
    final previewHeight = _previewHeight(context, isCompact: isCompact);

    return Container(
      height: previewHeight,
      decoration: BoxDecoration(
        color: const Color(0xFF050608),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withAlpha(20)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0B0D12), Color(0xFF050608)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          if (previewBytes != null)
            Padding(
              padding: const EdgeInsets.all(10),
              child: Image.memory(
                previewBytes,
                fit: BoxFit.contain,
                width: double.infinity,
              ),
            )
          else if (previewSection?.text != null)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF10151B),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.white.withAlpha(20)),
                ),
                padding: const EdgeInsets.all(18),
                child: Center(
                  child:
                      previewSection!.title.contains('LOGIC / REF') ||
                          previewSection.title.contains('Task 2') ||
                          previewSection.text!.toLowerCase().contains(
                            'membutuhkan',
                          )
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 42,
                              color: Colors.white70,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              previewSection.text!,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: Colors.white70,
                                    height: 1.5,
                                  ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _inputTarget = ImageTarget.reference;
                                    });
                                    _openCamera();
                                  },
                                  icon: const Icon(Icons.camera_alt_outlined),
                                  label: const Text('Kamera REF'),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _inputTarget = ImageTarget.reference;
                                    });
                                    _pickSourceFromGallery();
                                  },
                                  icon: const Icon(
                                    Icons.photo_library_outlined,
                                  ),
                                  label: const Text('Galeri REF'),
                                ),
                              ],
                            ),
                          ],
                        )
                      : SelectableText(
                          previewSection.text!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: Colors.white70, height: 1.5),
                        ),
                ),
              ),
            )
          else
            _buildPreviewPlaceholder(context),
          Positioned(
            left: 12,
            top: 12,
            child: _buildStatusChip(
              context,
              icon: _isCompareHeld
                  ? Icons.image_outlined
                  : (previewSection?.hasImage == true
                        ? Icons.auto_awesome
                        : Icons.notes_outlined),
              label: _isCompareHeld ? 'ORI' : previewSection?.title ?? 'ORI',
              color: const Color(0xFFC4B5FD),
              isPulse: false,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewPlaceholder(BuildContext context) {
    final isRef = _inputTarget == ImageTarget.reference;
    final isMissing = isRef
        ? _visionController.referenceImageBytes == null
        : _visionController.sourceImageBytes == null;

    if (isMissing) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.add_photo_alternate_outlined,
                size: 42,
                color: Colors.white70,
              ),
              const SizedBox(height: 12),
              Text(
                'Gambar ${isRef ? 'Referensi (REF)' : 'Original (ORI)'} belum ada.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white70,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: _openCamera,
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(isRef ? 'Kamera REF' : 'Kamera ORI'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _pickSourceFromGallery,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(isRef ? 'Galeri REF' : 'Galeri ORI'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.image_search_outlined,
              size: 42,
              color: Colors.white70,
            ),
            const SizedBox(height: 8),
            Text(
              'Pilih hasil operasi untuk ditampilkan di sini.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.white70,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _previewHeight(BuildContext context, {required bool isCompact}) {
    final height = MediaQuery.sizeOf(context).height;
    if (height < 700) {
      return isCompact ? 300.0 : 340.0;
    }

    if (isCompact) {
      return 400.0;
    }

    return 500.0;
  }

  ProcessingSection? _resolvePreviewSection(ProcessingReport? report) {
    if (report == null || _viewingRaw) {
      return null;
    }

    if (_selectedPreviewSectionTitle != null) {
      for (final section in report.sections) {
        if (section.title == _selectedPreviewSectionTitle) {
          return section;
        }
      }
    }

    for (final section in report.sections) {
      if (section.hasImage) {
        return section;
      }
    }

    if (report.sections.isNotEmpty) {
      return report.sections.first;
    }

    return null;
  }

  Future<void> _openCamera() async {
    setState(() {
      _isCompareHeld = false;
    });
    _visionController.setViewUIState(isCameraMode: true);

    await _visionController.initialize();

    if (!mounted) {
      return;
    }

    if (!_visionController.isInitialized) {
      _visionController.setViewUIState(isCameraMode: false);
    }
  }

  Future<void> _pickSourceFromGallery() async {
    // Fungsi ini dipanggil kalau kita milih gambar lewat galeri
    // Biar gampang, state awalnya di-reset dulu
    await _visionController.pickImageFromGallery(target: _inputTarget);
    if (!mounted) {
      return;
    }

    _visionController.setViewUIState(selectedPreviewSectionTitle: '');

    if (_visionController.sourceImageBytes != null) {
      await _processImages(isNewLoad: true);
    }
  }

  Future<void> _captureCurrentTarget() async {
    // Ini kalau milih pakai kamera ya ges
    await _visionController.captureImage(target: _inputTarget);
    if (!mounted) {
      return;
    }

    _visionController.setViewUIState(
      isCameraMode: false,
      selectedPreviewSectionTitle: '',
    );

    if (_visionController.sourceImageBytes != null) {
      await _processImages(isNewLoad: true);
    }
  }

  Future<void> _processImages({bool isNewLoad = false}) async {
    // Fungsi krusial buat nge-trigger semua filter OpenCV
    // isNewLoad dipake biar defaultnya nampilin original dulu pas awal diload
    await _visionController.processImages();
    if (!mounted) {
      return;
    }

    final report = _visionController.report;
    _visionController.setViewUIState(
      viewingRaw: isNewLoad,
      selectedPreviewSectionTitle: _resolvePreviewSection(report)?.title ?? '',
    );
  }

  Widget _buildStatusChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required bool isPulse,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(51)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  final ScrollController _menuScrollController = ScrollController();

  Widget _buildDynamicBottomPanel(BuildContext context) {
    return Material(
      color: const Color(0xFF16161A),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      elevation: 8,
      child: SizedBox(
        height: _menuHeight,
        child: Column(
          children: [
            GestureDetector(
              onVerticalDragUpdate: (details) {
                setState(() {
                  _menuHeight -= details.delta.dy;
                  // clamp min and max height
                  _menuHeight = _menuHeight.clamp(
                    150.0,
                    MediaQuery.of(context).size.height * 0.85,
                  );
                });
              },
              child: Container(
                color: Colors.transparent, // to catch touch events
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _activeGroup == null
                  ? _buildGridMenu(context, _menuScrollController)
                  : _buildSubMenu(context, _menuScrollController),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGridMenu(
    BuildContext context,
    ScrollController scrollController,
  ) {
    return GridView.builder(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.85,
      ),
      itemCount: _groups.length,
      itemBuilder: (context, index) {
        final group = _groups[index];
        return _buildGridMenuTile(
          context,
          icon: group.icon,
          label: group.label,
          onTap: () {
            _visionController.setViewUIState(activeGroup: group.label);
          },
        );
      },
    );
  }

  Widget _buildGridMenuTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C22),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withAlpha(15)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 36, color: Colors.white70),
              const SizedBox(height: 12),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubMenu(
    BuildContext context,
    ScrollController scrollController,
  ) {
    final group = _activeGroup!;
    final report = _visionController.report;
    final sections = report == null
        ? const <ProcessingSection>[]
        : report.sections
              .where((s) => group.matches(s.title))
              .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(group.icon, color: Colors.white70, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  group.label == 'RGB' ? 'Photo' : group.label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),
              FilledButton(
                onPressed: () {
                  _visionController.setViewUIState(activeGroup: '');
                },
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF282846),
                  foregroundColor: const Color(0xFFC4B5FD),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (sections.isEmpty && report != null)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    group.emptyState,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white54),
                  ),
                ),
              if (sections.isNotEmpty) _buildFilterGallery(context, sections),
              if (group.label == 'Aritmatika' || group.label == 'Filter')
                _buildDynamicControlSliders(context),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterGallery(
    BuildContext context,
    List<ProcessingSection> sections,
  ) {
    final activeSectionTitle =
        _selectedPreviewSectionTitle ??
        _resolvePreviewSection(_visionController.report)?.title;

    return Container(
      height: 140,
      margin: const EdgeInsets.only(top: 8, bottom: 12),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: sections.length,
        itemBuilder: (context, index) {
          final section = sections[index];
          final isActive = section.title == activeSectionTitle;

          return Padding(
            padding: EdgeInsets.only(
              right: index == sections.length - 1 ? 0 : 12,
            ),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _isCompareHeld = false;
                });
                _visionController.setViewUIState(
                  viewingRaw: false,
                  selectedPreviewSectionTitle: section.title,
                );
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 92,
                    decoration: BoxDecoration(
                      color: const Color(0xFF222222),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isActive
                            ? const Color(0xFF6366F1)
                            : Colors.white.withAlpha(20),
                        width: isActive ? 2.0 : 1.0,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: section.hasImage && section.imageBytes != null
                        ? Image.memory(section.imageBytes!, fit: BoxFit.cover)
                        : const Center(
                            child: Icon(
                              Icons.image,
                              color: Colors.white30,
                              size: 32,
                            ),
                          ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 76,
                    child: Text(
                      section.title,
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.2,
                        color: isActive
                            ? const Color(0xFFC4B5FD)
                            : Colors.white70,
                        fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDynamicControlSliders(BuildContext context) {
    if (_selectedPreviewSectionTitle == null) {
      return const SizedBox.shrink();
    }

    final String title = _selectedPreviewSectionTitle!;
    final needsSlider =
        title.contains('Add') ||
        title.contains('Subtract') ||
        title.contains('Max') ||
        title.contains('Min') ||
        title.contains('Gaussian') ||
        title.contains('Blur');

    if (!needsSlider) {
      return const SizedBox.shrink();
    }

    final value = _visionController.arithmeticValue;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.blur_on, color: Colors.white70, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title.contains('Blur') || title.contains('Gaussian')
                      ? 'Blur'
                      : 'Intensity',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: const Color(0xFF4B5563),
              inactiveTrackColor: const Color(0xFF27272A),
              thumbColor: Colors.white,
              trackHeight: 12,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 16),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 28),
              showValueIndicator: ShowValueIndicator.onDrag,
              valueIndicatorColor: Colors.white,
              valueIndicatorTextStyle: const TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
            child: Slider(
              value: value,
              min: 0,
              max: 255,
              divisions: 255,
              label: value.toStringAsFixed(0),
              onChanged: (newValue) {
                _visionController.setArithmeticValue(newValue);
              },
              onChangeEnd: (_) {
                _processImages();
              },
            ),
          ),
        ],
      ),
    );
  }
}

class HistoryView extends StatelessWidget {
  const HistoryView({super.key, required this.controller});

  final VisionController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.history.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 420),
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: const Color(0xFF10151B),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white.withAlpha(20)),
                ),
                child: Text(
                  'Belum ada riwayat proses. Jalankan pemrosesan dari tab Edit untuk menyimpan sesi.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                    height: 1.45,
                  ),
                ),
              ),
            ),
          );
        }

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Riwayat Sesi',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: const Color(0xFF16161A),
                          title: const Text(
                            'Hapus Semua Riwayat?',
                            style: TextStyle(color: Colors.white),
                          ),
                          content: const Text(
                            'Semua riwayat pemrosesan akan dihapus secara permanen.',
                            style: TextStyle(color: Colors.white70),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text(
                                'Batal',
                                style: TextStyle(color: Colors.white54),
                              ),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.redAccent,
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Hapus'),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        controller.clearHistory();
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Hapus'),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                itemCount: controller.history.length,
                itemBuilder: (context, index) {
                  final item = controller.history[index];
                  return _HistoryCard(item: item);
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.item});

  final ProcessingHistoryEntry item;

  @override
  Widget build(BuildContext context) {
    final createdAt = item.createdAt;
    final formatted =
        '${createdAt.day.toString().padLeft(2, '0')}/${createdAt.month.toString().padLeft(2, '0')}/${createdAt.year} '
        '${createdAt.hour.toString().padLeft(2, '0')}:${createdAt.minute.toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF10151B),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withAlpha(20)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: 92,
                height: 92,
                color: Colors.black,
                child: Image.memory(item.thumbnailBytes, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatted,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.totalSections} hasil operasi tersimpan',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProcessingGroup {
  final String label;
  final IconData icon;
  final List<String> keywords;
  final String emptyState;

  const _ProcessingGroup({
    required this.label,
    required this.icon,
    required this.keywords,
    required this.emptyState,
  });

  bool matches(String title) {
    for (final keyword in keywords) {
      if (title.contains(keyword)) {
        return true;
      }
    }
    return false;
  }
}

class _EditorBackdrop extends StatelessWidget {
  const _EditorBackdrop();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: const [
        Positioned(
          top: -120,
          right: -80,
          child: _GlowBlob(
            size: 260,
            colors: [Color(0x3314B8A6), Color(0x0014B8A6)],
          ),
        ),
        Positioned(
          left: -120,
          top: 180,
          child: _GlowBlob(
            size: 280,
            colors: [Color(0x221D4ED8), Color(0x001D4ED8)],
          ),
        ),
        Positioned(
          bottom: -100,
          left: 120,
          child: _GlowBlob(
            size: 220,
            colors: [Color(0x22F59E0B), Color(0x00F59E0B)],
          ),
        ),
      ],
    );
  }
}

class _GlowBlob extends StatelessWidget {
  const _GlowBlob({required this.size, required this.colors});

  final double size;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: colors),
      ),
    );
  }
}
