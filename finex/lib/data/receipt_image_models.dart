import 'dart:typed_data';

class PickedReceiptImage {
  const PickedReceiptImage({
    required this.bytes,
    this.path,
    this.dataUrl,
  });

  final Uint8List bytes;
  final String? path;
  final String? dataUrl;
}
