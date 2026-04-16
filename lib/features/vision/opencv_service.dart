import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'opencv_models.dart';

/// Service ini yang nyelesaiin *heavy-lifting* algoritma Citra Digital mulai dari
/// operasi titik, baris (vektor), filter kernel (konvolusi), sampe transformasi Fourier.
/// Fungsi utamanya [buildReport] ngumpulin hasil dan nampilin secara terstruktur.
class OpenCvService {
  static const double defaultArithmeticValue = 50.0;

  /// Ngeracik report keseluruhan, semua filter dijalankan di method tersendiri
  /// buat ngeri-render semua kemungkinan editan sekaligus (kayak histogram dll).
  Future<ProcessingReport> buildReport({
    required Uint8List sourceBytes,
    Uint8List? referenceBytes,
    required String faceCascadePath,
    double arithmeticValue = defaultArithmeticValue,
  }) async {
    final source = cv.imdecode(sourceBytes, cv.IMREAD_COLOR);
    final sections = <ProcessingSection>[
      _rgbSection(source),
      ...await _task02Sections(
        source,
        referenceBytes,
        arithmeticValue: arithmeticValue,
      ),
      ...await _task03Sections(source),
      ...await _task04Sections(source, faceCascadePath),
    ];
    source.dispose();
    return ProcessingReport(sections);
  }

  ProcessingSection _rgbSection(cv.Mat source) {
    final rgb = cv.cvtColor(source, cv.COLOR_BGR2RGB);
    final channels = cv.split(rgb);
    final previewSize = math.min(8, math.min(source.rows, source.cols));

    final text = StringBuffer()
      ..writeln('Dimensi: ${source.cols} x ${source.rows} piksel')
      ..writeln('Preview array ${previewSize}x$previewSize untuk keterbacaan:')
      ..writeln()
      ..writeln('R:')
      ..writeln(_matrixPreview(channels[0], previewSize))
      ..writeln()
      ..writeln('G:')
      ..writeln(_matrixPreview(channels[1], previewSize))
      ..writeln()
      ..writeln('B:')
      ..writeln(_matrixPreview(channels[2], previewSize));

    rgb.dispose();
    channels.dispose();

    return ProcessingSection(
      title: 'RGB Arrays',
      description:
          'Representasi channel merah, hijau, dan biru dari gambar hasil capture.',
      text: text.toString(),
    );
  }

  Future<List<ProcessingSection>> _task02Sections(
    cv.Mat source,
    Uint8List? referenceBytes, {
    required double arithmeticValue,
  }) async {
    final sections = <ProcessingSection>[];
    final scalar = cv.Mat.fromScalar(
      source.rows,
      source.cols,
      source.type,
      cv.Scalar.all(arithmeticValue),
    );

    sections.addAll([
      await _imageSection(
        'Add',
        'Operasi penjumlahan citra dengan konstanta +${arithmeticValue.toStringAsFixed(0)}.',
        cv.add(source, scalar),
      ),
      await _imageSection(
        'Subtract',
        'Operasi pengurangan citra dengan konstanta -${arithmeticValue.toStringAsFixed(0)}.',
        cv.subtract(source, scalar),
      ),
      await _imageSection(
        'Max',
        'Mengambil nilai maksimum per piksel terhadap konstanta ${arithmeticValue.toStringAsFixed(0)}.',
        cv.max(source, scalar),
      ),
      await _imageSection(
        'Min',
        'Mengambil nilai minimum per piksel terhadap konstanta ${arithmeticValue.toStringAsFixed(0)}.',
        cv.min(source, scalar),
      ),
      await _imageSection(
        'Inverse / NOT',
        'Invers warna dengan operasi bitwise.',
        cv.bitwiseNOT(source),
      ),
    ]);
    scalar.dispose();

    sections.add(
      await _imageSection(
        'Grayscale',
        'Konversi citra warna ke grayscale.',
        cv.cvtColor(source, cv.COLOR_BGR2GRAY),
      ),
    );

    final gray = cv.cvtColor(source, cv.COLOR_BGR2GRAY);
    sections.add(
      ProcessingSection(
        title: 'Histogram Grayscale',
        description: 'Histogram intensitas citra grayscale.',
        imageBytes: await _drawGrayHistogram(gray),
      ),
    );
    sections.add(
      ProcessingSection(
        title: 'Histogram Warna',
        description: 'Histogram untuk channel merah, hijau, dan biru.',
        imageBytes: await _drawColorHistogram(source),
      ),
    );
    sections.add(
      await _imageSection(
        'Histogram Equalization',
        'Equalisasi histogram pada citra grayscale.',
        cv.equalizeHist(gray),
      ),
    );

    final (mean, stddev) = cv.meanStdDev(gray);
    sections.add(
      ProcessingSection(
        title: 'Statistik Citra',
        description:
            'Rata-rata intensitas piksel dan standar deviasi pada citra grayscale.',
        text:
            'Mean: ${mean.val1.toStringAsFixed(3)}\nStd Dev: ${stddev.val1.toStringAsFixed(3)}',
      ),
    );

    if (referenceBytes != null) {
      final reference = cv.imdecode(referenceBytes, cv.IMREAD_COLOR);
      final resizedReference = cv.resize(reference, (source.cols, source.rows));

      sections.addAll([
        await _imageSection(
          'Logic AND',
          'Operasi logika AND antara gambar utama dan gambar referensi.',
          cv.bitwiseAND(source, resizedReference),
        ),
        await _imageSection(
          'Logic XOR',
          'Operasi logika XOR antara gambar utama dan gambar referensi.',
          cv.bitwiseXOR(source, resizedReference),
        ),
        await _imageSection(
          'Histogram Specification',
          'Pencocokan distribusi histogram gambar utama terhadap gambar referensi.',
          _matchHistogram(source, resizedReference),
        ),
      ]);

      reference.dispose();
      resizedReference.dispose();
    } else {
      sections.add(
        const ProcessingSection(
          title: 'Logic AND / XOR / Histogram Specification',
          description:
              'Bagian ini membutuhkan gambar referensi kedua dari kamera.',
          text:
              'Capture gambar referensi lalu jalankan pemrosesan ulang untuk mengaktifkan operasi dua gambar.',
        ),
      );
    }

    gray.dispose();
    return sections;
  }

  Future<List<ProcessingSection>> _task03Sections(cv.Mat source) async {
    final gray = cv.cvtColor(source, cv.COLOR_BGR2GRAY);
    final sections = <ProcessingSection>[
      await _imageSection(
        'Convolution Average',
        'Kernel rata-rata 3x3 untuk smoothing sederhana.',
        cv.filter2D(
          source,
          -1,
          cv.Mat.from2DList(const [
            [1 / 9, 1 / 9, 1 / 9],
            [1 / 9, 1 / 9, 1 / 9],
            [1 / 9, 1 / 9, 1 / 9],
          ], cv.MatType.CV_32FC1),
        ),
      ),
      await _imageSection(
        'Convolution Sharpen',
        'Kernel sharpening 3x3.',
        cv.filter2D(
          source,
          -1,
          cv.Mat.from2DList(const [
            [0.0, -1.0, 0.0],
            [-1.0, 5.0, -1.0],
            [0.0, -1.0, 0.0],
          ], cv.MatType.CV_32FC1),
        ),
      ),
      await _imageSection(
        'Convolution Edge',
        'Kernel deteksi tepi sederhana.',
        cv.filter2D(
          source,
          -1,
          cv.Mat.from2DList(const [
            [-1.0, -1.0, -1.0],
            [-1.0, 8.0, -1.0],
            [-1.0, -1.0, -1.0],
          ], cv.MatType.CV_32FC1),
        ),
      ),
      await _imageSection(
        'Zero Padding',
        'Padding nol di seluruh sisi citra.',
        cv.copyMakeBorder(
          source,
          20,
          20,
          20,
          20,
          cv.BORDER_CONSTANT,
          value: cv.Scalar.black,
        ),
      ),
      await _imageSection(
        'Low Pass Filter',
        'Gaussian blur untuk menekan frekuensi tinggi.',
        cv.gaussianBlur(source, (5, 5), 0.0),
      ),
      await _imageSection(
        'High Pass Filter',
        'Sharpening sebagai pendekatan high-pass filter.',
        cv.filter2D(
          source,
          -1,
          cv.Mat.from2DList(const [
            [0.0, -1.0, 0.0],
            [-1.0, 5.0, -1.0],
            [0.0, -1.0, 0.0],
          ], cv.MatType.CV_32FC1),
        ),
      ),
      await _imageSection(
        'Band Pass Filter',
        'Kombinasi low-pass dan detail residual.',
        _bandPass(source),
      ),
      await _imageSection(
        'Fourier Transform',
        'Magnitude spectrum dari hasil DFT pada citra grayscale.',
        _fourierSpectrum(gray),
      ),
      await _imageSection(
        'Reduce Periodic Noise',
        'Masking frekuensi pusat sebagai simulasi reduksi derau periodik.',
        _reducePeriodicNoise(gray),
      ),
    ];
    gray.dispose();
    return sections;
  }

  Future<List<ProcessingSection>> _task04Sections(
    cv.Mat source,
    String faceCascadePath,
  ) async {
    final noisy = _addSaltPepperNoise(source);
    final sections = [
      await _imageSection(
        'Face Detection',
        'Deteksi wajah menggunakan Haar Cascade OpenCV.',
        _detectFaces(source, faceCascadePath),
      ),
      await _imageSection(
        'Salt & Pepper Noise',
        'Penambahan derau salt and pepper pada citra.',
        noisy.clone(),
      ),
      await _imageSection(
        'Denoise',
        'Penghilangan noise menggunakan median blur.',
        cv.medianBlur(noisy, 3),
      ),
      await _imageSection(
        'Sharpening',
        'Penajaman citra dengan kernel sharpen.',
        cv.filter2D(
          source,
          -1,
          cv.Mat.from2DList(const [
            [0.0, -1.0, 0.0],
            [-1.0, 5.0, -1.0],
            [0.0, -1.0, 0.0],
          ], cv.MatType.CV_32FC1),
        ),
      ),
    ];
    noisy.dispose();
    return sections;
  }

  Future<ProcessingSection> _imageSection(
    String title,
    String description,
    cv.Mat image,
  ) async {
    final bytes = await _encodePng(image);
    image.dispose();
    return ProcessingSection(
      title: title,
      description: description,
      imageBytes: bytes,
    );
  }

  Future<Uint8List> _encodePng(cv.Mat mat) async {
    final (_, bytes) = cv.imencode('.png', mat);
    return bytes;
  }

  String _matrixPreview(cv.Mat channel, int size) {
    final rows = <String>[];
    for (var row = 0; row < size; row++) {
      final values = <String>[];
      for (var col = 0; col < size; col++) {
        values.add(channel.atPixel(row, col).first.toString());
      }
      rows.add('[${values.join(', ')}]');
    }
    return rows.join('\n');
  }

  cv.Mat _bandPass(cv.Mat source) {
    final lowPass = cv.gaussianBlur(source, (9, 9), 0.0);
    final highPass = cv.subtract(source, lowPass);
    final bandPass = cv.add(lowPass, highPass);
    lowPass.dispose();
    highPass.dispose();
    return bandPass;
  }

  cv.Mat _fourierSpectrum(cv.Mat gray) {
    final gray32 = gray.convertTo(cv.MatType.CV_32FC1);
    final dft = cv.dft(gray32, flags: cv.DFT_COMPLEX_OUTPUT);
    final planes = cv.split(dft);
    final magnitude = cv.magnitude(planes[0], planes[1]);
    final one = cv.Mat.fromScalar(
      magnitude.rows,
      magnitude.cols,
      cv.MatType.CV_32FC1,
      cv.Scalar.all(1.0),
    );
    final shifted = cv.add(magnitude, one);
    final logSpectrum = cv.log(shifted);
    final normalized = cv.Mat.empty();
    cv.normalize(
      logSpectrum,
      normalized,
      alpha: 0.0,
      beta: 255.0,
      normType: cv.NORM_MINMAX,
    );
    final result = normalized.convertTo(cv.MatType.CV_8UC1);

    gray32.dispose();
    dft.dispose();
    planes.dispose();
    magnitude.dispose();
    one.dispose();
    shifted.dispose();
    logSpectrum.dispose();
    normalized.dispose();

    return result;
  }

  cv.Mat _reducePeriodicNoise(cv.Mat gray) {
    final spectrum = _fourierSpectrum(gray);
    final centerRect = cv.Rect(
      math.max(0, spectrum.cols ~/ 2 - 20),
      math.max(0, spectrum.rows ~/ 2 - 20),
      40,
      40,
    );
    final roi = cv.Mat.fromMat(spectrum, roi: centerRect);
    roi.setTo(cv.Scalar.black);
    roi.dispose();
    return spectrum;
  }

  cv.Mat _addSaltPepperNoise(cv.Mat source) {
    final noisy = source.clone();
    final random = math.Random(42);
    final pixelsToChange = (source.rows * source.cols * 0.02).round();

    for (var index = 0; index < pixelsToChange; index++) {
      final row = random.nextInt(source.rows);
      final col = random.nextInt(source.cols);
      final pixel = noisy.atPixel(row, col);
      final value = random.nextBool() ? 255 : 0;
      for (var channel = 0; channel < pixel.length; channel++) {
        pixel[channel] = value;
      }
    }

    return noisy;
  }

  cv.Mat _detectFaces(cv.Mat source, String cascadePath) {
    final classifier = cv.CascadeClassifier.fromFile(cascadePath);
    final gray = cv.cvtColor(source, cv.COLOR_BGR2GRAY);
    final faces = classifier.detectMultiScale(
      gray,
      scaleFactor: 1.1,
      minNeighbors: 5,
      minSize: (30, 30),
    );
    final output = source.clone();

    for (var index = 0; index < faces.length; index++) {
      final face = faces[index];
      cv.rectangle(output, face, cv.Scalar.green, thickness: 2);
    }

    classifier.dispose();
    gray.dispose();
    faces.dispose();
    return output;
  }

  cv.Mat _matchHistogram(cv.Mat source, cv.Mat reference) {
    final sourceChannels = cv.split(source);
    final referenceChannels = cv.split(reference);
    final matchedChannels = <cv.Mat>[];

    for (var index = 0; index < sourceChannels.length; index++) {
      matchedChannels.add(
        _matchSingleChannel(sourceChannels[index], referenceChannels[index]),
      );
    }

    final output = cv.merge(cv.VecMat.fromList(matchedChannels));

    for (final channel in matchedChannels) {
      channel.dispose();
    }
    sourceChannels.dispose();
    referenceChannels.dispose();

    return output;
  }

  cv.Mat _matchSingleChannel(cv.Mat source, cv.Mat reference) {
    final sourceHist = List<int>.filled(256, 0);
    final referenceHist = List<int>.filled(256, 0);

    for (final value in source.data) {
      sourceHist[value]++;
    }
    for (final value in reference.data) {
      referenceHist[value]++;
    }

    final sourceCdf = _cdf(sourceHist, source.data.length);
    final referenceCdf = _cdf(referenceHist, reference.data.length);
    final lookup = List<int>.filled(256, 0);

    var referenceIndex = 0;
    for (var sourceIndex = 0; sourceIndex < 256; sourceIndex++) {
      while (referenceIndex < 255 &&
          referenceCdf[referenceIndex] < sourceCdf[sourceIndex]) {
        referenceIndex++;
      }
      lookup[sourceIndex] = referenceIndex;
    }

    final mapped = List<int>.generate(
      source.data.length,
      (index) => lookup[source.data[index]],
    );

    return cv.Mat.fromList(
      source.rows,
      source.cols,
      cv.MatType.CV_8UC1,
      mapped,
    );
  }

  List<double> _cdf(List<int> histogram, int totalPixels) {
    final cdf = List<double>.filled(histogram.length, 0);
    var cumulative = 0;

    for (var index = 0; index < histogram.length; index++) {
      cumulative += histogram[index];
      cdf[index] = cumulative / totalPixels;
    }

    return cdf;
  }

  Future<Uint8List> _drawGrayHistogram(cv.Mat gray) async {
    final histogram = List<double>.filled(256, 0);
    for (final value in gray.data) {
      histogram[value] += 1;
    }
    return _renderHistogramImage(
      [histogram],
      [Colors.white],
      background: Colors.black,
    );
  }

  Future<Uint8List> _drawColorHistogram(cv.Mat source) async {
    final rgb = cv.cvtColor(source, cv.COLOR_BGR2RGB);
    final channels = cv.split(rgb);
    final histograms = <List<double>>[];

    for (var index = 0; index < channels.length; index++) {
      final histogram = List<double>.filled(256, 0);
      for (final value in channels[index].data) {
        histogram[value] += 1;
      }
      histograms.add(histogram);
    }

    rgb.dispose();
    channels.dispose();

    return _renderHistogramImage(histograms, const [
      Colors.red,
      Colors.green,
      Colors.blue,
    ]);
  }

  Future<Uint8List> _renderHistogramImage(
    List<List<double>> histograms,
    List<Color> colors, {
    Color background = const Color(0xFF101418),
  }) async {
    const width = 720.0;
    const height = 360.0;
    const padding = 28.0;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, width, height));

    canvas.drawRect(
      const Rect.fromLTWH(0, 0, width, height),
      Paint()..color = background,
    );

    const chartRect = Rect.fromLTWH(
      padding,
      padding,
      width - (padding * 2),
      height - (padding * 2),
    );

    canvas.drawRect(
      chartRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white24,
    );

    final maxValue = histograms
        .expand((histogram) => histogram)
        .fold<double>(1, (current, value) => math.max(current, value));

    for (
      var histogramIndex = 0;
      histogramIndex < histograms.length;
      histogramIndex++
    ) {
      final histogram = histograms[histogramIndex];
      final path = Path();

      for (var index = 0; index < histogram.length; index++) {
        final x = chartRect.left + (index / 255) * chartRect.width;
        final y =
            chartRect.bottom - (histogram[index] / maxValue) * chartRect.height;

        if (index == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }

      canvas.drawPath(
        path,
        Paint()
          ..color = colors[histogramIndex]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.toInt(), height.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }
}
