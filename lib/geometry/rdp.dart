import '../models/stroke_point.dart';
import 'hit_test.dart';

/// Ramer–Douglas–Peucker: giữ lại các điểm "góc", bỏ điểm nằm trong
/// khoảng [epsilon] so với đoạn thẳng nối hai điểm giữ lại kề nhau.
///
/// Cài đặt bằng ngăn xếp (không đệ quy) để an toàn với nét rất dài.
List<StrokePoint> simplifyRdp(List<StrokePoint> points, double epsilon) {
  final n = points.length;
  if (n < 3) return List<StrokePoint>.of(points);

  final keep = List<bool>.filled(n, false);
  keep[0] = true;
  keep[n - 1] = true;
  final epsSq = epsilon * epsilon;
  final stack = <(int, int)>[(0, n - 1)];

  while (stack.isNotEmpty) {
    final (start, end) = stack.removeLast();
    if (end - start < 2) continue;
    final a = points[start];
    final b = points[end];
    var maxDist = -1.0;
    var maxIndex = start;
    for (var i = start + 1; i < end; i++) {
      final p = points[i];
      final d = pointSegmentDistanceSq(p.x, p.y, a.x, a.y, b.x, b.y);
      if (d > maxDist) {
        maxDist = d;
        maxIndex = i;
      }
    }
    if (maxDist > epsSq) {
      keep[maxIndex] = true;
      stack
        ..add((start, maxIndex))
        ..add((maxIndex, end));
    }
  }

  return <StrokePoint>[
    for (var i = 0; i < n; i++)
      if (keep[i]) points[i],
  ];
}
