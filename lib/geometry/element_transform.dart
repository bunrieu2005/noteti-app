import 'dart:math' as math;

import '../models/algebra/algebra_element.dart';
import '../models/array_element.dart';
import '../models/code_block.dart';
import '../models/element.dart';
import '../models/image_element.dart';
import '../models/math_stamp.dart';
import '../models/shape.dart';
import '../models/sim/sim_element.dart';
import '../models/stroke.dart';
import '../models/stroke_point.dart';
import '../models/text_node.dart';
import 'bounds.dart';

/// Phép biến đổi p' = p × [scale] + (dx, dy) cho mọi loại phần tử
/// (độ dày nét, cỡ chữ, kích thước ô cũng nhân theo [scale]).
CanvasElement transformElement(
    CanvasElement e, double scale, double dx, double dy) {
  double x(double v) => v * scale + dx;
  double y(double v) => v * scale + dy;
  if (e is Stroke) {
    return Stroke(
      points: [
        for (final p in e.points) StrokePoint(x(p.x), y(p.y), p.pressure)
      ],
      color: e.color,
      width: e.width * scale,
      pressureSensitive: e.pressureSensitive,
    );
  }
  if (e is ShapeElement) {
    return ShapeElement(
      kind: e.kind,
      x1: x(e.x1),
      y1: y(e.y1),
      x2: x(e.x2),
      y2: y(e.y2),
      color: e.color,
      width: e.width * scale,
      dashed: e.dashed,
      startArrow: e.startArrow,
    );
  }
  if (e is TextElement) {
    return TextElement(
      x: x(e.x),
      y: y(e.y),
      text: e.text,
      fontSize: e.fontSize * scale,
      color: e.color,
      width: e.width * scale,
      height: e.height * scale,
      font: e.font,
      boxWidth: e.boxWidth == null ? null : e.boxWidth! * scale,
    );
  }
  if (e is SimElement) {
    // Ô to / nhỏ theo [scale]; mọi kích thước khác tính theo cạnh ô.
    return e.moveTo(x(e.x), y(e.y)).withCell(e.cell * scale);
  }
  if (e is CodeBlockElement) {
    return e.copyWith(
      x: x(e.x),
      y: y(e.y),
      fontSize: e.fontSize * scale,
      width: e.width * scale,
      height: e.height * scale,
      boxWidth: e.boxWidth == null ? null : e.boxWidth! * scale,
    );
  }
  if (e is ArrayElement) {
    return ArrayElement(
      x: x(e.x),
      y: y(e.y),
      cellWidth: e.cellWidth * scale,
      height: e.height * scale,
      values: e.values,
      color: e.color,
      strokeWidth: e.strokeWidth * scale,
    );
  }
  if (e is MathStampElement) {
    // Khác với kéo tay nắm (giữ độ dày nét): ở đây cả nội dung thu nhỏ
    // đều nên nét cũng thu theo.
    return e.copyWith(
      x: x(e.x),
      y: y(e.y),
      width: e.width * scale,
      height: e.height * scale,
      strokeWidth: e.strokeWidth * scale,
    );
  }
  if (e is AlgebraElement) {
    // Bố cục / cỡ chữ tính theo khung nên co khung là đủ.
    return e.withFrame(x(e.x), y(e.y), e.width * scale, e.height * scale);
  }
  if (e is ImageElement) {
    return e.copyWith(
      x: x(e.x),
      y: y(e.y),
      width: e.width * scale,
      height: e.height * scale,
    );
  }
  throw ArgumentError('Không hỗ trợ biến đổi ${e.runtimeType}');
}

/// Khung bao chung của các phần tử, null nếu danh sách rỗng.
Bounds? unionBounds(Iterable<CanvasElement> elements) {
  Bounds? u;
  for (final e in elements) {
    final b = e.bounds;
    u = u == null
        ? b
        : Bounds(math.min(u.left, b.left), math.min(u.top, b.top),
            math.max(u.right, b.right), math.max(u.bottom, b.bottom));
  }
  return u;
}

/// Đưa nội dung vào khung [width] × [height]: dịch về góc trên-trái (cách lề
/// [margin]) và thu nhỏ đều nếu lớn hơn khung — không bao giờ phóng to.
List<CanvasElement> fitIntoBox(
  List<CanvasElement> elements, {
  required double width,
  required double height,
  double margin = 40,
}) {
  final b = unionBounds(elements);
  if (b == null) return <CanvasElement>[];
  final w = math.max(1.0, b.right - b.left);
  final h = math.max(1.0, b.bottom - b.top);
  final scale = math.min(
      1.0, math.min((width - 2 * margin) / w, (height - 2 * margin) / h));
  final dx = margin - b.left * scale;
  final dy = margin - b.top * scale;
  if (scale == 1 && dx == 0 && dy == 0) return List.of(elements);
  return [for (final e in elements) transformElement(e, scale, dx, dy)];
}
