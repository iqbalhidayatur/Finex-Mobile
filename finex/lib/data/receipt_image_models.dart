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

class OcrEngineCandidate {
  const OcrEngineCandidate({
    required this.text,
    required this.confidence,
    required this.configLabel,
  });

  final String text;
  final double confidence;
  final String configLabel;
}
