import 'dart:math' as math;

import '../models/shape.dart';
import '../models/stroke.dart';
import '../models/stroke_point.dart';
import 'bounds.dart';
import 'rdp.dart';

// Ngưỡng nhận diện (tỉ lệ theo kích thước nét để không phụ thuộc zoom).
const double _minSize = 8;
const double _closedGapRatio = 0.2; // đầu–cuối cách nhau < 20% đường chéo
const double _closedMinPathRatio = 1.6; // nét khép kín phải đủ dài
const double _lineToleranceRatio = 0.05; // RDP cho đường thẳng
const double _lineMaxPathRatio = 1.15; // chống nét đi ngược / zigzag
const double _snapAngleDeg = 8; // gần ngang/dọc → snap 0° / 90°
const double _cornerToleranceRatio = 0.07; // RDP tìm góc chữ nhật
const double _straightVertexDeg = 150; // góc > 150° coi như thẳng → bỏ
const double _mergeVertexRatio = 0.08; // 2 đỉnh quá gần → gộp
const double _rightAngleToleranceDeg = 25; // góc chữ nhật 90° ± 25°
const double _axisToleranceDeg = 20; // cạnh lệch trục ≤ 20°
const double _ellipseMaxDeviation = 0.09; // độ lệch chuẩn / trung bình bán kính
const double _circleRatio = 0.1; // 2 bán trục chênh < 10% → hình tròn

/// Nhận diện nét tay thành hình chuẩn (thuần toán học, không AI).
///
/// Trả về [ShapeElement] (line / rectangle / ellipse) cùng màu & độ dày với
/// nét gốc, hoặc null nếu không giống hình nào.
ShapeElement? recognizeShape(Stroke stroke) {
  final pts = stroke.points;
  if (pts.length < 2) return null;

  final b = Bounds.fromPoints(pts);
  final w = b.right - b.left;
  final h = b.bottom - b.top;
  final diag = math.sqrt(w * w + h * h);
  if (diag < _minSize) return null;

  ShapeElement make(
          ShapeKind kind, double x1, double y1, double x2, double y2) =>
      ShapeElement(
        kind: kind,
        x1: x1,
        y1: y1,
        x2: x2,
        y2: y2,
        color: stroke.color,
        width: stroke.width,
      );

  final gap = _dist(pts.first, pts.last);
  final pathLength = _pathLength(pts);
  final closed =
      gap <= diag * _closedGapRatio && pathLength >= diag * _closedMinPathRatio;

  if (!closed) {
    final line = _asLine(pts, gap, pathLength);
    if (line == null) return null;
    final (x1, y1, x2, y2) = line;
    return make(ShapeKind.line, x1, y1, x2, y2);
  }

  final rect = _asRectangle(pts, diag);
  if (rect != null) {
    return make(ShapeKind.rectangle, rect.left, rect.top, rect.right,
        rect.bottom);
  }

  if (_isEllipse(pts, b)) {
    var rx = w / 2;
    var ry = h / 2;
    final cx = b.left + rx;
    final cy = b.top + ry;
    if ((rx - ry).abs() / math.max(rx, ry) < _circleRatio) {
      rx = ry = (rx + ry) / 2;
    }
    return make(ShapeKind.ellipse, cx - rx, cy - ry, cx + rx, cy + ry);
  }
  return null;
}

/// Đường thẳng: nét hở, RDP rút còn đúng 2 điểm. Gần ngang/dọc thì snap.
(double, double, double, double)? _asLine(
    List<StrokePoint> pts, double gap, double pathLength) {
  if (gap < _minSize || pathLength > gap * _lineMaxPathRatio) return null;
  if (simplifyRdp(pts, gap * _lineToleranceRatio).length != 2) return null;

  var x1 = pts.first.x;
  var y1 = pts.first.y;
  var x2 = pts.last.x;
  var y2 = pts.last.y;
  final angle =
      math.atan2((y2 - y1).abs(), (x2 - x1).abs()) * 180 / math.pi; // 0..90
  if (angle <= _snapAngleDeg) {
    y1 = y2 = (y1 + y2) / 2;
  } else if (angle >= 90 - _snapAngleDeg) {
    x1 = x2 = (x1 + x2) / 2;
  }
  return (x1, y1, x2, y2);
}

/// Chữ nhật: nét khép kín, đúng 4 góc gần vuông, các cạnh gần song song trục.
Bounds? _asRectangle(List<StrokePoint> pts, double diag) {
  var corners = simplifyRdp(pts, diag * _cornerToleranceRatio);
  // Nét khép kín: điểm cuối ≈ điểm đầu → bỏ điểm cuối.
  if (corners.length > 2 &&
      _dist(corners.first, corners.last) < diag * _closedGapRatio) {
    corners = corners.sublist(0, corners.length - 1);
  }
  corners = _dropStraightVertices(corners, diag * _mergeVertexRatio);
  if (corners.length != 4) return null;

  for (var i = 0; i < 4; i++) {
    final prev = corners[(i + 3) % 4];
    final cur = corners[i];
    final next = corners[(i + 1) % 4];
    if ((_angleAt(prev, cur, next) - 90).abs() > _rightAngleToleranceDeg) {
      return null;
    }
    final edge = math.atan2((next.y - cur.y).abs(), (next.x - cur.x).abs()) *
        180 /
        math.pi;
    if (edge > _axisToleranceDeg && edge < 90 - _axisToleranceDeg) {
      return null;
    }
  }

  // Cạnh chuẩn = trung bình 2 đỉnh mỗi phía.
  final xs = corners.map((p) => p.x).toList()..sort();
  final ys = corners.map((p) => p.y).toList()..sort();
  return Bounds((xs[0] + xs[1]) / 2, (ys[0] + ys[1]) / 2, (xs[2] + xs[3]) / 2,
      (ys[2] + ys[3]) / 2);
}

/// Bỏ (theo vòng) các đỉnh gần như thẳng hàng hoặc quá sát đỉnh kế tiếp.
List<StrokePoint> _dropStraightVertices(
    List<StrokePoint> input, double minEdge) {
  final v = List<StrokePoint>.of(input);
  var changed = true;
  while (changed && v.length > 3) {
    changed = false;
    for (var i = 0; i < v.length; i++) {
      final prev = v[(i - 1 + v.length) % v.length];
      final cur = v[i];
      final next = v[(i + 1) % v.length];
      if (_dist(cur, next) < minEdge ||
          _angleAt(prev, cur, next) > _straightVertexDeg) {
        v.removeAt(i);
        changed = true;
        break;
      }
    }
  }
  return v;
}

/// Elip: khoảng cách chuẩn hóa từ tâm tới các điểm gần như không đổi.
bool _isEllipse(List<StrokePoint> pts, Bounds b) {
  final rx = (b.right - b.left) / 2;
  final ry = (b.bottom - b.top) / 2;
  if (rx < _minSize / 2 || ry < _minSize / 2) return false;
  final cx = b.left + rx;
  final cy = b.top + ry;

  var sum = 0.0;
  var sumSq = 0.0;
  for (final p in pts) {
    final dx = (p.x - cx) / rx;
    final dy = (p.y - cy) / ry;
    final r = math.sqrt(dx * dx + dy * dy);
    sum += r;
    sumSq += r * r;
  }
  final mean = sum / pts.length;
  final variance = math.max(0.0, sumSq / pts.length - mean * mean);
  return math.sqrt(variance) / mean < _ellipseMaxDeviation;
}

/// Góc (độ) tại đỉnh [b] giữa hai cạnh b→a và b→c.
double _angleAt(StrokePoint a, StrokePoint b, StrokePoint c) {
  final ux = a.x - b.x;
  final uy = a.y - b.y;
  final vx = c.x - b.x;
  final vy = c.y - b.y;
  final lu = math.sqrt(ux * ux + uy * uy);
  final lv = math.sqrt(vx * vx + vy * vy);
  if (lu == 0 || lv == 0) return 180;
  final cos = ((ux * vx + uy * vy) / (lu * lv)).clamp(-1.0, 1.0);
  return math.acos(cos) * 180 / math.pi;
}

double _dist(StrokePoint a, StrokePoint b) {
  final dx = a.x - b.x;
  final dy = a.y - b.y;
  return math.sqrt(dx * dx + dy * dy);
}

double _pathLength(List<StrokePoint> pts) {
  var len = 0.0;
  for (var i = 1; i < pts.length; i++) {
    len += _dist(pts[i - 1], pts[i]);
  }
  return len;
}
