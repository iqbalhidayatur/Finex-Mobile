import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:file_saver/file_saver.dart';

import '../models/models.dart';
import 'export_file_helper.dart';

/// Membuat file .xlsx dari daftar transaksi lalu menyimpannya ke folder Download
/// atau custom path dari Settings. Mengembalikan path file tersimpan.
Future<String> exportTransactionsToExcel(List<Transaction> transactions) async {
  final excel = Excel.createExcel();
  final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';
  if (defaultSheet != 'Transactions') {
    excel.rename(defaultSheet, 'Transactions');
  }
  final sheet = excel['Transactions'];

  const headers = [
    'No',
    'Title',
    'Type',
    'Amount (Rp)',
    'Wallet',
    'Date',
    'Category',
    'Note',
    'Covered by Main (Rp)',
  ];
  sheet.appendRow(headers.map(TextCellValue.new).toList());

  final headerStyle = CellStyle(
    bold: true,
    fontColorHex: ExcelColor.white,
    backgroundColorHex: ExcelColor.fromHexString('FF3C7A4E'),
  );
  for (int col = 0; col < headers.length; col++) {
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 0))
        .cellStyle = headerStyle;
  }

  for (int i = 0; i < transactions.length; i++) {
    final t = transactions[i];
    final date =
        '${t.date.year}-${t.date.month.toString().padLeft(2, '0')}-${t.date.day.toString().padLeft(2, '0')}';
    sheet.appendRow([
      IntCellValue(i + 1),
      TextCellValue(t.title),
      TextCellValue(t.isIncome ? 'Income' : 'Outcome'),
      IntCellValue(t.signedAmount),
      TextCellValue(t.walletName ?? t.walletId),
      TextCellValue(date),
      TextCellValue(t.category ?? ''),
      TextCellValue(t.note ?? ''),
      IntCellValue(t.coveredByMain ?? 0),
    ]);
  }

  final bytes = excel.encode();
  if (bytes == null) {
    throw Exception('Gagal membuat file Excel');
  }

  final stamp = DateTime.now().toIso8601String().substring(0, 10);
  return saveExportedFile(
    fileName: 'finex_transactions_$stamp',
    extension: 'xlsx',
    bytes: Uint8List.fromList(bytes),
    mimeType: MimeType.microsoftExcel,
  );
}
