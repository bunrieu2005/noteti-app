import 'dart:math' as math;

import '../models/array_element.dart';
import '../models/element.dart';
import '../models/math_stamp.dart';
import '../models/shape.dart';
import '../models/stroke.dart';
import '../models/stroke_point.dart';
import 'bounds.dart';
import 'rdp.dart';

// Ngưỡng nhận diện Array.
const double _minFrameAspect = 1.2; // khung nằm ngang: rộng ≥ 1.2 × cao
const double _maxDividerTiltDeg = 15; // vạch dọc lệch ≤ 15°
const double _edgeToleranceRatio = 0.25; // đầu vạch cách cạnh ≤ 25% chiều cao
const double _sideMarginRatio = 0.04; // vạch không được sát mép trái/phải
const double _straightToleranceRatio = 0.06; // nét tay "đủ thẳng" (RDP)

/// Kết quả gộp: thay các phần tử [indices] bằng [result], đặt tại vị trí
/// của khung ([anchor]).
class ArrayMerge {
  const ArrayMerge({
    required this.indices,
    required this.anchor,
    required this.result,
  });

  final List<int> indices;
  final int anchor;
  final ArrayElement result;
}

/// Mẫu "Hình chữ nhật" / "Hình vuông" cơ bản (khung ôm sát hình) — làm
/// khung Array được như hình chữ nhật vẽ tay.
const Set<String> arrayFrameStamps = {'basic-rectangle', 'basic-square'};

/// Khung (chưa nới theo độ dày) nếu [e] có thể làm khung Array:
/// hình chữ nhật nằm ngang (nét liền) hoặc một Array có sẵn.
Bounds? arrayFrameOf(CanvasElement e) {
  if (e is ArrayElement) return Bounds(e.x, e.y, e.right, e.bottom);
  final Bounds b;
  if (e is ShapeElement && e.kind == ShapeKind.rectangle) {
    b = Bounds.fromSegment(e.x1, e.y1, e.x2, e.y2);
  } else if (e is MathStampElement &&
      !e.dashed &&
      arrayFrameStamps.contains(e.stampId)) {
    b = Bounds(e.x, e.y, e.x + e.width, e.y + e.height);
  } else {
    return null;
  }
  final w = b.right - b.left;
  final h = b.bottom - b.top;
  if (h > 0 && w >= h * _minFrameAspect) return b;
  return null;
}

/// Hoành độ (tại giữa chiều cao khung) nếu [e] là vạch dọc hợp lệ của [frame]:
/// gần thẳng đứng, hai đầu chạm gần (hoặc cắt qua) cạnh trên & cạnh dưới.
double? dividerXFor(CanvasElement e, Bounds frame) {
  if (!e.bounds.overlaps(frame)) return null;
  final seg = _straightSegment(e);
  if (seg == null) return null;

  var (ax, ay, bx, by) = seg;
  if (ay > by) (ax, ay, bx, by) = (bx, by, ax, ay); // a = đầu trên
  final dy = by - ay;
  if (dy <= 0) return null;
  if ((bx - ax).abs() > dy * math.tan(_maxDividerTiltDeg * math.pi / 180)) {
    return null;
  }

  final h = frame.bottom - frame.top;
  final w = frame.right - frame.left;
  final tol = h * _edgeToleranceRatio;
  if (ay > frame.top + tol || ay < frame.top - h) return null;
  if (by < frame.bottom - tol || by > frame.bottom + h) return null;

  final midY = (frame.top + frame.bottom) / 2;
  final x = ax + (midY - ay) / dy * (bx - ax);
  final margin = w * _sideMarginRatio;
  if (x <= frame.left + margin || x >= frame.right - margin) return null;
  return x;
}

/// Tìm phép gộp Array sau khi phần tử [newIndex] vừa được thêm.
///
/// - Phần tử mới là vạch dọc cắt qua một khung → gộp khung đó.
/// - Phần tử mới là khung chữ nhật → gộp các vạch dọc có sẵn cắt qua nó.
ArrayMerge? findArrayMerge(List<CanvasElement> elements, int newIndex) {
  final added = elements[newIndex];

  for (var i = elements.length - 1; i >= 0; i--) {
    if (i == newIndex) continue;
    final frame = arrayFrameOf(elements[i]);
    if (frame != null && dividerXFor(added, frame) != null) {
      return _merge(elements, i, frame);
    }
  }

  final frame = arrayFrameOf(added);
  if (frame != null && added is! ArrayElement) {
    return _merge(elements, newIndex, frame);
  }
  return null;
}

ArrayMerge? _merge(List<CanvasElement> elements, int frameIndex, Bounds frame) {
  final xs = <double>[];
  final indices = <int>[frameIndex];
  for (var i = 0; i < elements.length; i++) {
    if (i == frameIndex) continue;
    final x = dividerXFor(elements[i], frame);
    if (x != null) {
      xs.add(x);
      indices.add(i);
    }
  }
  if (xs.isEmpty) return null;

  final f = elements[frameIndex];
  final ArrayElement result;
  if (f is ArrayElement) {
    // Mỗi vạch mới tách ô chứa nó: giá trị giữ ở nửa trái, thêm ô trống bên phải.
    final values = List<String>.of(f.values);
    xs.sort((a, b) => b.compareTo(a));
    for (final x in xs) {
      final cell = ((x - f.x) / f.cellWidth).floor().clamp(0, f.cellCount - 1);
      values.insert(cell + 1, '');
    }
    result = f.copyWith(cellWidth: f.width / values.length, values: values);
  } else {
    final count = xs.length + 1;
    result = ArrayElement(
      x: frame.left,
      y: frame.top,
      cellWidth: (frame.right - frame.left) / count,
      height: frame.bottom - frame.top,
      values: List<String>.filled(count, ''),
      color: switch (f) {
        MathStampElement(:final color) => color,
        _ => (f as ShapeElement).color,
      },
      strokeWidth: switch (f) {
        MathStampElement(:final strokeWidth) => strokeWidth,
        _ => (f as ShapeElement).width,
      },
    );
  }
  return ArrayMerge(indices: indices, anchor: frameIndex, result: result);
}

/// Đoạn thẳng đại diện nếu [e] là đường thẳng (công cụ L) hoặc nét tay đủ thẳng.
(double, double, double, double)? _straightSegment(CanvasElement e) {
  if (e is ShapeElement && e.kind == ShapeKind.line && !e.dashed) {
    return (e.x1, e.y1, e.x2, e.y2);
  }
  if (e is Stroke && e.points.length >= 2) {
    final a = e.points.first;
    final b = e.points.last;
    final len =
        math.sqrt((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y));
    if (len == 0) return null;
    final tolerance = math.max(1.5, len * _straightToleranceRatio);
    if (simplifyRdp(e.points, tolerance).length != 2) return null;
    return (a.x, a.y, b.x, b.y);
  }
  return null;
}

/// Các đường gấp khúc của Array (khung + vạch chia) — dùng cho tẩy theo nét.
List<List<StrokePoint>> arrayOutlines(ArrayElement a) => [
      [
        StrokePoint(a.x, a.y),
        StrokePoint(a.right, a.y),
        StrokePoint(a.right, a.bottom),
        StrokePoint(a.x, a.bottom),
        StrokePoint(a.x, a.y),
      ],
      for (var i = 1; i < a.cellCount; i++)
        [
          StrokePoint(a.x + i * a.cellWidth, a.y),
          StrokePoint(a.x + i * a.cellWidth, a.bottom),
        ],
    ];
