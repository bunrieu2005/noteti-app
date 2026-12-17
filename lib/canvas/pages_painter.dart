import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../ui/app_settings.dart';
import '../ui/board_theme.dart';
import 'grid_painter.dart';
import 'page_layout.dart';

/// Tờ giấy của MỘT trang: bóng, nền, lưới, viền.
///
/// Vẽ trong khung rộng hơn trang [bleed] px mỗi phía để bóng / viền không bị
/// cắt. Chỉ vẽ lại khi kích thước (zoom) hoặc theme / kiểu lưới đổi — cuộn
/// trang chỉ dời layer, không gọi [paint].
class PageSheetPainter extends CustomPainter {
  const PageSheetPainter({
    required this.palette,
    required this.background,
    required this.bleed,
  });

  final BoardPalette palette;
  final BoardBackground background;
  final double bleed;

  /// Khoảng chừa quanh trang đủ chứa bóng + viền của [palette].
  static double bleedOf(BoardPalette palette) => (math.max(
              palette.pageShadowOffset.dx.abs(),
              palette.pageShadowOffset.dy.abs()) +
          palette.pageShadowBlur +
          palette.pageBorderWidth +
          2)
      .ceilToDouble();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
        bleed, bleed, size.width - 2 * bleed, size.height - 2 * bleed);
    if (rect.isEmpty) return;
    paintPage(
      canvas,
      rect,
      scale: rect.width / PageLayout.pageWidth,
      palette: palette,
      background: background,
    );
  }

  /// Một trang tại [rect] (tọa độ của [canvas]); lưới chỉ vẽ trong [clip].
  static void paintPage(
    Canvas canvas,
    Rect rect, {
    required double scale,
    required BoardPalette palette,
    required BoardBackground background,
    Rect? clip,
    bool decorate = true,
  }) {
    if (decorate && palette.pageShadow.a > 0) {
      final shadow = Paint()..color = palette.pageShadow;
      if (palette.pageShadowBlur > 0) {
        shadow.maskFilter =
            MaskFilter.blur(BlurStyle.normal, palette.pageShadowBlur / 2);
      }
      canvas.drawRect(rect.shift(palette.pageShadowOffset), shadow);
    }
    canvas.drawRect(rect, Paint()..color = palette.background);
    GridPainter.paint(
      canvas,
      area: clip == null ? rect : rect.intersect(clip),
      origin: rect.topLeft,
      scale: scale,
      background: background,
      color: palette.grid,
    );
    if (decorate && palette.pageBorderWidth > 0 && palette.pageBorder.a > 0) {
      final w = palette.pageBorderWidth;
      canvas.drawRect(
        rect.inflate(w / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..color = palette.pageBorder,
      );
    }
  }

  @override
  bool shouldRepaint(PageSheetPainter oldDelegate) =>
      oldDelegate.palette != palette ||
      oldDelegate.background != background ||
      oldDelegate.bleed != bleed;
}
