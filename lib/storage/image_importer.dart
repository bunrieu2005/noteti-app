import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:pasteboard/pasteboard.dart';

/// Ảnh đã sẵn sàng để chèn: dữ liệu mã hóa + ảnh đã giải mã + kích thước px.
class PreparedImage {
  const PreparedImage(this.bytes, this.image);

  /// Dữ liệu ảnh (PNG / JPEG / WebP) sẽ lưu vào file .noteti.
  final Uint8List bytes;

  /// Ảnh đã giải mã — người gọi chuyển quyền sở hữu cho cache.
  final ui.Image image;

  int get width => image.width;
  int get height => image.height;
}

/// Đọc ảnh từ clipboard / file và chuẩn hóa trước khi chèn vào trang.
abstract final class ImageImporter {
  /// Đuôi file ảnh chọn được trong "Chèn ảnh…".
  static const List<String> extensions = <String>['png', 'jpg', 'jpeg', 'webp'];

  /// Cạnh dài tối đa (px). Ảnh lớn hơn được thu nhỏ 1 lần lúc chèn để file
  /// .noteti và RAM gọn nhẹ (2560 ≈ gấp đôi bề ngang trang).
  static const int maxSide = 2560;

  /// Ảnh trong clipboard (Win+Shift+S...), hoặc null nếu clipboard không có
  /// ảnh / nền tảng không hỗ trợ.
  static Future<Uint8List?> readClipboard() async {
    try {
      final bytes = await Pasteboard.image;
      return bytes == null || bytes.isEmpty ? null : bytes;
    } catch (e) {
      debugPrint('noteti: không đọc được ảnh trong clipboard: $e');
      return null;
    }
  }

  /// Giải mã [bytes]; ảnh có cạnh dài > [maxSide] được thu nhỏ rồi mã hóa
  /// lại thành PNG. Ném [FormatException] nếu không phải ảnh đọc được.
  static Future<PreparedImage> prepare(Uint8List bytes) async {
    final ui.Image full;
    try {
      full = await _decode(bytes);
    } catch (_) {
      throw const FormatException('không đọc được ảnh');
    }
    final longSide = math.max(full.width, full.height);
    if (longSide <= maxSide) return PreparedImage(bytes, full);

    final scale = maxSide / longSide;
    final w = math.max(1, (full.width * scale).round());
    final h = math.max(1, (full.height * scale).round());
    full.dispose();
    final small = await _decode(bytes, width: w, height: h);
    final png = await small.toByteData(format: ui.ImageByteFormat.png);
    if (png == null) {
      small.dispose();
      throw const FormatException('không thu nhỏ được ảnh');
    }
    return PreparedImage(png.buffer.asUint8List(), small);
  }

  static Future<ui.Image> _decode(Uint8List bytes,
      {int? width, int? height}) async {
    final codec = await ui.instantiateImageCodec(bytes,
        targetWidth: width, targetHeight: height);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }
}
