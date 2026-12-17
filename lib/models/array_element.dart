import '../geometry/bounds.dart';
import 'element.dart';

/// Mảng (Array) cho minh họa lập trình: một hàng ô đều nhau, mỗi ô 1 giá trị.
class ArrayElement extends CanvasElement {
  ArrayElement({
    required this.x,
    required this.y,
    required this.cellWidth,
    required this.height,
    required List<String> values,
    required this.color,
    required this.strokeWidth,
  })  : assert(values.isNotEmpty, 'Array cần ít nhất 1 ô'),
        values = List<String>.unmodifiable(values),
        // Gồm cả dải chỉ số (index) bên dưới để không bị cắt khi cull.
        bounds = Bounds(x, y, x + cellWidth * values.length,
                y + height * (1 + indexBandRatio))
            .inflate(strokeWidth / 2);

  /// Cỡ chữ giá trị so với chiều cao ô.
  static const double fontRatio = 0.45;

  /// Chiều cao dải chỉ số dưới mảng so với chiều cao ô.
  static const double indexBandRatio = 0.4;

  /// Ô hẹp nhất cho phép khi kéo giãn (đơn vị bảng).
  static const double minCellWidth = 12;

  /// Góc trên-trái.
  final double x;
  final double y;
  final double cellWidth;
  final double height;

  /// Giá trị từng ô ('' = ô trống). Số ô = values.length.
  final List<String> values;

  @override
  final int color;

  final double strokeWidth;

  @override
  final Bounds bounds;

  int get cellCount => values.length;
  double get width => cellWidth * values.length;
  double get right => x + width;
  double get bottom => y + height;
  double get fontSize => height * fontRatio;

  /// Ô chứa điểm (px, py), hoặc null nếu nằm ngoài khung.
  int? cellAt(double px, double py) {
    if (px < x || px > right || py < y || py > bottom) return null;
    return ((px - x) / cellWidth).floor().clamp(0, cellCount - 1);
  }

  /// Điểm có nằm trên tay nắm cạnh phải không.
  bool nearRightEdge(double px, double py, double tolerance) =>
      (px - right).abs() <= tolerance &&
      py >= y - tolerance &&
      py <= bottom + tolerance;

  ArrayElement copyWith({double? cellWidth, List<String>? values}) =>
      ArrayElement(
        x: x,
        y: y,
        cellWidth: cellWidth ?? this.cellWidth,
        height: height,
        values: values ?? this.values,
        color: color,
        strokeWidth: strokeWidth,
      );
}
