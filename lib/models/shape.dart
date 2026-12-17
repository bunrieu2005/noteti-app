import '../geometry/bounds.dart';
import '../geometry/shape_geometry.dart';
import 'element.dart';

enum ShapeKind { rectangle, ellipse, line, arrow }

/// Hình khối cơ bản xác định bởi 2 điểm kéo (đầu → cuối). Bất biến.
///
/// - rectangle / ellipse: 2 điểm là 2 góc đối của khung.
/// - line / arrow: 2 điểm là đầu và cuối (mũi tên ở điểm cuối).
class ShapeElement extends CanvasElement {
  ShapeElement({
    required this.kind,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.color,
    required this.width,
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

  @override
  final Bounds bounds;
}
