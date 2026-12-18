import '../geometry/bounds.dart';
import '../geometry/shape_geometry.dart';
import 'element.dart';

enum ShapeKind { rectangle, ellipse, line, arrow }

/// Kiểu nét của công cụ "Đường".
enum LineStyle {
  line('Đường thẳng', 'nét liền'),
  dashed('Đường nét đứt', 'cạnh khuất hình không gian'),
  arrow('Mũi tên', 'nét liền'),
  dashedArrow('Mũi tên nét đứt', ''),
  doubleArrow('Mũi tên 2 đầu', '');

  const LineStyle(this.label, this.hint);

  final String label;
  final String hint;

  ShapeKind get kind =>
      this == line || this == dashed ? ShapeKind.line : ShapeKind.arrow;
  bool get isDashed => this == dashed || this == dashedArrow;
  bool get startArrow => this == doubleArrow;

  /// Kiểu nét của một đường đã vẽ (null nếu không phải đường / mũi tên).
  static LineStyle? of(ShapeElement s) => switch (s.kind) {
        ShapeKind.line => s.dashed ? dashed : line,
        ShapeKind.arrow => s.startArrow
            ? doubleArrow
            : (s.dashed ? dashedArrow : arrow),
        _ => null,
      };
}

/// Hình khối cơ bản xác định bởi 2 điểm kéo (đầu → cuối). Bất biến.
///
/// - rectangle / ellipse: 2 điểm là 2 góc đối của khung.
/// - line / arrow: 2 điểm là đầu và cuối (mũi tên ở điểm cuối; thêm ở
///   điểm đầu nếu [startArrow]).
/// - [dashed]: vẽ nét đứt (đầu mũi tên vẫn liền).
class ShapeElement extends CanvasElement {
  ShapeElement({
    required this.kind,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.color,
    required this.width,
    this.dashed = false,
    this.startArrow = false,
  }) : bounds = Bounds.fromSegment(x1, y1, x2, y2).inflate(width / 2 +
            (kind == ShapeKind.arrow ? arrowHeadLength(width) : 0));

  final ShapeKind kind;
  final double x1;
  final double y1;
  final double x2;
  final double y2;

  @override
  final int color;

  final double width;

  /// Nét đứt.
  final bool dashed;

  /// Mũi tên có thêm đầu nhọn ở điểm đầu (mũi tên 2 đầu).
  final bool startArrow;

  @override
  final Bounds bounds;
}
