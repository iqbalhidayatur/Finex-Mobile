import 'receipt_image_models.dart';

Future<PickedReceiptImage?> pickReceiptImageImpl({required bool useCamera}) {
  throw UnsupportedError('Pemilihan foto tidak didukung pada platform ini.');
}

Future<String> recognizeReceiptTextImpl(PickedReceiptImage image) {
  throw UnsupportedError('OCR tidak didukung pada platform ini.');
}
