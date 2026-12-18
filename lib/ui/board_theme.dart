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
    this.code = CodePalette.light,
    this.sim = SimPalette.light,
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

  /// Màu của khối code (nền, viền, tô màu cú pháp).
  final CodePalette code;

  /// Màu của các đối tượng mô phỏng cấu trúc dữ liệu.
  final SimPalette sim;

  /// Màu hiển thị thực tế của một màu nét đã lưu.
  Color ink(int argb) => Color(inkMap[argb] ?? argb);
}

/// Màu của khối code trên bảng.
class CodePalette {
  const CodePalette({
    required this.background,
    required this.header,
    required this.border,
    required this.borderWidth,
    required this.label,
    required this.gutter,
    required this.lineNumber,
    required this.text,
    required this.keyword,
    required this.type,
    required this.string,
    required this.number,
    required this.preprocessor,
    required this.comment,
  });

  final Color background;
  final Color header;
  final Color border;
  final double borderWidth;

  /// Chữ trên thanh tiêu đề (tên ngôn ngữ, nút Copy).
  final Color label;

  /// Đường kẻ dọc ngăn cột số dòng.
  final Color gutter;
  final Color lineNumber;
  final Color text;
  final Color keyword;
  final Color type;
  final Color string;
  final Color number;
  final Color preprocessor;
  final Color comment;

  static const CodePalette light = CodePalette(
    background: Color(0xFFF7F7F5),
    header: Color(0xFFECECE8),
    border: Color(0xFFC9CBCF),
    borderWidth: 1,
    label: Color(0xFF55585E),
    gutter: Color(0xFFD5D7DB),
    lineNumber: Color(0xFF9EA2A8),
    text: Color(0xFF24292F),
    keyword: Color(0xFFCF222E),
    type: Color(0xFF0550AE),
    string: Color(0xFF0A7D32),
    number: Color(0xFF953800),
    preprocessor: Color(0xFF8250DF),
    comment: Color(0xFF8A8F96),
  );

  /// Pastel Retro: nền kem, viền vuông mảnh màu nâu.
  static const CodePalette retro = CodePalette(
    background: Color(0xFFFFF8EC),
    header: Color(0xFFF6E7D3),
    border: Color(0xFF4A3535),
    borderWidth: 1.5,
    label: Color(0xFF4A3535),
    gutter: Color(0xFFE2CBB8),
    lineNumber: Color(0xFFB09080),
    text: Color(0xFF3A2C2C),
    keyword: Color(0xFFC2416B),
    type: Color(0xFF2F6E9E),
    string: Color(0xFF4F8A3A),
    number: Color(0xFFB8641E),
    preprocessor: Color(0xFF8A5AB5),
    comment: Color(0xFFA0928A),
  );

  static const CodePalette dark = CodePalette(
    background: Color(0xFF26282C),
    header: Color(0xFF2F3237),
    border: Color(0xFF4A4D55),
    borderWidth: 1,
    label: Color(0xFFB8BBC2),
    gutter: Color(0xFF3E4148),
    lineNumber: Color(0xFF6E727B),
    text: Color(0xFFE3E4E8),
    keyword: Color(0xFFFF7B8A),
    type: Color(0xFF79B8FF),
    string: Color(0xFF9BD88A),
    number: Color(0xFFF0B072),
    preprocessor: Color(0xFFC6A0F6),
    comment: Color(0xFF7D828B),
  );
}

/// Màu của bộ mô phỏng cấu trúc dữ liệu (mảng, bảng, ngăn xếp...).
class SimPalette {
  const SimPalette({
    required this.stroke,
    required this.strokeWidth,
    required this.fill,
    required this.text,
    required this.index,
    required this.active,
    required this.done,
    required this.error,
    required this.path,
    required this.pointers,
  });

  /// Viền ô / khung (mảnh, góc vuông).
  final Color stroke;
  final double strokeWidth;

  /// Nền ô bình thường.
  final Color fill;
  final Color text;

  /// Chữ chỉ số (0, 1, 2...).
  final Color index;

  /// Nền theo trạng thái: đang xét / đã chốt / loại / đường đi.
  final Color active;
  final Color done;
  final Color error;
  final Color path;

  /// Màu con trỏ theo thứ tự nhãn i, j, k, l, r, mid.
  final List<Color> pointers;

  Color pointerColor(int labelIndex) =>
      pointers[labelIndex.clamp(0, pointers.length - 1)];

  static const List<Color> _pointerColors = <Color>[
    Color(0xFF1E6FD9), // i
    Color(0xFFD93A3A), // j
    Color(0xFF2E9E4F), // k
    Color(0xFF8E44AD), // l
    Color(0xFFE67E22), // r
    Color(0xFF138D75), // mid
  ];

  static const SimPalette light = SimPalette(
    stroke: Color(0xFF3C4043),
    strokeWidth: 1.5,
    fill: Color(0xFFFFFFFF),
    text: Color(0xFF202124),
    index: Color(0xFF80868B),
    active: Color(0xFFFFF0A6),
    done: Color(0xFFC8EBC8),
    error: Color(0xFFF8C6CF),
    path: Color(0xFFC6DDF7),
    pointers: _pointerColors,
  );

  /// Pastel Retro: viền nâu mảnh, nền kem.
  static const SimPalette retro = SimPalette(
    stroke: Color(0xFF4A3535),
    strokeWidth: 1.5,
    fill: Color(0xFFFFFDF7),
    text: Color(0xFF3A2C2C),
    index: Color(0xFF8C6B70),
    active: Color(0xFFFFEDA0),
    done: Color(0xFFCDEBC2),
    error: Color(0xFFF6C1CB),
    path: Color(0xFFC9DCF2),
    pointers: _pointerColors,
  );

  static const SimPalette dark = SimPalette(
    stroke: Color(0xFFB8BBC2),
    strokeWidth: 1.2,
    fill: Color(0xFF2A2C31),
    text: Color(0xFFE6E6E3),
    index: Color(0xFF8F909A),
    active: Color(0xFF6E6127),
    done: Color(0xFF2F5C3B),
    error: Color(0xFF6D3441),
    path: Color(0xFF2E4B6E),
    pointers: <Color>[
      Color(0xFF64B5F6),
      Color(0xFFEF6F6C),
      Color(0xFF81C784),
      Color(0xFFCE93D8),
      Color(0xFFFFB74D),
      Color(0xFF4DD0B5),
    ],
  );
}
