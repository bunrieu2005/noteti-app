import 'dart:math' as math;

import '../models/array_element.dart';
import '../models/element.dart';
import '../models/shape.dart';
import '../models/stroke.dart';
import '../models/stroke_point.dart';
import 'array_recognizer.dart';
import 'bounds.dart';
import 'shape_geometry.dart';

/// Bình phương khoảng cách từ điểm P tới đoạn AB.
double pointSegmentDistanceSq(
    double px, double py, double ax, double ay, double bx, double by) {
  final dx = bx - ax;
  final dy = by - ay;
  final lenSq = dx * dx + dy * dy;
  var t = lenSq == 0 ? 0.0 : ((px - ax) * dx + (py - ay) * dy) / lenSq;
  t = t.clamp(0.0, 1.0);
  final cx = ax + t * dx - px;
  final cy = ay + t * dy - py;
  return cx * cx + cy * cy;
}

double _cross(
        double ox, double oy, double ax, double ay, double bx, double by) =>
    (ax - ox) * (by - oy) - (ay - oy) * (bx - ox);

/// Hai đoạn cắt nhau thực sự (giao điểm nằm bên trong cả hai).
bool segmentsCross(double a1x, double a1y, double a2x, double a2y, double b1x,
    double b1y, double b2x, double b2y) {
  final d1 = _cross(b1x, b1y, b2x, b2y, a1x, a1y);
  final d2 = _cross(b1x, b1y, b2x, b2y, a2x, a2y);
  final d3 = _cross(a1x, a1y, a2x, a2y, b1x, b1y);
  final d4 = _cross(a1x, a1y, a2x, a2y, b2x, b2y);
  return d1 * d2 < 0 && d3 * d4 < 0;
}

/// Bình phương khoảng cách ngắn nhất giữa hai đoạn thẳng.
double segmentSegmentDistanceSq(double a1x, double a1y, double a2x, double a2y,
    double b1x, double b1y, double b2x, double b2y) {
  if (segmentsCross(a1x, a1y, a2x, a2y, b1x, b1y, b2x, b2y)) return 0;
  return math.min(
    math.min(pointSegmentDistanceSq(a1x, a1y, b1x, b1y, b2x, b2y),
        pointSegmentDistanceSq(a2x, a2y, b1x, b1y, b2x, b2y)),
    math.min(pointSegmentDistanceSq(b1x, b1y, a1x, a1y, a2x, a2y),
        pointSegmentDistanceSq(b2x, b2y, a1x, a1y, a2x, a2y)),
  );
}

/// Đường gấp khúc [pts] có nằm trong khoảng [reach] của đoạn AB không.
bool polylineHitBySegment(List<StrokePoint> pts, double ax, double ay,
    double bx, double by, double reach) {
  final reachSq = reach * reach;
  if (pts.length == 1) {
    return pointSegmentDistanceSq(pts[0].x, pts[0].y, ax, ay, bx, by) <=
        reachSq;
  }
  for (var i = 0; i < pts.length - 1; i++) {
    final p = pts[i];
    final q = pts[i + 1];
    if (segmentSegmentDistanceSq(p.x, p.y, q.x, q.y, ax, ay, bx, by) <=
        reachSq) {
      return true;
    }
  }
  return false;
}

/// Tẩy theo nét: đường quét của tẩy (đoạn AB, bán kính [radius]) có chạm [stroke]?
bool strokeHitBySegment(
    Stroke stroke, double ax, double ay, double bx, double by, double radius) {
  final sweep = Bounds.fromSegment(ax, ay, bx, by).inflate(radius);
  if (!stroke.bounds.overlaps(sweep)) return false;
  return polylineHitBySegment(
      stroke.points, ax, ay, bx, by, radius + stroke.maxHalfWidth);
}

/// Tẩy theo đối tượng cho mọi loại phần tử.
///
/// Luôn lọc bằng bounding box trước, chỉ khi giao mới tính chi tiết.
/// Hình khối & Array chỉ bị tẩy khi chạm viền/vạch. Chữ và ảnh KHÔNG bao giờ
/// bị tẩy (chọn rồi nhấn Delete để xóa) — quét tẩy qua lời giải viết tay đè
/// lên chữ / đề bài không làm mất chúng.
bool elementHitBySegment(CanvasElement e, double ax, double ay, double bx,
    double by, double radius) {
  final sweep = Bounds.fromSegment(ax, ay, bx, by).inflate(radius);
  if (!e.bounds.overlaps(sweep)) return false;

  if (e is Stroke) {
    return polylineHitBySegment(
        e.points, ax, ay, bx, by, radius + e.maxHalfWidth);
  }
  if (e is ShapeElement) {
    final reach = radius + e.width / 2;
    for (final outline in shapeOutlines(e)) {
      if (polylineHitBySegment(outline, ax, ay, bx, by, reach)) return true;
    }
    return false;
  }
  if (e is ArrayElement) {
    final reach = radius + e.strokeWidth / 2;
    for (final outline in arrayOutlines(e)) {
      if (polylineHitBySegment(outline, ax, ay, bx, by, reach)) return true;
    }
    return false;
  }
  return false;
}
