import '../geometry/bounds.dart';
import 'element.dart';

/// Kiểu chữ của khối văn bản. Tên enum được lưu vào file (`"font"`).
enum TextFont {
  /// Chữ thường dễ đọc (Be Vietnam Pro / sans-serif hệ thống) — mặc định.
  sans,

  /// Chữ viết tay (Patrick Hand).
  hand,

  /// Chữ đều nét cho code (monospace).
  mono;

  static TextFont byName(Object? name) =>
      values.where((f) => f.name == name).firstOrNull ?? sans;
}

/// Khối văn bản trên bảng. [x], [y] là góc trên-trái (đơn vị bảng).
///
/// Chữ tự xuống dòng: trong khung rộng [boxWidth] nếu người dùng đã kéo
/// cạnh phải, nếu không thì tại lề phải của trang (phụ thuộc [x]).
/// [width] / [height] là kích thước đã đo (sau khi xuống dòng) — dùng cho tẩy,
/// chọn và tính chiều cao trang mà không cần đo lại (model không phụ thuộc
/// Flutter). Đổi [x] hoặc [font] thì phải đo lại.
class TextElement extends CanvasElement {
  TextElement({
    required this.x,
    required this.y,
    required this.text,
    required this.fontSize,
    required this.color,
    required this.width,
    required this.height,
    this.font = TextFont.sans,
    this.boxWidth,
  }) : bounds = Bounds(x, y, x + width, y + height);

  final double x;
  final double y;
  final String text;
  final double fontSize;
  final TextFont font;

  /// Bề ngang khung chữ cố định (kéo cạnh phải); null = tới lề phải trang.
  final double? boxWidth;

  /// Cỡ chữ cho phép khi phóng to / thu nhỏ khối chữ.
  static const double minFontSize = 10;
  static const double maxFontSize = 96;

  /// Bề ngang khung hiển thị khi chọn (khung cố định hoặc dòng dài nhất).
  double get frameWidth => boxWidth ?? width;

  @override
  final int color;

  final double width;
  final double height;

  @override
  final Bounds bounds;

  TextElement copyWith({
    double? x,
    double? y,
    TextFont? font,
    double? fontSize,
    double? width,
    double? height,
    double? boxWidth,
  }) =>
      TextElement(
        x: x ?? this.x,
        y: y ?? this.y,
        text: text,
        fontSize: fontSize ?? this.fontSize,
        color: color,
        width: width ?? this.width,
        height: height ?? this.height,
        font: font ?? this.font,
        boxWidth: boxWidth ?? this.boxWidth,
      );
}
