import 'dart:math' as math;

import '../models/shape.dart';
import '../models/stroke_point.dart';

/// Chiều dài cánh mũi tên theo độ dày nét.
double arrowHeadLength(double width) => math.max(12.0, width * 4);

/// Hai đầu cánh của mũi tên (đỉnh là điểm cuối x2, y2).
class ArrowHead {
  const ArrowHead(this.leftX, this.leftY, this.rightX, this.rightY);

  final double leftX;
  final double leftY;
  final double rightX;
  final double rightY;
}

ArrowHead arrowHead(
    double x1, double y1, double x2, double y2, double width) {
  final dx = x2 - x1;
  final dy = y2 - y1;
  final len = math.sqrt(dx * dx + dy * dy);
  final angle = math.atan2(dy, dx);
  final l = math.min(arrowHeadLength(width), len * 0.6);
  const spread = math.pi / 7;
  return ArrowHead(
    x2 - l * math.cos(angle - spread),
    y2 - l * math.sin(angle - spread),
    x2 - l * math.cos(angle + spread),
    y2 - l * math.sin(angle + spread),
  );
}

/// Bước bắt góc khi giữ Shift vẽ đường: 15° → 0°, 30°, 45°, 60°, 90°…
const double lineSnapStep = math.pi / 12;

/// Giữ Shift khi kéo hình:
/// - chữ nhật / elip → hình vuông / hình tròn;
/// - đường thẳng / mũi tên → bắt góc theo bội số [lineSnapStep] (15°).
(double, double) constrainShapeEnd(
    ShapeKind kind, double x1, double y1, double x2, double y2) {
  final dx = x2 - x1;
  final dy = y2 - y1;
  switch (kind) {
    case ShapeKind.rectangle:
    case ShapeKind.ellipse:
      final side = math.max(dx.abs(), dy.abs());
      return (x1 + side * (dx < 0 ? -1 : 1), y1 + side * (dy < 0 ? -1 : 1));
    case ShapeKind.line:
    case ShapeKind.arrow:
      const step = lineSnapStep;
      final len = math.sqrt(dx * dx + dy * dy);
      final angle = (math.atan2(dy, dx) / step).roundToDouble() * step;
      return (x1 + len * math.cos(angle), y1 + len * math.sin(angle));
  }
}

/// Các đường gấp khúc mô tả viền hình — dùng cho tẩy theo nét.
List<List<StrokePoint>> shapeOutlines(ShapeElement s,
    {int ellipseSegments = 48}) {
  switch (s.kind) {
    case ShapeKind.rectangle:
      return [
        [
          StrokePoint(s.x1, s.y1),
          StrokePoint(s.x2, s.y1),
          StrokePoint(s.x2, s.y2),
          StrokePoint(s.x1, s.y2),
          StrokePoint(s.x1, s.y1),
        ]
      ];
    case ShapeKind.ellipse:
      final cx = (s.x1 + s.x2) / 2;
      final cy = (s.y1 + s.y2) / 2;
      final rx = (s.x2 - s.x1).abs() / 2;
      final ry = (s.y2 - s.y1).abs() / 2;
      return [
        [
          for (var i = 0; i <= ellipseSegments; i++)
            StrokePoint(
              cx + rx * math.cos(2 * math.pi * i / ellipseSegments),
              cy + ry * math.sin(2 * math.pi * i / ellipseSegments),
            ),
        ]
      ];
    case ShapeKind.line:
      return [
        [StrokePoint(s.x1, s.y1), StrokePoint(s.x2, s.y2)]
      ];
    case ShapeKind.arrow:
      final h = arrowHead(s.x1, s.y1, s.x2, s.y2, s.width);
      final t = arrowHead(s.x2, s.y2, s.x1, s.y1, s.width);
      return [
        [StrokePoint(s.x1, s.y1), StrokePoint(s.x2, s.y2)],
        [
          StrokePoint(h.leftX, h.leftY),
          StrokePoint(s.x2, s.y2),
          StrokePoint(h.rightX, h.rightY),
        ],
        if (s.startArrow)
          [
            StrokePoint(t.leftX, t.leftY),
            StrokePoint(s.x1, s.y1),
            StrokePoint(t.rightX, t.rightY),
          ],
      ];
  }
}

/// Khung kéo vẽ một hình cơ bản từ góc ([x1], [y1]) tới ([x2], [y2]).
///
/// [aspect] (rộng / cao) khác null → giữ đúng tỉ lệ đó, lấy theo chiều kéo
/// xa hơn; khung luôn nằm về phía con trỏ so với điểm bắt đầu.
({double x, double y, double width, double height}) dragBox(
    double x1, double y1, double x2, double y2,
    {double? aspect}) {
  var w = (x2 - x1).abs();
  var h = (y2 - y1).abs();
  if (aspect != null && aspect > 0) {
    if (w >= h * aspect) {
      h = w / aspect;
    } else {
      w = h * aspect;
    }
  }
  return (
    x: x2 < x1 ? x1 - w : x1,
    y: y2 < y1 ? y1 - h : y1,
    width: w,
    height: h,
  );
}
