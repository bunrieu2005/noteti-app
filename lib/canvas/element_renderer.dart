import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../geometry/shape_geometry.dart';
import '../geometry/smoothing.dart';
import '../models/algebra/algebra_element.dart';
import '../models/array_element.dart';
import '../models/code_block.dart';
import '../models/element.dart';
import '../models/image_element.dart';
import '../models/math_stamp.dart';
import '../models/sim/sim_element.dart';
import '../models/shape.dart';
import '../models/stroke.dart';
import '../models/stroke_point.dart';
import '../models/text_node.dart';
import '../ui/board_theme.dart';
import 'algebra_renderer.dart';
import 'code_block_renderer.dart';
import 'image_cache.dart';
import 'page_layout.dart';
import 'sim_renderer.dart';
import 'stamp_renderer.dart';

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

/// Chữ đã layout của một Array (giá trị từng ô + chỉ số).
class _ArrayLayout {
  _ArrayLayout(this.color, this.values, this.indices);

  final Color color;
  final List<TextPainter?> values;
  final List<TextPainter> indices;
}

/// Vẽ mọi loại phần tử. Nét vẽ được làm mượt (Catmull-Rom → Bézier bậc 3).
abstract final class ElementRenderer {
  static const double textLineHeight = 1.3;

  /// Cache theo từng phần tử bất biến — chỉ dựng Path / layout chữ 1 lần.
  static final Expando<_RenderedStroke> _strokeCache =
      Expando<_RenderedStroke>('stroke-path');
  static final Expando<_TextLayout> _textCache =
      Expando<_TextLayout>('text-layout');
  static final Expando<_ArrayLayout> _arrayCache =
      Expando<_ArrayLayout>('array-layout');

  /// Vẽ cả danh sách theo đúng thứ tự lớp: ảnh ở lớp dưới cùng, rồi tới
  /// khối code, đối tượng mô phỏng, sau đó mọi phần tử khác theo thứ tự
  /// trong danh sách — viết / khoanh luôn đè lên ảnh, code và mô phỏng.
  ///
  /// [hiddenIndex]: phần tử đang sửa (ô nhập chữ hiển thị thay) — bỏ qua.
  /// [cellArrayIndex] / [hiddenCell]: ô Array / ô mô phỏng đang sửa — ẩn
  /// giá trị ô đó.
  static void paintAll(
    Canvas canvas,
    List<CanvasElement> elements,
    BoardPalette palette, {
    bool showIndices = false,
    int? hiddenIndex,
    int? cellArrayIndex,
    int? hiddenCell,
  }) {
    for (final e in elements) {
      if (e is ImageElement) paintImage(canvas, e, palette);
    }
    for (var i = 0; i < elements.length; i++) {
      final e = elements[i];
      if (e is CodeBlockElement && i != hiddenIndex) {
        CodeBlockRenderer.paint(canvas, e, palette.code);
      }
    }
    for (var i = 0; i < elements.length; i++) {
      final e = elements[i];
      if (e is SimElement) {
        SimRenderer.paint(canvas, e, palette.sim,
            hiddenCell: i == cellArrayIndex ? hiddenCell : null);
      }
    }
    // Đối tượng Đại số: dưới lớp bút (ghi chú tay đè lên được).
    for (var i = 0; i < elements.length; i++) {
      final e = elements[i];
      if (e is AlgebraElement) {
        AlgebraRenderer.paint(canvas, e, palette,
            hiddenSlot: i == cellArrayIndex ? hiddenCell : null);
      }
    }
    for (var i = 0; i < elements.length; i++) {
      final e = elements[i];
      if (e is ImageElement ||
          e is CodeBlockElement ||
          e is SimElement ||
          e is AlgebraElement ||
          i == hiddenIndex) {
        continue;
      }
      paintElement(
        canvas,
        e,
        palette,
        showIndices: showIndices,
        hiddenCell: i == cellArrayIndex ? hiddenCell : null,
      );
    }
  }

  /// Ảnh từ cache đã giải mã; chưa giải mã xong → ô chờ nhạt.
  static void paintImage(Canvas canvas, ImageElement e, BoardPalette palette) {
    final dst = Rect.fromLTWH(e.x, e.y, e.width, e.height);
    final image = ImageDecodeCache.get(e);
    if (image == null) {
      canvas.drawRect(
          dst, Paint()..color = palette.grid.withValues(alpha: 0.35));
      return;
    }
    final src =
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..isAntiAlias = true;
    if (e.quarterTurns == 0) {
      canvas.drawImageRect(image, src, dst, paint);
      return;
    }
    // Xoay quanh tâm khung; khung trước khi xoay đổi chỗ rộng ↔ cao.
    canvas
      ..save()
      ..translate(dst.center.dx, dst.center.dy)
      ..rotate(e.quarterTurns * math.pi / 2)
      ..drawImageRect(
        image,
        src,
        Rect.fromCenter(
          center: Offset.zero,
          width: e.isSideways ? e.height : e.width,
          height: e.isSideways ? e.width : e.height,
        ),
        paint,
      )
      ..restore();
  }

  static void paintElement(
    Canvas canvas,
    CanvasElement e,
    BoardPalette palette, {
    bool showIndices = false,
    int? hiddenCell,
  }) {
    if (e is ImageElement) {
      paintImage(canvas, e, palette);
      return;
    }
    if (e is CodeBlockElement) {
      CodeBlockRenderer.paint(canvas, e, palette.code);
      return;
    }
    if (e is SimElement) {
      SimRenderer.paint(canvas, e, palette.sim);
      return;
    }
    if (e is AlgebraElement) {
      AlgebraRenderer.paint(canvas, e, palette);
      return;
    }
    final color = palette.ink(e.color);
    if (e is MathStampElement) {
      StampRenderer.paint(canvas, e, color);
    } else if (e is ArrayElement) {
      paintArray(canvas, e, color,
          showIndices: showIndices, hiddenCell: hiddenCell);
    } else if (e is Stroke) {
      final r = _strokeCache[e] ??=
          _buildStroke(e.points, e.width, e.pressureSensitive);
      r.paint(canvas, color);
    } else if (e is ShapeElement) {
      paintShape(canvas, e, color);
    } else if (e is TextElement) {
      var layout = _textCache[e];
      if (layout == null || layout.color != color) {
        layout = _TextLayout(
          _layoutText(e.text, e.fontSize, color,
              font: e.font,
              maxWidth: textWrapWidth(e.x, e.fontSize, e.boxWidth)),
          color,
        );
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
    final body = switch (s.kind) {
      ShapeKind.rectangle => Path()..addRect(Rect.fromPoints(a, b)),
      ShapeKind.ellipse => Path()..addOval(Rect.fromPoints(a, b)),
      _ => Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy),
    };
    if (s.dashed) {
      // Gạch đầu bằng để khe hở rõ ràng ở mọi độ dày.
      canvas.drawPath(
          dashPath(body, dash: math.max(6, s.width * 3), gap: math.max(5, s.width * 2.2)),
          Paint()
            ..color = paint.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = s.width
            ..strokeCap = StrokeCap.butt
            ..isAntiAlias = true);
    } else {
      canvas.drawPath(body, paint);
    }
    if (s.kind == ShapeKind.arrow) {
      void head(double x1, double y1, double x2, double y2) {
        final h = arrowHead(x1, y1, x2, y2, s.width);
        canvas.drawPath(
          Path()
            ..moveTo(h.leftX, h.leftY)
            ..lineTo(x2, y2)
            ..lineTo(h.rightX, h.rightY),
          paint,
        );
      }

      head(s.x1, s.y1, s.x2, s.y2);
      if (s.startArrow) head(s.x2, s.y2, s.x1, s.y1);
    }
  }

  /// Cắt [source] thành các gạch dài [dash], cách nhau [gap].
  static Path dashPath(Path source, {required double dash, required double gap}) {
    final out = Path();
    for (final metric in source.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        out.addPath(
            metric.extractPath(d, math.min(d + dash, metric.length)),
            Offset.zero);
      }
    }
    return out;
  }

  /// Array: khung, vạch chia, giá trị căn giữa ô, chỉ số nhỏ bên dưới.
  static void paintArray(
    Canvas canvas,
    ArrayElement a,
    Color color, {
    bool showIndices = false,
    int? hiddenCell,
  }) {
    final paint = _outlinePaint(color, a.strokeWidth);
    canvas.drawRect(Rect.fromLTWH(a.x, a.y, a.width, a.height), paint);
    for (var i = 1; i < a.cellCount; i++) {
      final x = a.x + i * a.cellWidth;
      canvas.drawLine(Offset(x, a.y), Offset(x, a.bottom), paint);
    }

    var layout = _arrayCache[a];
    if (layout == null || layout.color != color) {
      layout = _layoutArray(a, color);
      _arrayCache[a] = layout;
    }
    for (var i = 0; i < a.cellCount; i++) {
      final cellLeft = a.x + i * a.cellWidth;
      final value = layout.values[i];
      if (value != null && i != hiddenCell) {
        value.paint(
          canvas,
          Offset(cellLeft + (a.cellWidth - value.width) / 2,
              a.y + (a.height - value.height) / 2),
        );
      }
      if (showIndices) {
        final label = layout.indices[i];
        label.paint(
          canvas,
          Offset(cellLeft + (a.cellWidth - label.width) / 2,
              a.bottom + a.height * 0.06),
        );
      }
    }
  }

  static _ArrayLayout _layoutArray(ArrayElement a, Color color) {
    final maxTextWidth = a.cellWidth * 0.9;
    final values = <TextPainter?>[
      for (final v in a.values)
        if (v.isEmpty)
          null
        else
          () {
            final tp = _layoutText(v, a.fontSize, color);
            if (tp.width <= maxTextWidth) return tp;
            // Giá trị dài → thu nhỏ chữ cho vừa ô.
            final fitted =
                _layoutText(v, a.fontSize * maxTextWidth / tp.width, color);
            tp.dispose();
            return fitted;
          }(),
    ];
    final indexColor = color.withValues(alpha: color.a * 0.55);
    final indices = <TextPainter>[
      for (var i = 0; i < a.cellCount; i++)
        _layoutText('$i', a.height * 0.25, indexColor),
    ];
    return _ArrayLayout(color, values, indices);
  }

  /// Khoảng chừa ở lề phải trang: chữ tự xuống dòng trước mép này.
  static const double textRightPadding = 24;

  /// Bề rộng xuống dòng của khối chữ bắt đầu tại [x] (đơn vị trang): khung
  /// cố định [boxWidth] nếu có, nếu không thì tới lề phải trang; không hẹp
  /// hơn 2 chữ (chữ đặt sát mép phải).
  static double textWrapWidth(double x, double fontSize, [double? boxWidth]) =>
      math.max(fontSize * 2,
          boxWidth ?? PageLayout.pageWidth - textRightPadding - x);

  /// Họ font + font dự phòng cho từng [TextFont].
  ///
  /// File .ttf của Be Vietnam Pro / Patrick Hand đặt trong assets/fonts/
  /// (xem pubspec.yaml). Chưa có file → dùng font hệ thống gần giống nhất.
  static (String, List<String>) fontFamilyOf(TextFont font) => switch (font) {
        TextFont.sans => (
            'Be Vietnam Pro',
            const <String>['Segoe UI', 'Roboto', 'Helvetica Neue', 'Arial'],
          ),
        TextFont.hand => (
            'Patrick Hand',
            const <String>['Segoe Print', 'Comic Sans MS', 'Segoe UI'],
          ),
        TextFont.mono => (
            'Consolas',
            const <String>[
              'Cascadia Mono',
              'Menlo',
              'Courier New',
              'monospace'
            ],
          ),
      };

  static TextStyle textStyle(double fontSize, Color color,
      {TextFont font = TextFont.sans}) {
    final (family, fallback) = fontFamilyOf(font);
    return TextStyle(
      fontSize: fontSize,
      height: textLineHeight,
      color: color,
      fontFamily: family,
      fontFamilyFallback: fallback,
    );
  }

  /// Kích thước khối chữ (đơn vị bảng) để lưu vào [TextElement]: xuống dòng
  /// khi vượt [maxWidth]; bề rộng = dòng dài nhất.
  static Size measureText(String text, double fontSize,
      {TextFont font = TextFont.sans, double maxWidth = double.infinity}) {
    final tp = _layoutText(
        text.isEmpty ? ' ' : text, fontSize, const Color(0xFF000000),
        font: font, maxWidth: maxWidth);
    final size = tp.size;
    tp.dispose();
    return size;
  }

  /// [t] đo lại sau khi đổi vị trí / kiểu chữ / cỡ chữ / khung (bề rộng
  /// xuống dòng phụ thuộc các giá trị này).
  static TextElement relayoutText(
    TextElement t, {
    double? x,
    double? y,
    TextFont? font,
    double? fontSize,
    double? boxWidth,
  }) {
    final nx = x ?? t.x;
    final nf = font ?? t.font;
    final fs = fontSize ?? t.fontSize;
    final box = boxWidth ?? t.boxWidth;
    final size =
        measureText(t.text, fs, font: nf, maxWidth: textWrapWidth(nx, fs, box));
    return t.copyWith(
      x: nx,
      y: y,
      font: nf,
      fontSize: fs,
      boxWidth: box,
      width: size.width,
      height: size.height,
    );
  }

  static TextPainter _layoutText(String text, double fontSize, Color color,
          {TextFont font = TextFont.sans, double maxWidth = double.infinity}) =>
      TextPainter(
        text:
            TextSpan(text: text, style: textStyle(fontSize, color, font: font)),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
        textWidthBasis: TextWidthBasis.longestLine,
      )..layout(maxWidth: maxWidth);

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
