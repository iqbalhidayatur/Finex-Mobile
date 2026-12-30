import 'dart:typed_data';

import 'receipt_image_models.dart';
import 'receipt_image_preprocessor.dart';
import 'receipt_ocr_service_stub.dart'
    if (dart.library.io) 'receipt_ocr_service_mobile.dart'
    if (dart.library.js_interop) 'receipt_ocr_service_web.dart' as impl;

export 'receipt_image_models.dart';

class ReceiptLineItem {
  const ReceiptLineItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.subtotal,
  });

  final String name;
  final int quantity;
  final int unitPrice;
  final int subtotal;

  Map<String, dynamic> toJson() => {
        'name': name,
        'quantity': quantity,
        'unit_price': unitPrice,
        'subtotal': subtotal,
      };
}

class ReceiptScanResult {
  const ReceiptScanResult({
    required this.rawText,
    this.title,
    this.amount,
    this.subtotal,
    this.date,
    this.category,
    this.items = const [],
    this.confidence = 0,
    this.structuralScore = 0,
    this.usedConfig = '',
    this.skewAngleDegrees = 0,
    this.lowConfidenceFields = const <String>{},
  });

  final String rawText;
  final String? title;
  final int? amount;
  final int? subtotal;
  final DateTime? date;
  final String? category;
  final List<ReceiptLineItem> items;
  final double confidence;
  final double structuralScore;
  final String usedConfig;
  final double skewAngleDegrees;
  final Set<String> lowConfidenceFields;

  String? get merchant => title;
  int? get total => amount;

  bool get hasAnyField =>
      (title != null && title!.isNotEmpty) ||
      (amount != null && amount! > 0) ||
      date != null ||
      (category != null && category!.isNotEmpty) ||
      items.isNotEmpty;

  Map<String, dynamic> toJson() {
    String? isoDate;
    if (date != null) {
      final y = date!.year.toString().padLeft(4, '0');
      final m = date!.month.toString().padLeft(2, '0');
      final d = date!.day.toString().padLeft(2, '0');
      isoDate = '$y-$m-$d';
    }

    return {
      if (title != null && title!.isNotEmpty) 'merchant': title,
      if (isoDate != null) 'date': isoDate,
      'items': items.map((e) => e.toJson()).toList(growable: false),
      if (amount != null) 'total': amount,
    };
  }
}

final Map<int, ReceiptScanResult> _ocrCache = <int, ReceiptScanResult>{};

int _hashBytes(Uint8List bytes) {
  var hash = 0x811c9dc5;
  final step = bytes.length > 4096 ? (bytes.length ~/ 2048) : 1;
  for (int i = 0; i < bytes.length; i += step) {
    hash ^= bytes[i];
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  hash ^= bytes.length;
  return hash;
}

/// Memilih atau mengambil foto bon/struk.
Future<PickedReceiptImage?> pickReceiptImage({required bool useCamera}) =>
    impl.pickReceiptImageImpl(useCamera: useCamera);

/// Menjalankan preprocessing gambar di background isolate, lalu menjalankan
/// multi-pass OCR adaptif dan memilih hasil terbaik berdasarkan confidence &
/// validasi struktur dokumen.
Future<ReceiptScanResult> scanReceipt(PickedReceiptImage image) async {
  final cacheKey = _hashBytes(image.bytes);
  final cached = _ocrCache[cacheKey];
  if (cached != null) {
    return cached;
  }

  final variants = await preprocessReceiptImage(image.bytes);

  // Pass 1: Enhanced grayscale + PSM 6 (blok teks seragam, optimal untuk struk).
  final pass1 = await impl.recognizeReceiptBytesImpl(
    variants.enhancedBytes,
    psm: 6,
    configLabel: 'Enhanced | ind+eng | OEM 1 | PSM 6',
  );
  var best = parseReceiptText(
    pass1.text,
    engineConfidence: pass1.confidence,
    usedConfig: pass1.configLabel,
    skewAngleDegrees: variants.skewAngleDegrees,
  );
  var bestScore = _combinedScore(best);

  // Pass 2: Jika confidence rendah atau total belum ditemukan, coba Adaptive
  // Thresholding + PSM 4 (kolom tunggal dengan ukuran font bervariasi).
  if (best.confidence < 72 ||
      best.amount == null ||
      best.structuralScore < 55) {
    final pass2 = await impl.recognizeReceiptBytesImpl(
      variants.binarizedBytes,
      psm: 4,
      configLabel: 'Adaptive | ind+eng | OEM 1 | PSM 4',
    );
    final parsed2 = parseReceiptText(
      pass2.text,
      engineConfidence: pass2.confidence,
      usedConfig: pass2.configLabel,
      skewAngleDegrees: variants.skewAngleDegrees,
    );
    final score2 = _combinedScore(parsed2);
    if (score2 > bestScore) {
      best = parsed2;
      bestScore = score2;
    }
  }

  // Pass 3: Jika masih lemah (mis. teks renggang/tabel), coba PSM 11 (sparse text).
  if (best.confidence < 58 && best.amount == null) {
    final pass3 = await impl.recognizeReceiptBytesImpl(
      variants.enhancedBytes,
      psm: 11,
      configLabel: 'Enhanced | ind+eng | OEM 1 | PSM 11',
    );
    final parsed3 = parseReceiptText(
      pass3.text,
      engineConfidence: pass3.confidence,
      usedConfig: pass3.configLabel,
      skewAngleDegrees: variants.skewAngleDegrees,
    );
    if (_combinedScore(parsed3) > bestScore) {
      best = parsed3;
    }
  }

  if (_ocrCache.length >= 8) {
    _ocrCache.remove(_ocrCache.keys.first);
  }
  _ocrCache[cacheKey] = best;
  return best;
}

double _combinedScore(ReceiptScanResult r) =>
    (r.confidence * 0.5) + (r.structuralScore * 0.5);

/// Mengurai dan menormalisasi teks hasil OCR bon menjadi struktur transaksi.
ReceiptScanResult parseReceiptText(
  String rawText, {
  double engineConfidence = 75.0,
  String usedConfig = 'default',
  double skewAngleDegrees = 0,
}) {
  final lines = rawText
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList(growable: false);

  if (lines.isEmpty) {
    return ReceiptScanResult(
      rawText: rawText,
      confidence: engineConfidence,
      usedConfig: usedConfig,
      skewAngleDegrees: skewAngleDegrees,
      lowConfidenceFields: const {'title', 'amount', 'date'},
    );
  }

  final title = _extractTitle(lines);
  final items = _extractLineItems(lines);
  final subtotal = _extractSubtotal(lines);
  final total = _extractTotal(lines, items: items, subtotal: subtotal);
  final date = _extractDate(rawText);
  final category = _inferCategory(rawText);

  double structure = 0;
  if (title != null) structure += 25;
  if (total != null && total > 0) structure += 40;
  if (date != null) structure += 15;
  if (items.isNotEmpty) structure += 20;

  final lowFields = <String>{};
  if (title == null || engineConfidence < 60) {
    lowFields.add('title');
  }
  if (total == null || engineConfidence < 65) {
    lowFields.add('amount');
  }
  if (date == null) {
    lowFields.add('date');
  }

  return ReceiptScanResult(
    rawText: rawText,
    title: title,
    amount: total,
    subtotal: subtotal,
    date: date,
    category: category,
    items: items,
    confidence: engineConfidence,
    structuralScore: structure,
    usedConfig: usedConfig,
    skewAngleDegrees: skewAngleDegrees,
    lowConfidenceFields: Set.unmodifiable(lowFields),
  );
}

String? _extractTitle(List<String> lines) {
  final skipPattern = RegExp(
    r'^(struk|receipt|nota|invoice|bon|kasir|cashier|tanggal|date|tgl|no\.?|telp|hp|jl\.?|jalan|npwp)\b',
    caseSensitive: false,
  );
  for (final line in lines.take(6)) {
    final cleaned =
        line.replaceAll(RegExp(r'[^a-zA-Z0-9\s&\.\-\/]'), '').trim();
    if (cleaned.length < 3) continue;
    if (RegExp(r'^[0-9\s\.\-\/]+$').hasMatch(cleaned)) continue;
    if (skipPattern.hasMatch(cleaned)) continue;
    return cleaned.length > 40 ? cleaned.substring(0, 40).trim() : cleaned;
  }
  return null;
}

/// Normalisasi token angka yang sering tertukar pada OCR (O->0, I/l->1, S->5, B->8)
/// hanya jika token tersebut memang tampak sebagai nominal/angka.
String _normalizeNumericToken(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return trimmed;
  // Harus mengandung minimal 1 digit agar tidak mengubah kata biasa.
  if (!RegExp(r'[0-9]').hasMatch(trimmed)) return trimmed;

  return trimmed
      .replaceAll('O', '0')
      .replaceAll('o', '0')
      .replaceAll('I', '1')
      .replaceAll('l', '1')
      .replaceAll('|', '1')
      .replaceAll('S', '5')
      .replaceAll('B', '8');
}

List<int> _extractCurrencyNumbers(String line) {
  // Normalisasi simbol mata uang Rupiah yang terpecah/salah baca.
  final normalizedLine = line.replaceAllMapped(
    RegExp(r'(?:Rp\.?|IDR)\s*([0-9OIl|SB.,]+)', caseSensitive: false),
    (m) => 'Rp ${_normalizeNumericToken(m.group(1)!)}',
  );

  final tokenMatches = RegExp(
    r'(?:Rp\.?|IDR)?\s*([0-9OIl|SB]{1,3}(?:[.,][0-9OIl|SB]{3})+(?:[.,]00)?|[0-9OIl|SB]{3,9})',
    caseSensitive: false,
  ).allMatches(normalizedLine);

  final results = <int>[];
  for (final m in tokenMatches) {
    final rawGroup = m.group(1);
    if (rawGroup == null) continue;
    var normalized = _normalizeNumericToken(rawGroup);

    // Hilangkan desimal ,00 atau .00 di akhir.
    normalized = normalized.replaceFirst(RegExp(r'[.,]00$'), '');

    // Pastikan setelah normalisasi hanya tersisa digit dan pemisah ribuan.
    if (!RegExp(r'^[0-9.,]+$').hasMatch(normalized)) continue;

    final digits = normalized.replaceAll(RegExp(r'[^0-9]'), '');
    final value = int.tryParse(digits);
    if (value != null && value > 0) {
      results.add(value);
    }
  }
  return results;
}

int? _extractSubtotal(List<String> lines) {
  final subPattern = RegExp(r'\bsub\s*-?\s*total\b', caseSensitive: false);
  for (final line in lines.reversed) {
    if (subPattern.hasMatch(line)) {
      final nums = _extractCurrencyNumbers(line);
      if (nums.isNotEmpty) return nums.last;
    }
  }
  return null;
}

int? _extractTotal(
  List<String> lines, {
  required List<ReceiptLineItem> items,
  required int? subtotal,
}) {
  final grandTotalPattern = RegExp(
    r'\b(grand\s*total|total\s*bayar|total\s*belanja|total\s*tagihan|total\s*akhir|total)\b',
    caseSensitive: false,
  );
  final amountPattern = RegExp(
    r'\b(jumlah|tagihan|bayar|net\s*amount|amount|nominal)\b',
    caseSensitive: false,
  );
  final excludePattern = RegExp(
    r'\b(sub\s*-?\s*total|kembali|kembalian|change|tunai|cash|debit|qris|ovo|gopay|dana|item|qty|ppn|tax|pajak|diskon|discount)\b',
    caseSensitive: false,
  );

  for (final line in lines.reversed) {
    if (grandTotalPattern.hasMatch(line) && !excludePattern.hasMatch(line)) {
      final nums = _extractCurrencyNumbers(line);
      if (nums.isNotEmpty) return nums.last;
    }
  }

  for (final line in lines.reversed) {
    if (amountPattern.hasMatch(line) && !excludePattern.hasMatch(line)) {
      final nums = _extractCurrencyNumbers(line);
      if (nums.isNotEmpty) return nums.last;
    }
  }

  if (subtotal != null && subtotal > 0) return subtotal;
  if (items.isNotEmpty) {
    final sumItems = items.fold<int>(0, (s, item) => s + item.subtotal);
    if (sumItems > 0) return sumItems;
  }

  // Fallback: cari nominal Rupiah terbesar yang masuk akal.
  int? best;
  for (final line in lines) {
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

List<ReceiptLineItem> _extractLineItems(List<String> lines) {
  final summaryOrMeta = RegExp(
    r'\b(grand\s*total|sub\s*-?\s*total|total|jumlah|tagihan|bayar|kembali|kembalian|change|tunai|cash|debit|qris|ovo|gopay|dana|ppn|tax|pajak|diskon|discount|telp|hp|npwp|kasir|tanggal|tgl|date)\b',
    caseSensitive: false,
  );

  final items = <ReceiptLineItem>[];

  for (final line in lines) {
    if (summaryOrMeta.hasMatch(line)) continue;

    // Pola 1: "Nama Barang  2 x 10.000  20.000" atau "Nama Barang 2x10000 20000"
    final qtyPriceMatch = RegExp(
      r'^(.+?)\s+(\d{1,3})\s*[xX\*@]\s*([0-9OIl|SB.,]+)(?:\s+([0-9OIl|SB.,]+))?$',
    ).firstMatch(line);

    if (qtyPriceMatch != null) {
      final name = qtyPriceMatch.group(1)!.trim();
      final qty = int.tryParse(qtyPriceMatch.group(2)!) ?? 1;
      final unitNums = _extractCurrencyNumbers(qtyPriceMatch.group(3)!);
      final subNums = qtyPriceMatch.group(4) != null
          ? _extractCurrencyNumbers(qtyPriceMatch.group(4)!)
          : const <int>[];

      if (name.length >= 2 && unitNums.isNotEmpty) {
        final unitPrice = unitNums.last;
        final subtotal = subNums.isNotEmpty ? subNums.last : qty * unitPrice;
        items.add(ReceiptLineItem(
          name: name,
          quantity: qty,
          unitPrice: unitPrice,
          subtotal: subtotal,
        ));
        continue;
      }
    }

    // Pola 2: "2x Nama Barang 20.000" atau "2 x Nama Barang 20.000"
    final leadingQtyMatch = RegExp(
      r'^(\d{1,3})\s*[xX\*]\s+(.+?)\s+(?:Rp\.?|IDR)?\s*([0-9OIl|SB.,]{3,})$',
      caseSensitive: false,
    ).firstMatch(line);

    if (leadingQtyMatch != null) {
      final qty = int.tryParse(leadingQtyMatch.group(1)!) ?? 1;
      final name = leadingQtyMatch.group(2)!.trim();
      final subNums = _extractCurrencyNumbers(leadingQtyMatch.group(3)!);
      if (name.length >= 2 && subNums.isNotEmpty && qty > 0) {
        final subtotal = subNums.last;
        items.add(ReceiptLineItem(
          name: name,
          quantity: qty,
          unitPrice: subtotal ~/ qty,
          subtotal: subtotal,
        ));
        continue;
      }
    }

    // Pola 3: "Nama Barang   15.000" (1 baris item dengan harga tunggal di kanan).
    final singlePriceMatch = RegExp(
      r'^([A-Za-z][A-Za-z0-9\s&\.\-\/]{2,35}?)\s+(?:Rp\.?|IDR)?\s*([0-9OIl|SB]{1,3}(?:[.,][0-9OIl|SB]{3})+(?:[.,]00)?)$',
      caseSensitive: false,
    ).firstMatch(line);

    if (singlePriceMatch != null) {
      final name = singlePriceMatch.group(1)!.trim();
      final nums = _extractCurrencyNumbers(singlePriceMatch.group(2)!);
      if (nums.isNotEmpty && nums.last >= 500) {
        final price = nums.last;
        items.add(ReceiptLineItem(
          name: name,
          quantity: 1,
          unitPrice: price,
          subtotal: price,
        ));
      }
    }
  }

  return items;
}

DateTime? _extractDate(String text) {
  // Format DD/MM/YYYY atau DD-MM-YYYY atau DD/MM/YY
  final dmy = RegExp(
    r'\b([0-9OIl|]{1,2})[\/\-]([0-9OIl|]{1,2})[\/\-]([0-9OIl|]{2,4})\b',
  ).firstMatch(text);
  if (dmy != null) {
    final d = int.tryParse(_normalizeNumericToken(dmy.group(1)!));
    final m = int.tryParse(_normalizeNumericToken(dmy.group(2)!));
    var y = int.tryParse(_normalizeNumericToken(dmy.group(3)!));
    if (d != null && m != null && y != null) {
      if (y < 100) y += 2000;
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31 && y >= 2000 && y <= 2100) {
        return DateTime(y, m, d);
      }
    }
  }

  // Format YYYY-MM-DD
  final ymd = RegExp(
    r'\b(20[0-9OIl|]{2})[\/\-]([0-9OIl|]{1,2})[\/\-]([0-9OIl|]{1,2})\b',
  ).firstMatch(text);
  if (ymd != null) {
    final y = int.tryParse(_normalizeNumericToken(ymd.group(1)!));
    final m = int.tryParse(_normalizeNumericToken(ymd.group(2)!));
    final d = int.tryParse(_normalizeNumericToken(ymd.group(3)!));
    if (y != null &&
        m != null &&
        d != null &&
        m >= 1 &&
        m <= 12 &&
        d >= 1 &&
        d <= 31) {
      return DateTime(y, m, d);
    }
  }

  // Format nama bulan: "30 Des 2026" / "30 December 2026"
  const months = <String, int>{
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'mei': 5,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'agu': 8,
    'aug': 8,
    'sep': 9,
    'okt': 10,
    'oct': 10,
    'nov': 11,
    'des': 12,
    'dec': 12,
  };
  final named = RegExp(
    r'\b(\d{1,2})\s+([A-Za-z]{3,9})\s+(20\d{2})\b',
  ).firstMatch(text);
  if (named != null) {
    final d = int.tryParse(named.group(1)!);
    final mName = named.group(2)!.toLowerCase().substring(0, 3);
    final m = months[mName];
    final y = int.tryParse(named.group(3)!);
    if (d != null && m != null && y != null && d >= 1 && d <= 31) {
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
