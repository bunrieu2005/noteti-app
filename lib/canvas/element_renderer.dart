import 'package:flutter/painting.dart';

import '../geometry/shape_geometry.dart';
import '../geometry/smoothing.dart';
import '../models/element.dart';
import '../models/shape.dart';
import '../models/stroke.dart';
import '../models/stroke_point.dart';
import '../models/text_node.dart';
import '../ui/board_theme.dart';

/// Một đoạn Path liên tục cùng độ dày.
class _PathRun {
  _PathRun(this.path, this.width);

  final Path path;
  final double width;
}

/// Hình học đã dựng sẵn của một nét (Path hoặc chấm tròn).
class _RenderedStroke {
  _RenderedStroke.dot(Offset this.center, this.radius)
      : runs = const <_PathRun>[];
  _RenderedStroke.runs(this.runs)
      : center = null,
        radius = 0;

  final Offset? center;
  final double radius;
  final List<_PathRun> runs;

  void paint(Canvas canvas, Color color) {
    final c = center;
    if (c != null) {
      canvas.drawCircle(c, radius, Paint()..color = color);
      return;
    }
    final paint = ElementRenderer._outlinePaint(color, 1);
    for (final run in runs) {
      paint.strokeWidth = run.width;
      canvas.drawPath(run.path, paint);
    }
  }
}

/// TextPainter đã layout, gắn với màu hiển thị lúc layout.
class _TextLayout {
  _TextLayout(this.painter, this.color);

  final TextPainter painter;
  final Color color;
}

/// Vẽ mọi loại phần tử. Nét vẽ được làm mượt (Catmull-Rom → Bézier bậc 3).
abstract final class ElementRenderer {
  static const double textLineHeight = 1.3;

  /// Cache theo từng phần tử bất biến — chỉ dựng Path / layout chữ 1 lần.
  static final Expando<_RenderedStroke> _strokeCache =
      Expando<_RenderedStroke>('stroke-path');
  static final Expando<_TextLayout> _textCache =
      Expando<_TextLayout>('text-layout');

  static void paintElement(
      Canvas canvas, CanvasElement e, BoardPalette palette) {
    final color = palette.ink(e.color);
    if (e is Stroke) {
      final r = _strokeCache[e] ??=
          _buildStroke(e.points, e.width, e.pressureSensitive);
      r.paint(canvas, color);
    } else if (e is ShapeElement) {
      paintShape(canvas, e, color);
    } else if (e is TextElement) {
      var layout = _textCache[e];
      if (layout == null || layout.color != color) {
        layout = _TextLayout(_layoutText(e.text, e.fontSize, color), color);
        _textCache[e] = layout;
      }
      layout.painter.paint(canvas, Offset(e.x, e.y));
    }
  }

  /// Vẽ nét đang dở (không cache vì điểm thay đổi liên tục).
  static void paintLiveStroke(
    Canvas canvas,
    List<StrokePoint> points, {
    required Color color,
    required double width,
    required bool pressureSensitive,
  }) {
    if (points.isEmpty) return;
    _buildStroke(points, width, pressureSensitive).paint(canvas, color);
  }

  static void paintShape(Canvas canvas, ShapeElement s, Color color) {
    final paint = _outlinePaint(color, s.width);
    final a = Offset(s.x1, s.y1);
    final b = Offset(s.x2, s.y2);
    switch (s.kind) {
      case ShapeKind.rectangle:
        canvas.drawRect(Rect.fromPoints(a, b), paint);
      case ShapeKind.ellipse:
        canvas.drawOval(Rect.fromPoints(a, b), paint);
      case ShapeKind.line:
        canvas.drawLine(a, b, paint);
      case ShapeKind.arrow:
        final h = arrowHead(s.x1, s.y1, s.x2, s.y2, s.width);
        canvas
          ..drawLine(a, b, paint)
          ..drawPath(
            Path()
              ..moveTo(h.leftX, h.leftY)
              ..lineTo(s.x2, s.y2)
              ..lineTo(h.rightX, h.rightY),
            paint,
          );
    }
  }

  static TextStyle textStyle(double fontSize, Color color) =>
      TextStyle(fontSize: fontSize, height: textLineHeight, color: color);

  /// Kích thước khối chữ (đơn vị bảng) để lưu vào [TextElement].
  static Size measureText(String text, double fontSize) {
    final tp = _layoutText(
        text.isEmpty ? ' ' : text, fontSize, const Color(0xFF000000));
    final size = tp.size;
    tp.dispose();
    return size;
  }

  static TextPainter _layoutText(String text, double fontSize, Color color) =>
      TextPainter(
        text: TextSpan(text: text, style: textStyle(fontSize, color)),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout();

  static Paint _outlinePaint(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  static _RenderedStroke _buildStroke(
      List<StrokePoint> points, double width, bool pressureSensitive) {
    if (points.length == 1) {
      final p = points.first;
      final w = Stroke.widthAt(width, p.pressure, pressureSensitive);
      return _RenderedStroke.dot(Offset(p.x, p.y), w / 2);
    }

    final runs = <_PathRun>[];
    late Path path;
    var runWidth = double.nan;
    for (final s in catmullRomToBezier(points)) {
      final w = pressureSensitive
          ? _quantize(Stroke.widthAt(
              width, (s.start.pressure + s.end.pressure) / 2, true))
          : width;
      // Gom các đoạn cùng độ dày vào 1 Path để giảm số lệnh vẽ.
      if (runs.isEmpty || w != runWidth) {
        path = Path()..moveTo(s.start.x, s.start.y);
        runWidth = w;
        runs.add(_PathRun(path, w));
      }
      path.cubicTo(s.control1.x, s.control1.y, s.control2.x, s.control2.y,
          s.end.x, s.end.y);
    }
    return _RenderedStroke.runs(runs);
  }

  /// Làm tròn độ dày theo bước 0.5 để gom được nhiều đoạn chung Path.
  static double _quantize(double w) {
    final q = (w * 2).roundToDouble() / 2;
    return q < 0.5 ? 0.5 : q;
  }
}
