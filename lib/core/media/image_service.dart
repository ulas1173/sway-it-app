import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Gorsel boyutunu küçültmek için kullanılan hedef format.
enum UploadFormat {
  /// Modern, visually lossless sıkıştırma. Android 4.0+, iOS 14+ tam destek.
  /// Aynı kalite skorunda JPEG'e göre ~%25-40 daha küçük çıkar.
  webp,

  /// Eski cihaz / iOS <14 fallback. Evrensel destek.
  jpeg,
}

/// Sıkıştırma sonucu: hem sıkıştırılmış bytes hem de boyut/format bilgisi.
class CompressResult {
  const CompressResult({
    required this.bytes,
    required this.format,
    required this.originalBytes,
  });

  final Uint8List bytes;
  final UploadFormat format;
  final int originalBytes;

  int get compressedBytes => bytes.length;

  /// Orijinal boyuta göre tasarruf oranı (%0-100).
  double get savingPercent =>
      originalBytes > 0 ? (1 - compressedBytes / originalBytes) * 100 : 0;

  /// Storage'a yüklenecek MIME tipi.
  String get mimeType =>
      format == UploadFormat.webp ? 'image/webp' : 'image/jpeg';

  /// Storage path için kullanılacak uzantı.
  String get extension => format == UploadFormat.webp ? 'webp' : 'jpg';
}

/// SwayIt uygulama içi görsel sıkıştırma servisi.
///
/// Strateji:
///   1. Görsel zaten küçükse (<= [kMinSizeBytes]) sıkıştırmayı atla.
///   2. WebP'yi dene (Android 4.0+, iOS 14+). Başarısız olursa JPEG'e düş.
///   3. Sıkıştırılmış dosya orijinalden BÜYÜK çıkarsa (double-compression),
///      orijinal bytes'ı geri döndür.
///   4. Çözünürlüğü değiştirme — orijinal boyut (width/height) korunur.
///
/// Kalite değerleri araştırmaya dayalıdır:
///   - WebP 82: human eye threshold, ortalama %65 boyut tasarrufu
///   - JPEG 85: JPEG'in tipping point'i, kalite farkı minimal
class ImageService {
  const ImageService._();

  /// Dosya bu boyutun altındaysa sıkıştırmayı atla (200 KB).
  static const int kMinSizeBytes = 200 * 1024;

  /// WebP kalite parametresi (0-100).
  /// 82: visually lossless threshold — gözle fark edilebilir kayıp yok.
  static const int kWebpQuality = 82;

  /// JPEG kalite parametresi (fallback).
  /// 85: JPEG artifact'lerinin görünür olmaya başladığı eşiğin üstü.
  static const int kJpegQuality = 85;

  /// [file]'ı sıkıştırır ve [CompressResult] döndürür.
  ///
  /// [file]: image_picker veya image_cropper'dan gelen XFile.
  static Future<CompressResult> compress(XFile file) async {
    final originalBytes = await file.readAsBytes();
    final originalSize = originalBytes.length;

    // 1. Küçük dosyalarda sıkıştırmayı atla (çifte sıkıştırma riskini azalt)
    if (originalSize <= kMinSizeBytes) {
      return _passthrough(originalBytes);
    }

    // 2. WebP ile sıkıştırmayı dene
    final webpResult = await _tryWebP(originalBytes, originalSize);
    if (webpResult != null) return webpResult;

    // 3. WebP başarısız olursa JPEG fallback
    final jpegResult = await _tryJpeg(originalBytes, originalSize);
    if (jpegResult != null) return jpegResult;

    // 4. Her iki format da başarısız: orijinali geçir
    return _passthrough(originalBytes);
  }

  // ---------------------------------------------------------------------------
  // Özel yardımcılar
  // ---------------------------------------------------------------------------

  /// WebP sıkıştırmasını dener; başarısız veya daha büyükse null döner.
  static Future<CompressResult?> _tryWebP(
    Uint8List originalBytes,
    int originalSize,
  ) async {
    try {
      final compressed = await FlutterImageCompress.compressWithList(
        originalBytes,
        quality: kWebpQuality,
        format: CompressFormat.webp,
        keepExif: false,
      );

      // Double-compression: sıkıştırılmış ≥ orijinal ise gerek yok
      if (compressed.length >= originalSize) return null;

      return CompressResult(
        bytes: Uint8List.fromList(compressed),
        format: UploadFormat.webp,
        originalBytes: originalSize,
      );
    } catch (_) {
      return null;
    }
  }

  /// JPEG sıkıştırmasını dener; başarısız veya daha büyükse null döner.
  static Future<CompressResult?> _tryJpeg(
    Uint8List originalBytes,
    int originalSize,
  ) async {
    try {
      final compressed = await FlutterImageCompress.compressWithList(
        originalBytes,
        quality: kJpegQuality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );

      if (compressed.length >= originalSize) return null;

      return CompressResult(
        bytes: Uint8List.fromList(compressed),
        format: UploadFormat.jpeg,
        originalBytes: originalSize,
      );
    } catch (_) {
      return null;
    }
  }

  /// Sıkıştırma atlanıyorsa: orijinali JPEG olarak geçir.
  static CompressResult _passthrough(Uint8List bytes) {
    return CompressResult(
      bytes: bytes,
      format: UploadFormat.jpeg,
      originalBytes: bytes.length,
    );
  }
}
