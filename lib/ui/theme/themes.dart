import 'dart:ui' show Brightness, Color, Offset;

import '../board_theme.dart';
import 'noteti_theme.dart';

/// Danh sách theme có sẵn. Thêm theme mới: khai báo 1 [NotetiThemeData] rồi
/// đưa vào [all] — menu Theme tự hiện.
abstract final class NotetiThemes {
  /// Hồng pastel, viền nâu đen mảnh, góc vuông, bố cục khung retro.
  static const NotetiThemeData pastelRetro = NotetiThemeData(
    id: 'pastel-retro',
    name: 'Pastel Retro',
    layout: NotetiLayout.classicFrame,
    brightness: Brightness.light,
    frame: Color(0xFFF2CED4),
    button: Color(0xFFF7DFE2),
    accent: Color(0xFFE89EB0),
    border: Color(0xFF4A3535),
    text: Color(0xFF4A3535),
    mutedText: Color(0xFF8C6B70),
    borderWidth: 1.5,
    radius: 0,
    fontFamily: 'Consolas',
    fontFamilyFallback: <String>['Courier New', 'monospace'],
    board: BoardPalette(
      dark: false,
      background: Color(0xFFFFFBFC),
      grid: Color(0xFFE9C3CA),
      eraserRing: Color(0x994A3535),
      // Trang giấy viền nâu mảnh + bóng cứng lệch kiểu retro.
      desk: Color(0xFFEBD5D9),
      pageLabel: Color(0xFF8C6B70),
      pageBorder: Color(0xFF4A3535),
      pageBorderWidth: 1.5,
      pageShadow: Color(0xFFD7A9B3),
      pageShadowOffset: Offset(5, 5),
      code: CodePalette.retro,
      sim: SimPalette.retro,
    ),
    // Hàng 1: màu cơ bản để dạy học. Hàng 2: trắng, xám và pastel.
    swatches: <int>[
      BoardPalette.inkArgb, // đen
      0xFF4A3535, // nâu đậm
      0xFFE53935, // đỏ
      0xFFFB8C00, // cam
      0xFFFDD835, // vàng
      0xFF43A047, // xanh lá
      0xFF1E88E5, // xanh dương
      0xFF8E24AA, // tím
      0xFFFFFFFF, // trắng
      0xFF9E9E9E, // xám
      0xFFF4A7B9, // hồng pastel
      0xFFFFC8A2, // đào
      0xFFFFEB99, // vàng kem
      0xFFAEE2C4, // bạc hà
      0xFFA9C8F5, // xanh baby
      0xFFCDB4EE, // oải hương
    ],
  );

  /// Giao diện cũ: canvas tràn màn hình, thanh công cụ nổi, nền trắng.
  static const NotetiThemeData minimalLight = NotetiThemeData(
    id: 'minimal-light',
    name: 'Minimal Light',
    layout: NotetiLayout.floating,
    brightness: Brightness.light,
    frame: Color(0xFFFBF8FF),
    button: Color(0xFFFFFFFF),
    accent: Color(0xFFDEE0FF),
    border: Color(0xFF76777F),
    text: Color(0xFF1B1B21),
    mutedText: Color(0xFF5E5F67),
    board: BoardPalette(
      dark: false,
      background: Color(0xFFFFFFFF),
      grid: Color(0xFFCDD1D6),
      eraserRing: Color(0x8A000000),
      // Bóng mềm, không viền.
      desk: Color(0xFFEEEFF3),
      pageLabel: Color(0xFF8A8C94),
      pageShadow: Color(0x2E000000),
      pageShadowOffset: Offset(0, 2),
      pageShadowBlur: 10,
    ),
    swatches: BoardPalette.basicColors,
  );

  /// Như Minimal Light nhưng nền tối dịu mắt (không đen tuyệt đối).
  static const NotetiThemeData minimalDark = NotetiThemeData(
    id: 'minimal-dark',
    name: 'Minimal Dark',
    layout: NotetiLayout.floating,
    brightness: Brightness.dark,
    frame: Color(0xFF1B1B21),
    button: Color(0xFF2A2A31),
    accent: Color(0xFF44465C),
    border: Color(0xFF8F909A),
    text: Color(0xFFE4E1E9),
    mutedText: Color(0xFFA9A9B3),
    board: BoardPalette(
      dark: true,
      background: Color(0xFF1E1F22),
      grid: Color(0xFF3B3E44),
      eraserRing: Color(0x99FFFFFF),
      // Nền tối: viền sáng mảnh để tách trang khỏi mặt bàn.
      desk: Color(0xFF141518),
      pageLabel: Color(0xFF8F909A),
      pageBorder: Color(0xFF4A4D55),
      pageBorderWidth: 1,
      pageShadow: Color(0x66000000),
      pageShadowOffset: Offset(0, 2),
      pageShadowBlur: 8,
      inkMap: BoardPalette.darkInkMap,
      code: CodePalette.dark,
      sim: SimPalette.dark,
    ),
    swatches: BoardPalette.basicColors,
  );

  static const NotetiThemeData defaultTheme = pastelRetro;

  static const List<NotetiThemeData> all = <NotetiThemeData>[
    pastelRetro,
    minimalLight,
    minimalDark,
  ];

  static NotetiThemeData byId(String id) =>
      all.firstWhere((t) => t.id == id, orElse: () => defaultTheme);
}
