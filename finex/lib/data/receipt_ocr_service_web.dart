import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'receipt_image_models.dart';

@JS('finexPickImage')
external JSPromise<JSString?> _finexPickImage(JSBoolean useCamera);

@JS('finexRecognizeReceipt')
external JSPromise<JSString> _finexRecognizeReceipt(
  JSString imageDataUrl,
  JSNumber psm,
);

Future<PickedReceiptImage?> pickReceiptImageImpl({
  required bool useCamera,
}) async {
  final jsDataUrl = await _finexPickImage(useCamera.toJS).toDart;
  final dataUrl = jsDataUrl?.toDart;
  if (dataUrl == null || dataUrl.isEmpty) return null;

  final commaIndex = dataUrl.indexOf(',');
  if (commaIndex < 0) return null;
  final bytes = base64Decode(dataUrl.substring(commaIndex + 1));
  return PickedReceiptImage(bytes: bytes, dataUrl: dataUrl);
}

Future<OcrEngineCandidate> recognizeReceiptBytesImpl(
  Uint8List bytes, {
  int psm = 6,
  String configLabel = 'ind+eng | OEM 1 | PSM 6',
}) async {
  final dataUrl = 'data:image/png;base64,${base64Encode(bytes)}';
  final rawJson = await _finexRecognizeReceipt(dataUrl.toJS, psm.toJS).toDart;
  final decoded = jsonDecode(rawJson.toDart) as Map<String, dynamic>;
  return OcrEngineCandidate(
    text: (decoded['text'] ?? '') as String,
    confidence: (decoded['confidence'] as num?)?.toDouble() ?? 0.0,
    configLabel: configLabel,
  );
}
