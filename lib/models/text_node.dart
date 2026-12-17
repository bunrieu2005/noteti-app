import '../geometry/bounds.dart';
import 'element.dart';

/// Khối văn bản trên bảng. [x], [y] là góc trên-trái (đơn vị bảng).
///
/// [width] / [height] là kích thước đã đo lúc xác nhận — dùng cho tẩy & chọn
/// mà không cần đo lại (model không phụ thuộc Flutter).
class TextElement extends CanvasElement {
  TextElement({
    required this.x,
    required this.y,
    required this.text,
    required this.fontSize,
    required this.color,
    required this.width,
    required this.height,
  }) : bounds = Bounds(x, y, x + width, y + height);

  final double x;
  final double y;
  final String text;
  final double fontSize;

  @override
  final int color;

  final double width;
  final double height;

  @override
  final Bounds bounds;

  TextElement copyWith({double? x, double? y}) => TextElement(
        x: x ?? this.x,
        y: y ?? this.y,
        text: text,
        fontSize: fontSize,
        color: color,
        width: width,
        height: height,
      );
}
