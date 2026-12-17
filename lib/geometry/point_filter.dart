import '../models/stroke_point.dart';

/// Khoảng cách tối thiểu (logical px) giữa 2 điểm liên tiếp được giữ lại.
const double defaultMinPointDistance = 1.5;

/// Lọc điểm đầu vào: bỏ điểm quá sát điểm trước để giảm số điểm phải lưu/vẽ.
bool shouldAddPoint(
  StrokePoint? last,
  StrokePoint next, {
  double minDistance = defaultMinPointDistance,
}) {
  if (last == null) return true;
  final dx = next.x - last.x;
  final dy = next.y - last.y;
  return dx * dx + dy * dy >= minDistance * minDistance;
}
