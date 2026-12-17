import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../ui/app_settings.dart';
import 'camera.dart';

/// Lớp nền: lưới chấm / ô vuông bám theo pan & zoom của camera.
class GridPainter extends CustomPainter {
  GridPainter({
    required this.camera,
    required this.background,
    required this.color,
  }) : super(repaint: camera);

  /// Khoảng cách lưới gốc (đơn vị bảng).
  static const double baseSpacing = 28;

  /// Khoảng cách tối thiểu trên màn hình — zoom nhỏ thì giãn lưới gấp đôi.
  static const double _minScreenSpacing = 12;

  final Camera camera;
  final BoardBackground background;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (background == BoardBackground.plain) return;

    var spacing = baseSpacing * camera.scale;
    while (spacing < _minScreenSpacing) {
      spacing *= 2;
    }
    // Dart `%` luôn không âm với số chia dương → lưới khớp gốc tọa độ bảng.
    final startX = camera.offset.dx % spacing;
    final startY = camera.offset.dy % spacing;

    if (background == BoardBackground.dots) {
      final dots = <Offset>[];
      for (var y = startY; y <= size.height; y += spacing) {
        for (var x = startX; x <= size.width; x += spacing) {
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
    for (var x = startX; x <= size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = startY; y <= size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(GridPainter oldDelegate) =>
      oldDelegate.camera != camera ||
      oldDelegate.background != background ||
      oldDelegate.color != color;
}
