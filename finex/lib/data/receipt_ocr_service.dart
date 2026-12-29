import 'receipt_image_models.dart';
import 'receipt_ocr_service_stub.dart'
    if (dart.library.io) 'receipt_ocr_service_mobile.dart'
    if (dart.library.js_interop) 'receipt_ocr_service_web.dart' as impl;

export 'receipt_image_models.dart';

class ReceiptScanResult {
  const ReceiptScanResult({
    required this.rawText,
    this.title,
    this.amount,
    this.date,
    this.category,
  });

  final String rawText;
  final String? title;
  final int? amount;
  final DateTime? date;
  final String? category;

  bool get hasAnyField =>
      (title != null && title!.isNotEmpty) ||
      (amount != null && amount! > 0) ||
      date != null ||
      (category != null && category!.isNotEmpty);
}

/// Memilih atau mengambil foto bon/struk.
Future<PickedReceiptImage?> pickReceiptImage({required bool useCamera}) =>
    impl.pickReceiptImageImpl(useCamera: useCamera);

/// Menjalankan OCR pada gambar bon/struk lalu mengekstrak field transaksi.
Future<ReceiptScanResult> scanReceipt(PickedReceiptImage image) async {
  final rawText = await impl.recognizeReceiptTextImpl(image);
  return parseReceiptText(rawText);
}

/// Mengurai teks hasil OCR bon menjadi kandidat judul, nominal, tanggal, dan kategori.
ReceiptScanResult parseReceiptText(String rawText) {
  final lines = rawText
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList(growable: false);

  if (lines.isEmpty) {
    return ReceiptScanResult(rawText: rawText);
  }

  return ReceiptScanResult(
    rawText: rawText,
    title: _extractTitle(lines),
    amount: _extractAmount(lines),
    date: _extractDate(rawText),
    category: _inferCategory(rawText),
  );
}

String? _extractTitle(List<String> lines) {
  final skipPattern = RegExp(
    r'^(struk|receipt|nota|invoice|bon|kasir|cashier|tanggal|date|tgl|no\.?|telp|hp|jl\.?|jalan)\b',
    caseSensitive: false,
  );
  for (final line in lines.take(6)) {
    final cleaned = line.replaceAll(RegExp(r'[^a-zA-Z0-9\s&\.\-]'), '').trim();
    if (cleaned.length < 3) continue;
    if (RegExp(r'^[0-9\s\.\-\/]+$').hasMatch(cleaned)) continue;
    if (skipPattern.hasMatch(cleaned)) continue;
    return cleaned.length > 40 ? cleaned.substring(0, 40).trim() : cleaned;
  }
  return null;
}

int? _extractAmount(List<String> lines) {
  final totalKeyword = RegExp(
    r'\b(grand\s*total|total\s*bayar|total\s*belanja|total|jumlah|tagihan|bayar|subtotal|net\s*amount|amount|nominal)\b',
    caseSensitive: false,
  );
  final changeOrPaidKeyword = RegExp(
    r'\b(kembali|kembalian|change|tunai|cash|debit|qris|ovo|gopay|dana)\b',
    caseSensitive: false,
  );

  // Prioritaskan baris dengan kata kunci total (dari bawah ke atas).
  for (final line in lines.reversed) {
    if (totalKeyword.hasMatch(line) && !changeOrPaidKeyword.hasMatch(line)) {
      final nums = _extractCurrencyNumbers(line);
      if (nums.isNotEmpty) return nums.last;
    }
  }

  // Fallback: cari angka rupiah terbesar yang masuk akal dari seluruh baris.
  int? best;
  for (final line in lines) {
    // Hindari baris nomor telepon, NPWP, atau tanggal.
    if (RegExp(r'(telp|phone|hp|npwp|trx|ref|id\s*:)', caseSensitive: false)
        .hasMatch(line)) {
      continue;
    }
    for (final n in _extractCurrencyNumbers(line)) {
      if (n >= 500 && n <= 1000000000) {
        if (best == null || n > best) best = n;
      }
    }
  }
  return best;
}

List<int> _extractCurrencyNumbers(String line) {
  final matches = RegExp(
    r'(?:Rp\.?|IDR)?\s*([0-9]{1,3}(?:[.,][0-9]{3})+|[0-9]{4,9})(?:[.,]00)?',
    caseSensitive: false,
  ).allMatches(line);

  final results = <int>[];
  for (final m in matches) {
    final raw = m.group(1);
    if (raw == null) continue;
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final value = int.tryParse(digits);
    if (value != null && value > 0) {
      results.add(value);
    }
  }
  return results;
}

DateTime? _extractDate(String text) {
  // Format DD/MM/YYYY atau DD-MM-YYYY atau DD/MM/YY
  final dmy = RegExp(r'\b(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{2,4})\b')
      .firstMatch(text);
  if (dmy != null) {
    final d = int.tryParse(dmy.group(1)!);
    final m = int.tryParse(dmy.group(2)!);
    var y = int.tryParse(dmy.group(3)!);
    if (d != null && m != null && y != null) {
      if (y < 100) y += 2000;
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31 && y >= 2000 && y <= 2100) {
        return DateTime(y, m, d);
      }
    }
  }

  // Format YYYY-MM-DD
  final ymd =
      RegExp(r'\b(20\d{2})[\/\-](\d{1,2})[\/\-](\d{1,2})\b').firstMatch(text);
  if (ymd != null) {
    final y = int.tryParse(ymd.group(1)!);
    final m = int.tryParse(ymd.group(2)!);
    final d = int.tryParse(ymd.group(3)!);
    if (y != null && m != null && d != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
      return DateTime(y, m, d);
    }
  }
  return null;
}

String? _inferCategory(String text) {
  final lower = text.toLowerCase();
  if (RegExp(r'(makan|kopi|coffee|cafe|resto|warung|bakery|food|drink|minum)')
      .hasMatch(lower)) {
    return 'Food';
  }
  if (RegExp(r'(indomaret|alfamart|supermarket|mart|swalayan|grocer|belanja)')
      .hasMatch(lower)) {
    return 'Groceries';
  }
  if (RegExp(r'(grab|gojek|bensin|pertamina|spbu|parkir|tol|transport|ojek)')
      .hasMatch(lower)) {
    return 'Transport';
  }
  if (RegExp(r'(listrik|pln|pdam|wifi|internet|pulsa|tagihan|subscription)')
      .hasMatch(lower)) {
    return 'Bills';
  }
  if (RegExp(r'(gaji|salary|bonus|payroll|honor|freelance)').hasMatch(lower)) {
    return 'Salary';
  }
  return null;
}
