import 'dart:ui' show Color, Offset;

/// Màu của mặt bảng (canvas) — mỗi theme khai báo một bộ.
///
/// Màu nét lưu trong dữ liệu là màu "gốc" (theo nền sáng). Theme nền tối khai
/// báo [inkMap] để đổi màu mực đen → trắng ngà và làm sáng nhẹ các màu khác.
///
/// Cuốn vở: các trang (màu [background]) nằm trên "mặt bàn" [desk], phân cách
/// bằng viền [pageBorder] và bóng [pageShadow] (đơn vị pixel màn hình).
class BoardPalette {
  const BoardPalette({
    required this.dark,
    required this.background,
    required this.grid,
    required this.eraserRing,
    required this.desk,
    required this.pageLabel,
    this.pageBorder = const Color(0x00000000),
    this.pageBorderWidth = 0,
    this.pageShadow = const Color(0x00000000),
    this.pageShadowOffset = Offset.zero,
    this.pageShadowBlur = 0,
    this.inkMap = const <int, int>{},
  });

  /// Màu "mực" mặc định — tự đảo đen/trắng ở theme tối.
  static const int inkArgb = 0xFF1F1F1F;

  /// 4 màu cơ bản: mực, đỏ, xanh dương, xanh lá.
  static const List<int> basicColors = <int>[
    inkArgb,
    0xFFE53935,
    0xFF1E88E5,
    0xFF43A047,
  ];

  /// Bảng đổi màu cho nền tối.
  static const Map<int, int> darkInkMap = <int, int>{
    inkArgb: 0xFFE6E6E3,
    0xFFE53935: 0xFFEF6F6C,
    0xFF1E88E5: 0xFF64B5F6,
    0xFF43A047: 0xFF81C784,
  };

  final bool dark;
  final Color background;
  final Color grid;
  final Color eraserRing;
  final Color desk;
  final Color pageLabel;
  final Color pageBorder;
  final double pageBorderWidth;
  final Color pageShadow;
  final Offset pageShadowOffset;

  /// 0 = bóng cứng (kiểu retro).
  final double pageShadowBlur;
  final Map<int, int> inkMap;

  /// Màu hiển thị thực tế của một màu nét đã lưu.
  Color ink(int argb) => Color(inkMap[argb] ?? argb);
}
