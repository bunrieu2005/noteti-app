import '../geometry/bounds.dart';
import 'element.dart';
import 'stroke_point.dart';

/// Nét vẽ tay đã hoàn tất — dữ liệu vector thuần, bất biến.
class Stroke extends CanvasElement {
  Stroke({
    required List<StrokePoint> points,
    required this.color,
    required this.width,
    this.pressureSensitive = false,
  })  : assert(points.isNotEmpty, 'Stroke cần ít nhất 1 điểm'),
        points = List<StrokePoint>.unmodifiable(points),
        bounds = Bounds.fromPoints(points)
            .inflate(maxWidthOf(width, pressureSensitive) / 2);

  /// Hệ số độ dày theo lực nhấn: p=0 → 0.4×, p=0.5 → 1×, p=1 → 1.6×.
  static const double _minFactor = 0.4;
  static const double _factorRange = 1.2;

  final List<StrokePoint> points;

  @override
  final int color;

  /// Độ dày cơ sở (đơn vị bảng).
  final double width;

  /// Nét từ bút cảm ứng có lực nhấn thật → độ dày thay đổi theo pressure.
  final bool pressureSensitive;

  @override
  final Bounds bounds;

  double get maxHalfWidth => maxWidthOf(width, pressureSensitive) / 2;

  static double widthAt(double base, double pressure, bool pressureSensitive) {
    if (!pressureSensitive) return base;
    return base * (_minFactor + _factorRange * pressure.clamp(0.0, 1.0));
  }

  static double maxWidthOf(double base, bool pressureSensitive) =>
      pressureSensitive ? base * (_minFactor + _factorRange) : base;
}
