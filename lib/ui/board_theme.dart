import 'dart:ui' show Color;

/// Bảng màu của mặt bảng theo chế độ Sáng / Tối.
///
/// Màu nét lưu trong dữ liệu là màu "gốc" (theo chế độ sáng). Khi hiển thị ở
/// chế độ tối, [ink] đổi màu mực đen → trắng ngà và làm sáng nhẹ các màu khác.
class BoardPalette {
  const BoardPalette._({
    required this.dark,
    required this.background,
    required this.grid,
    required this.eraserRing,
  });

  /// Màu "mực" mặc định — tự đảo đen/trắng theo chế độ.
  static const int inkArgb = 0xFF1F1F1F;

  /// 4 màu cơ bản: mực, đỏ, xanh dương, xanh lá.
  static const List<int> penColors = <int>[
    inkArgb,
    0xFFE53935,
    0xFF1E88E5,
    0xFF43A047,
  ];

  static const Map<int, int> _darkMap = <int, int>{
    inkArgb: 0xFFE6E6E3,
    0xFFE53935: 0xFFEF6F6C,
    0xFF1E88E5: 0xFF64B5F6,
    0xFF43A047: 0xFF81C784,
  };

  static const BoardPalette light = BoardPalette._(
    dark: false,
    background: Color(0xFFFFFFFF),
    grid: Color(0xFFCDD1D6),
    eraserRing: Color(0x8A000000),
  );

  /// Nền tối dịu mắt (không đen tuyệt đối).
  static const BoardPalette darkPalette = BoardPalette._(
    dark: true,
    background: Color(0xFF1E1F22),
    grid: Color(0xFF3B3E44),
    eraserRing: Color(0x99FFFFFF),
  );

  static BoardPalette of({required bool dark}) => dark ? darkPalette : light;

  final bool dark;
  final Color background;
  final Color grid;
  final Color eraserRing;

  /// Màu hiển thị thực tế của một màu nét đã lưu.
  Color ink(int argb) => Color(dark ? (_darkMap[argb] ?? argb) : argb);
}
