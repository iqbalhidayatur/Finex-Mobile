import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

class PreprocessedReceiptVariants {
  const PreprocessedReceiptVariants({
    required this.enhancedBytes,
    required this.binarizedBytes,
    required this.skewAngleDegrees,
    required this.width,
    required this.height,
  });

  /// Grayscale + deskew + denoise + contrast-enhanced + sharpened PNG.
  final Uint8List enhancedBytes;

  /// Adaptive-thresholded binary PNG untuk kondisi pencahayaan tidak merata.
  final Uint8List binarizedBytes;

  final double skewAngleDegrees;
  final int width;
  final int height;
}

/// Menjalankan seluruh pipeline preprocessing gambar di background isolate
/// (melalui `compute`) agar UI tidak terblokir.
Future<PreprocessedReceiptVariants> preprocessReceiptImage(
  Uint8List rawBytes,
) {
  return compute(_preprocessInIsolate, rawBytes);
}

PreprocessedReceiptVariants _preprocessInIsolate(Uint8List rawBytes) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    return PreprocessedReceiptVariants(
      enhancedBytes: rawBytes,
      binarizedBytes: rawBytes,
      skewAngleDegrees: 0,
      width: 0,
      height: 0,
    );
  }

  // 1. Perbaiki orientasi EXIF & resize dengan mempertahankan rasio aspek.
  var work = img.bakeOrientation(decoded);
  if (work.width > 1400) {
    work = img.copyResize(
      work,
      width: 1400,
      interpolation: img.Interpolation.linear,
    );
  } else if (work.width < 800) {
    work = img.copyResize(
      work,
      width: 1000,
      interpolation: img.Interpolation.cubic,
    );
  }

  // 2. Grayscale untuk menghilangkan gangguan warna.
  work = img.grayscale(work);

  // 3. Estimasi kemiringan (deskew) & koreksi rotasi jika miring >= 1 derajat.
  final skew = _estimateSkewAngle(work);
  if (skew.abs() >= 1.0) {
    work = img.copyRotate(
      work,
      angle: -skew,
      interpolation: img.Interpolation.linear,
    );
  }

  // 4. Noise removal (selective 3x3 median untuk menjaga ketajaman tepi huruf).
  work = _selectiveMedianDenoise(work);

  // 5. Contrast enhancement (percentile stretch 2% - 98%).
  work = _stretchContrast(work);

  // 6. Sharpening ringan untuk memperjelas karakter & angka desimal/titik.
  final enhanced = _sharpenImage(work);

  // 7. Adaptive thresholding berbasis integral image untuk pencahayaan rendah/bayangan.
  final binarized = _adaptiveThreshold(enhanced, radius: 14, offset: 9);

  return PreprocessedReceiptVariants(
    enhancedBytes: Uint8List.fromList(img.encodePng(enhanced)),
    binarizedBytes: Uint8List.fromList(img.encodePng(binarized)),
    skewAngleDegrees: skew,
    width: enhanced.width,
    height: enhanced.height,
  );
}

double _estimateSkewAngle(img.Image gray) {
  final sample = gray.width > 260
      ? img.copyResize(gray,
          width: 260, interpolation: img.Interpolation.nearest)
      : gray;

  double bestAngle = 0;
  double bestVariance = -1;

  for (int deg = -10; deg <= 10; deg += 2) {
    final rotated = deg == 0
        ? sample
        : img.copyRotate(
            sample,
            angle: -deg.toDouble(),
            interpolation: img.Interpolation.nearest,
          );
    final variance = _horizontalProjectionVariance(rotated);
    if (variance > bestVariance) {
      bestVariance = variance;
      bestAngle = deg.toDouble();
    }
  }

  // Fine search +/- 1 derajat di sekitar sudut terbaik.
  final coarseBest = bestAngle;
  for (final delta in const [-1.0, 1.0]) {
    final candidate = coarseBest + delta;
    if (candidate.abs() > 11) continue;
    final rotated = img.copyRotate(
      sample,
      angle: -candidate,
      interpolation: img.Interpolation.nearest,
    );
    final variance = _horizontalProjectionVariance(rotated);
    if (variance > bestVariance) {
      bestVariance = variance;
      bestAngle = candidate;
    }
  }

  return bestAngle;
}

double _horizontalProjectionVariance(img.Image gray) {
  final w = gray.width;
  final h = gray.height;
  if (w == 0 || h == 0) return 0;

  final rowSums = List<double>.filled(h, 0);
  double total = 0;

  for (int y = 0; y < h; y++) {
    double sum = 0;
    for (int x = 0; x < w; x++) {
      final lum = gray.getPixel(x, y).r.toDouble();
      // Hitung intensitas gelap (teks).
      sum += 255.0 - lum;
    }
    rowSums[y] = sum;
    total += sum;
  }

  final mean = total / h;
  double variance = 0;
  for (final s in rowSums) {
    final diff = s - mean;
    variance += diff * diff;
  }
  return variance / h;
}

img.Image _selectiveMedianDenoise(img.Image src) {
  final w = src.width;
  final h = src.height;
  final out = src.clone();
  final window = List<int>.filled(9, 0);

  for (int y = 1; y < h - 1; y++) {
    for (int x = 1; x < w - 1; x++) {
      int k = 0;
      for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
          window[k++] = src.getPixel(x + dx, y + dy).r.toInt();
        }
      }
      window.sort();
      final median = window[4];
      final center = window[4] == src.getPixel(x, y).r.toInt()
          ? median
          : src.getPixel(x, y).r.toInt();
      // Hanya koreksi pixel noise ekstrem agar garis tipis huruf tetap utuh.
      final next = (center - median).abs() > 28 ? median : center;
      out.setPixelRgba(x, y, next, next, next, 255);
    }
  }
  return out;
}

img.Image _stretchContrast(img.Image src) {
  final w = src.width;
  final h = src.height;
  final hist = List<int>.filled(256, 0);
  final total = w * h;
  if (total == 0) return src;

  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      final v = src.getPixel(x, y).r.toInt().clamp(0, 255);
      hist[v]++;
    }
  }

  final lowCut = (total * 0.02).round();
  final highCut = (total * 0.98).round();

  int cumulative = 0;
  int minVal = 0;
  int maxVal = 255;

  for (int i = 0; i < 256; i++) {
    cumulative += hist[i];
    if (cumulative >= lowCut) {
      minVal = i;
      break;
    }
  }

  cumulative = 0;
  for (int i = 0; i < 256; i++) {
    cumulative += hist[i];
    if (cumulative >= highCut) {
      maxVal = i;
      break;
    }
  }

  if (maxVal <= minVal + 10) return src;

  final out = img.Image(width: w, height: h);
  final scale = 255.0 / (maxVal - minVal);

  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      final v = src.getPixel(x, y).r.toInt();
      final stretched = ((v - minVal) * scale).round().clamp(0, 255);
      out.setPixelRgba(x, y, stretched, stretched, stretched, 255);
    }
  }
  return out;
}

img.Image _sharpenImage(img.Image src) {
  final w = src.width;
  final h = src.height;
  final out = src.clone();

  for (int y = 1; y < h - 1; y++) {
    for (int x = 1; x < w - 1; x++) {
      final c = src.getPixel(x, y).r.toInt();
      final n = src.getPixel(x, y - 1).r.toInt();
      final s = src.getPixel(x, y + 1).r.toInt();
      final e = src.getPixel(x + 1, y).r.toInt();
      final west = src.getPixel(x - 1, y).r.toInt();
      final sharp = (5 * c - n - s - e - west).clamp(0, 255);
      // Blend 55% original + 45% sharpened agar tidak menimbulkan artefak.
      final blended = (c * 0.55 + sharp * 0.45).round().clamp(0, 255);
      out.setPixelRgba(x, y, blended, blended, blended, 255);
    }
  }
  return out;
}

img.Image _adaptiveThreshold(
  img.Image src, {
  required int radius,
  required int offset,
}) {
  final w = src.width;
  final h = src.height;
  final integral = List<int>.filled((w + 1) * (h + 1), 0);
  final stride = w + 1;

  for (int y = 1; y <= h; y++) {
    int rowSum = 0;
    for (int x = 1; x <= w; x++) {
      rowSum += src.getPixel(x - 1, y - 1).r.toInt();
      integral[y * stride + x] = integral[(y - 1) * stride + x] + rowSum;
    }
  }

  final out = img.Image(width: w, height: h);
  for (int y = 0; y < h; y++) {
    final y1 = math.max(0, y - radius);
    final y2 = math.min(h - 1, y + radius);
    for (int x = 0; x < w; x++) {
      final x1 = math.max(0, x - radius);
      final x2 = math.min(w - 1, x + radius);
      final count = (x2 - x1 + 1) * (y2 - y1 + 1);
      final sum = integral[(y2 + 1) * stride + (x2 + 1)] -
          integral[y1 * stride + (x2 + 1)] -
          integral[(y2 + 1) * stride + x1] +
          integral[y1 * stride + x1];
      final localMean = sum / count;
      final pixel = src.getPixel(x, y).r.toInt();
      final val = pixel < (localMean - offset) ? 0 : 255;
      out.setPixelRgba(x, y, val, val, val, 255);
    }
  }
  return out;
}
