import 'package:flutter/widgets.dart';

import '../canvas/drawing_controller.dart';

/// Các icon nét của cột công cụ.
enum StrokeGlyph { select, hand, pen, text, terminal, math, character }

/// Icon vẽ bằng nét đều, đầu và góc bo tròn. Bề dày nét tính theo pixel
/// màn hình nên mọi icon đậm nhạt như nhau dù khác cỡ.
class StrokeIcon extends StatelessWidget {
  const StrokeIcon(this.glyph, {super.key, this.size = 20});

  /// Bề dày nét chung (pixel).
  static const double strokeWidth = 1.7;

  final StrokeGlyph glyph;
  final double size;

  /// Icon nét của công cụ; null = công cụ có icon vẽ riêng (tẩy, đường).
  static StrokeGlyph? glyphOf(DrawingTool tool) => switch (tool) {
        DrawingTool.select => StrokeGlyph.select,
        DrawingTool.hand => StrokeGlyph.hand,
        DrawingTool.pen => StrokeGlyph.pen,
        DrawingTool.text => StrokeGlyph.text,
        DrawingTool.code => StrokeGlyph.terminal,
        DrawingTool.shape => StrokeGlyph.math,
        DrawingTool.eraser || DrawingTool.line => null,
      };

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color ?? const Color(0xFF000000);
    return CustomPaint(
      size: Size.square(size),
      painter: _StrokeIconPainter(glyph, color),
    );
  }
}

class _StrokeIconPainter extends CustomPainter {
  _StrokeIconPainter(this.glyph, this.color);

  final StrokeGlyph glyph;
  final Color color;

  /// Hình trong hệ 24×24.
  static Path _path(StrokeGlyph glyph) {
    final p = Path();
    void line(List<double> v, {bool close = false}) {
      p.moveTo(v[0], v[1]);
      for (var i = 2; i < v.length; i += 2) {
        p.lineTo(v[i], v[i + 1]);
      }
      if (close) p.close();
    }

    switch (glyph) {
      case StrokeGlyph.select:
        line([5, 3.5, 19, 11.5, 12.6, 13.2, 9.4, 19.5], close: true);
      case StrokeGlyph.pen:
        line([4, 20, 5.2, 15.4, 16.2, 4.4, 19.6, 7.8, 8.6, 18.8], close: true);
        line([13.6, 7, 17, 10.4]);
      case StrokeGlyph.text:
        line([5, 7.5, 5, 4.5, 19, 4.5, 19, 7.5]);
        line([12, 4.5, 12, 19.5]);
        line([9, 19.5, 15, 19.5]);
      case StrokeGlyph.character:
        // Đầu chibi bè ngang: viền đầu, chân tóc, 2 mắt chấm, miệng ω.
        p.addOval(const Rect.fromLTRB(2.5, 4.5, 21.5, 19.5));
        p.moveTo(3.4, 11);
        p.quadraticBezierTo(12, 6.5, 20.6, 11);
        p.addOval(
            Rect.fromCircle(center: const Offset(8.6, 13.4), radius: 0.7));
        p.addOval(
            Rect.fromCircle(center: const Offset(15.4, 13.4), radius: 0.7));
        p.moveTo(10, 15.6);
        p.quadraticBezierTo(11, 17.2, 12, 15.8);
        p.quadraticBezierTo(13, 17.2, 14, 15.6);
      case StrokeGlyph.terminal:
        p.addRRect(
            RRect.fromLTRBR(2.8, 4.5, 21.2, 19.5, const Radius.circular(2.5)));
        line([7, 9.2, 10, 12, 7, 14.8]);
        line([12.5, 15, 16.5, 15]);
      case StrokeGlyph.math:
        line([
          17.5,
          7,
          17.5,
          4.5,
          6.5,
          4.5,
          12.5,
          12,
          6.5,
          19.5,
          17.5,
          19.5,
          17.5,
          17
        ]);
      case StrokeGlyph.hand:
        // 4 ngón, lòng bàn tay, ngón cái.
        p
          ..moveTo(8, 12)
          ..lineTo(8, 6)
          ..arcToPoint(const Offset(11, 6), radius: const Radius.circular(1.5))
          ..lineTo(11, 11)
          ..moveTo(11, 6)
          ..lineTo(11, 4.5)
          ..arcToPoint(const Offset(14, 4.5),
              radius: const Radius.circular(1.5))
          ..lineTo(14, 11)
          ..moveTo(14, 6)
          ..arcToPoint(const Offset(17, 6), radius: const Radius.circular(1.5))
          ..lineTo(17, 12)
          ..moveTo(17, 8.5)
          ..arcToPoint(const Offset(20, 8.5),
              radius: const Radius.circular(1.5))
          ..lineTo(20, 14.5)
          ..cubicTo(20, 18.5, 17.5, 21, 14, 21)
          ..cubicTo(11, 21, 9.5, 20, 8, 17.8)
          ..lineTo(4.6, 13.4)
          ..cubicTo(3.6, 11.9, 5.6, 10.4, 6.8, 11.7)
          ..lineTo(8, 13);
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    canvas
      ..save()
      ..scale(k)
      ..drawPath(
        _path(glyph),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = StrokeIcon.strokeWidth / k
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_StrokeIconPainter old) =>
      old.glyph != glyph || old.color != color;
}
