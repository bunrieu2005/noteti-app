import '../geometry/bounds.dart';
import 'element.dart';

/// Ngôn ngữ của khối code. Tên enum được lưu vào file (`"language"`).
enum CodeLanguage {
  c('C'),
  cpp('C++'),
  python('Python');

  const CodeLanguage(this.label);

  /// Tên hiển thị trên thanh tiêu đề khối code.
  final String label;

  static CodeLanguage byName(Object? name) =>
      values.where((l) => l.name == name).firstOrNull ?? cpp;
}

/// Khối code (C / C++ / Python) trên bảng. [x], [y] là góc trên-trái.
///
/// Gồm thanh tiêu đề (tên ngôn ngữ + nút Copy), cột số dòng và vùng code tô
/// màu cú pháp. [width] / [height] là kích thước đã đo của cả khung (model
/// không phụ thuộc Flutter — đo bằng `CodeBlockRenderer`). Đổi [code],
/// [fontSize], [boxWidth] hoặc [x] thì phải đo lại.
class CodeBlockElement extends CanvasElement {
  CodeBlockElement({
    required this.x,
    required this.y,
    required this.code,
    required this.language,
    required this.fontSize,
    required this.width,
    required this.height,
    this.boxWidth,
  }) : bounds = Bounds(x, y, x + width, y + height);

  final double x;
  final double y;
  final String code;
  final CodeLanguage language;
  final double fontSize;

  /// Bề ngang khung cố định (kéo cạnh phải); null = tự co theo dòng dài
  /// nhất (tối đa tới lề phải trang).
  final double? boxWidth;

  final double width;
  final double height;

  /// Cỡ chữ cho phép khi phóng to / thu nhỏ khối code.
  static const double minFontSize = 12;
  static const double maxFontSize = 48;
  static const double defaultFontSize = 18;

  double get frameWidth => width;

  @override
  final Bounds bounds;

  /// Khối code không dùng màu nét — màu lấy theo theme.
  @override
  int get color => 0;

  bool contains(double px, double py) =>
      px >= x && px <= x + width && py >= y && py <= y + height;

  CodeBlockElement copyWith({
    double? x,
    double? y,
    String? code,
    CodeLanguage? language,
    double? fontSize,
    double? width,
    double? height,
    double? boxWidth,
  }) =>
      CodeBlockElement(
        x: x ?? this.x,
        y: y ?? this.y,
        code: code ?? this.code,
        language: language ?? this.language,
        fontSize: fontSize ?? this.fontSize,
        width: width ?? this.width,
        height: height ?? this.height,
        boxWidth: boxWidth ?? this.boxWidth,
      );
}
