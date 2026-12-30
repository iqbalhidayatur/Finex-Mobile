import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_saver/file_saver.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'export_file_helper.dart';

/// Menangkap widget di dalam [RepaintBoundary] menjadi bytes PNG.
Future<Uint8List> captureBoundaryToPng(
  GlobalKey boundaryKey, {
  double pixelRatio = 3.0,
}) async {
  final boundary =
      boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (boundary == null) {
    throw Exception('Chart belum siap untuk diexport.');
  }

  final image = await boundary.toImage(pixelRatio: pixelRatio);
  try {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw Exception('Gagal mengonversi chart ke PNG.');
    }
    return byteData.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

String _dateStamp() => DateTime.now().toIso8601String().substring(0, 10);

/// Export chart/grafik dari [boundaryKey] ke file PNG.
Future<String> exportAnalyticsPng({
  required GlobalKey boundaryKey,
  required String fileNamePrefix,
}) async {
  final pngBytes = await captureBoundaryToPng(boundaryKey);
  return saveExportedFile(
    fileName: '${fileNamePrefix}_${_dateStamp()}',
    extension: 'png',
    bytes: pngBytes,
    mimeType: MimeType.png,
  );
}

/// Export chart/grafik dari [boundaryKey] ke file PDF (halaman A4).
Future<String> exportAnalyticsPdf({
  required GlobalKey boundaryKey,
  required String title,
  required String subtitle,
  required String fileNamePrefix,
}) async {
  final pngBytes = await captureBoundaryToPng(boundaryKey);
  final doc = pw.Document();
  final image = pw.MemoryImage(pngBytes);
  final stamp = _dateStamp();

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    title,
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromHex('#0F172A'),
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    subtitle,
                    style: pw.TextStyle(
                      fontSize: 10,
                      color: PdfColor.fromHex('#64748B'),
                    ),
                  ),
                ],
              ),
              pw.Text(
                'Finex - $stamp',
                style: pw.TextStyle(
                  fontSize: 9,
                  color: PdfColor.fromHex('#94A3B8'),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Divider(color: PdfColor.fromHex('#E9EDF2'), thickness: 1),
          pw.SizedBox(height: 14),
          pw.Expanded(
            child: pw.Center(
              child: pw.Image(image, fit: pw.BoxFit.contain),
            ),
          ),
        ],
      ),
    ),
  );

  final pdfBytes = await doc.save();
  return saveExportedFile(
    fileName: '${fileNamePrefix}_$stamp',
    extension: 'pdf',
    bytes: pdfBytes,
    mimeType: MimeType.pdf,
  );
}
