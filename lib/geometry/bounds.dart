import 'dart:math' as math;

import '../models/stroke_point.dart';

/// Hình chữ nhật bao thuần Dart (không phụ thuộc dart:ui).
class Bounds {
  const Bounds(this.left, this.top, this.right, this.bottom);

  factory Bounds.fromPoints(Iterable<StrokePoint> points) {
    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    for (final p in points) {
      if (p.x < left) left = p.x;
      if (p.x > right) right = p.x;
      if (p.y < top) top = p.y;
      if (p.y > bottom) bottom = p.y;
    }
    return Bounds(left, top, right, bottom);
  }

  factory Bounds.fromSegment(double ax, double ay, double bx, double by) =>
      Bounds(math.min(ax, bx), math.min(ay, by), math.max(ax, bx),
          math.max(ay, by));

  final double left;
  final double top;
  final double right;
  final double bottom;

  Bounds inflate(double delta) =>
      Bounds(left - delta, top - delta, right + delta, bottom + delta);

  bool overlaps(Bounds other) =>
      left <= other.right &&
      other.left <= right &&
      top <= other.bottom &&
      other.top <= bottom;

  bool contains(double x, double y) =>
      x >= left && x <= right && y >= top && y <= bottom;
}
