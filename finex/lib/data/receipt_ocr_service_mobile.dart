import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import 'receipt_image_models.dart';

final _picker = ImagePicker();

Future<PickedReceiptImage?> pickReceiptImageImpl({
  required bool useCamera,
}) async {
  final file = await _picker.pickImage(
    source: useCamera ? ImageSource.camera : ImageSource.gallery,
    imageQuality: 92,
    maxWidth: 1800,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return PickedReceiptImage(bytes: bytes, path: file.path);
}

Future<OcrEngineCandidate> recognizeReceiptBytesImpl(
  Uint8List bytes, {
  int psm = 6,
  String configLabel = 'MLKit Latin',
}) async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    throw UnsupportedError(
      'OCR otomatis di perangkat ini hanya tersedia di Android, iOS, atau Web.',
    );
  }

  final tempFile = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}finex_ocr_${DateTime.now().microsecondsSinceEpoch}.png',
  );
  await tempFile.writeAsBytes(bytes, flush: true);

  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final inputImage = InputImage.fromFilePath(tempFile.path);
    final recognized = await recognizer.processImage(inputImage);
    // Estimasi confidence dasar dari jumlah blok & baris yang terdeteksi rapi.
    final lineCount = recognized.blocks.fold<int>(
      0,
      (sum, b) => sum + b.lines.length,
    );
    final estimatedConfidence = recognized.text.trim().isEmpty
        ? 0.0
        : (55.0 + (lineCount * 3.0).clamp(0.0, 35.0));

    return OcrEngineCandidate(
      text: recognized.text,
      confidence: estimatedConfidence,
      configLabel: configLabel,
    );
  } finally {
    await recognizer.close();
    if (await tempFile.exists()) {
      await tempFile.delete();
    }
  }
}
