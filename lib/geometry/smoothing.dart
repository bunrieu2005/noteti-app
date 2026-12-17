import '../models/stroke_point.dart';

/// Một đoạn Bézier bậc 3: [start] → [end] với 2 điểm điều khiển.
class CubicSegment {
  const CubicSegment(this.start, this.control1, this.control2, this.end);

  final StrokePoint start;
  final StrokePoint control1;
  final StrokePoint control2;
  final StrokePoint end;
}

/// Làm mượt bằng spline Catmull-Rom (uniform), đổi sang chuỗi Bézier bậc 3.
///
/// Đường cong đi qua đúng mọi điểm gốc. Hai đầu nét được nhân đôi điểm biên.
/// Trả về `n - 1` đoạn cho `n` điểm; rỗng nếu ít hơn 2 điểm.
List<CubicSegment> catmullRomToBezier(List<StrokePoint> points) {
  final n = points.length;
  if (n < 2) return const <CubicSegment>[];

  final segments = <CubicSegment>[];
  for (var i = 0; i < n - 1; i++) {
    final p0 = points[i == 0 ? 0 : i - 1];
    final p1 = points[i];
    final p2 = points[i + 1];
    final p3 = points[i + 2 < n ? i + 2 : n - 1];

    final c1 = StrokePoint(
      p1.x + (p2.x - p0.x) / 6,
      p1.y + (p2.y - p0.y) / 6,
      p1.pressure,
    );
    final c2 = StrokePoint(
      p2.x - (p3.x - p1.x) / 6,
      p2.y - (p3.y - p1.y) / 6,
      p2.pressure,
    );
    segments.add(CubicSegment(p1, c1, c2, p2));
  }
  return segments;
}
