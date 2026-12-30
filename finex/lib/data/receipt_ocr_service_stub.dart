import 'dart:typed_data';

import 'receipt_image_models.dart';

Future<PickedReceiptImage?> pickReceiptImageImpl({required bool useCamera}) {
  throw UnsupportedError('Pemilihan foto tidak didukung pada platform ini.');
}

Future<OcrEngineCandidate> recognizeReceiptBytesImpl(
  Uint8List bytes, {
  int psm = 6,
  String configLabel = 'default',
}) {
  throw UnsupportedError('OCR tidak didukung pada platform ini.');
}
