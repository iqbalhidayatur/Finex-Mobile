import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import 'receipt_image_models.dart';

final _picker = ImagePicker();

Future<PickedReceiptImage?> pickReceiptImageImpl({
  required bool useCamera,
}) async {
  final file = await _picker.pickImage(
    source: useCamera ? ImageSource.camera : ImageSource.gallery,
    imageQuality: 85,
    maxWidth: 1600,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return PickedReceiptImage(bytes: bytes, path: file.path);
}

Future<String> recognizeReceiptTextImpl(PickedReceiptImage image) async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    throw UnsupportedError(
      'OCR otomatis di perangkat ini hanya tersedia di Android, iOS, atau Web.',
    );
  }
  final path = image.path;
  if (path == null || path.isEmpty) {
    throw Exception('Path gambar tidak ditemukan.');
  }

  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final inputImage = InputImage.fromFilePath(path);
    final recognized = await recognizer.processImage(inputImage);
    return recognized.text;
  } finally {
    await recognizer.close();
  }
}
