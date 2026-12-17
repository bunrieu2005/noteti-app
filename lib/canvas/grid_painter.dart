import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../ui/app_settings.dart';

/// Lưới chấm / ô vuông của một trang giấy.
abstract final class GridPainter {
  /// Khoảng cách lưới gốc (đơn vị trang).
  static const double baseSpacing = 28;

  /// Khoảng cách tối thiểu trên màn hình — zoom nhỏ thì giãn lưới gấp đôi.
  static const double _minScreenSpacing = 12;

  /// Vẽ lưới trong [area] (tọa độ của [canvas]); các đường đi qua [origin]
  /// (góc trang) để lưới mỗi trang luôn giống nhau. [scale] = pixel / đơn vị.
  static void paint(
    Canvas canvas, {
    required Rect area,
    required Offset origin,
    required double scale,
    required BoardBackground background,
    required Color color,
  }) {
    if (background == BoardBackground.plain || area.isEmpty) return;

    var spacing = baseSpacing * scale;
    while (spacing < _minScreenSpacing) {
      spacing *= 2;
    }
    // Đường lưới đầu tiên ≥ mép trái/trên của [area], khớp với [origin].
    double first(double edge, double o) => edge + (o - edge) % spacing;
    final startX = first(area.left, origin.dx);
    final startY = first(area.top, origin.dy);

    if (background == BoardBackground.dots) {
      final dots = <Offset>[];
      for (var y = startY; y <= area.bottom; y += spacing) {
        for (var x = startX; x <= area.right; x += spacing) {
          dots.add(Offset(x, y));
        }
      }
      canvas.drawPoints(
        ui.PointMode.points,
        dots,
        Paint()
          ..color = color
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    final paint = Paint()
      ..color = color.withValues(alpha: color.a * 0.6)
      ..strokeWidth = 1;
    for (var x = startX; x <= area.right; x += spacing) {
      canvas.drawLine(Offset(x, area.top), Offset(x, area.bottom), paint);
    }
    for (var y = startY; y <= area.bottom; y += spacing) {
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), paint);
    }
  }
}
