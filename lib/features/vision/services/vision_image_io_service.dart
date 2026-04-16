import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class VisionImageIoService {
  VisionImageIoService({ImagePicker? imagePicker})
    : _imagePicker = imagePicker ?? ImagePicker();

  final ImagePicker _imagePicker;

  Future<XFile?> pickImageFromGallery() {
    return _imagePicker.pickImage(source: ImageSource.gallery);
  }

  Future<Uint8List> readFileBytes(XFile file) {
    return file.readAsBytes();
  }

  Future<String> ensureCascadeFile() async {
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/haarcascade_frontalface_default.xml');

    if (await file.exists()) {
      return file.path;
    }

    final bytes = await rootBundle.load(
      'assets/haarcascade_frontalface_default.xml',
    );
    await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    return file.path;
  }
}
