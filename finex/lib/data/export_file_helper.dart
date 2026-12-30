import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../controllers/app_settings_controller.dart';

/// Mengembalikan path folder Download default perangkat (non-web).
Future<String> getDefaultExportDirectoryPath() async {
  if (kIsWeb) return 'Download (Browser)';

  if (Platform.isAndroid) {
    final publicDownload = Directory('/storage/emulated/0/Download');
    if (await publicDownload.exists()) {
      return publicDownload.path;
    }
    final external = await getExternalStorageDirectory();
    if (external != null) return external.path;
  }

  final downloads = await getDownloadsDirectory();
  if (downloads != null) return downloads.path;

  final docs = await getApplicationDocumentsDirectory();
  return docs.path;
}

/// Menyimpan file hasil export ke custom path (jika diatur di Settings) atau
/// default folder Download. Mengembalikan path/lokasi file yang disimpan.
Future<String> saveExportedFile({
  required String fileName,
  required String extension,
  required Uint8List bytes,
  required MimeType mimeType,
}) async {
  if (kIsWeb) {
    await FileSaver.instance.saveFile(
      name: fileName,
      bytes: bytes,
      fileExtension: extension,
      mimeType: mimeType,
    );
    return 'Download/$fileName.$extension';
  }

  final customPath = AppSettingsController.shared.exportPath?.trim();
  final targetDirPath = (customPath != null && customPath.isNotEmpty)
      ? customPath
      : await getDefaultExportDirectoryPath();

  try {
    final dir = Directory(targetDirPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final fullPath = '${dir.path}${Platform.pathSeparator}$fileName.$extension';
    await File(fullPath).writeAsBytes(bytes, flush: true);
    return fullPath;
  } catch (_) {
    // Fallback jika folder sistem membatasi akses tulis langsung.
    final saved = await FileSaver.instance.saveFile(
      name: fileName,
      bytes: bytes,
      fileExtension: extension,
      mimeType: mimeType,
    );
    return saved;
  }
}
