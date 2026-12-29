import 'dart:convert';
import 'dart:js_interop';

import 'receipt_image_models.dart';

@JS('finexPickImage')
external JSPromise<JSString?> _finexPickImage(JSBoolean useCamera);

@JS('finexRecognizeReceipt')
external JSPromise<JSString> _finexRecognizeReceipt(JSString imageDataUrl);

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

Future<String> recognizeReceiptTextImpl(PickedReceiptImage image) async {
  final dataUrl = image.dataUrl ??
      'data:image/png;base64,${base64Encode(image.bytes)}';
  final result = await _finexRecognizeReceipt(dataUrl.toJS).toDart;
  return result.toDart;
}
