import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:flutter_finance/data/receipt_image_preprocessor.dart';
import 'package:flutter_finance/data/receipt_ocr_service.dart';

void main() {
  group('parseReceiptText post-processing & structured JSON', () {
    test('extracts merchant, date, line items, and total from clean receipt',
        () {
      const sample = '''
KOPI KENANGAN JAKARTA
Jl. Sudirman No. 10
30/12/2026
Kopi Susu Gula Aren  2 x 18.000  36.000
Roti Bakar Coklat    1 x 14.000  14.000
Subtotal                         50.000
TOTAL BAYAR                      Rp 50.000
''';

      final result = parseReceiptText(sample, engineConfidence: 92);
      expect(result.merchant, 'KOPI KENANGAN JAKARTA');
      expect(result.date, DateTime(2026, 12, 30));
      expect(result.subtotal, 50000);
      expect(result.total, 50000);
      expect(result.category, 'Food');
      expect(result.items.length, 2);
      expect(result.items[0].name, 'Kopi Susu Gula Aren');
      expect(result.items[0].quantity, 2);
      expect(result.items[0].unitPrice, 18000);
      expect(result.items[0].subtotal, 36000);
      expect(result.lowConfidenceFields, isEmpty);

      final json = result.toJson();
      expect(json['merchant'], 'KOPI KENANGAN JAKARTA');
      expect(json['date'], '2026-12-30');
      expect(json['total'], 50000);
      expect((json['items'] as List).length, 2);
    });

    test('corrects O/0, I/1, S/5, B/8 confusion in Rupiah & date tokens', () {
      const noisy = '''
INDOMARET SUDIRMAN
Tanggal: 3O/12/2O26
2x Indomie Goreng Rp 7.OOO
Air Mineral 600ml 1 x 4.5OO 4.5OO
GRAND TOTAL Rp l1.5OO,00
''';

      final result = parseReceiptText(noisy, engineConfidence: 68);
      expect(result.merchant, 'INDOMARET SUDIRMAN');
      expect(result.date, DateTime(2026, 12, 30));
      expect(result.total, 11500);
      expect(result.category, 'Groceries');
    });

    test('handles IDR and comma-formatted Rupiah amounts', () {
      const idrSample = '''
WARUNG MAKAN SEDERHANA
2026-12-29
Nasi Ayam Bakar  125,000.00
Es Teh Manis     15,000.00
TOTAL            IDR 140,000
''';

      final result = parseReceiptText(idrSample, engineConfidence: 85);
      expect(result.date, DateTime(2026, 12, 29));
      expect(result.total, 140000);
      expect(result.items.length, 2);
    });

    test('flags low-confidence fields when engine confidence is poor', () {
      const blurry = '''
STRUK
...
''';
      final result = parseReceiptText(blurry, engineConfidence: 42);
      expect(result.lowConfidenceFields, contains('title'));
      expect(result.lowConfidenceFields, contains('amount'));
      expect(result.lowConfidenceFields, contains('date'));
    });
  });

  group('preprocessReceiptImage', () {
    test('upscales small receipt image and produces enhanced & binary PNGs',
        () async {
      // Simulasikan foto nota kecil (400x300) dengan kontras rendah & miring.
      final small = img.Image(width: 400, height: 300);
      img.fill(small, color: img.ColorRgb8(210, 210, 200));
      img.drawLine(
        small,
        x1: 30,
        y1: 60,
        x2: 350,
        y2: 80,
        color: img.ColorRgb8(90, 90, 90),
        thickness: 4,
      );
      img.drawLine(
        small,
        x1: 30,
        y1: 120,
        x2: 350,
        y2: 140,
        color: img.ColorRgb8(85, 85, 85),
        thickness: 4,
      );

      final rawBytes = Uint8List.fromList(img.encodePng(small));
      final variants = await preprocessReceiptImage(rawBytes);

      expect(variants.enhancedBytes, isNotEmpty);
      expect(variants.binarizedBytes, isNotEmpty);
      expect(variants.width, greaterThanOrEqualTo(1000));
    });
  });
}
