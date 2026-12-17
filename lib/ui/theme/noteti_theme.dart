// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../board_theme.dart';

/// Kiểu bố cục khung giao diện.
enum NotetiLayout {
  /// Khung cửa sổ retro: title bar · menu bar · cột công cụ · khung canvas ·
  /// bảng màu · status bar.
  classicFrame,

  /// Canvas tràn màn hình + thanh công cụ nổi tối giản.
  floating,
}

/// Cấu hình một theme của noteti — chỉ là dữ liệu, không cần ảnh hay package.
///
/// Gắn vào [ThemeData.extensions] để widget đọc qua [NotetiThemeData.of];
/// [toMaterialTheme] sinh luôn [ThemeData] để menu, tooltip, nút Material
/// đồng bộ màu và bo góc với theme.
@immutable
class NotetiThemeData extends ThemeExtension<NotetiThemeData> {
  const NotetiThemeData({
    required this.id,
    required this.name,
    required this.layout,
    required this.brightness,
    required this.frame,
    required this.button,
    required this.accent,
    required this.border,
    required this.text,
    required this.mutedText,
    required this.board,
    required this.swatches,
    this.borderWidth = 1,
    this.radius = 12,
    this.fontFamily,
    this.fontFamilyFallback,
  });

  /// Khóa ổn định (sau này dùng để lưu lựa chọn ra file).
  final String id;

  /// Tên hiện trong menu Theme.
  final String name;

  final NotetiLayout layout;
  final Brightness brightness;

  /// Nền khung (title bar, menu, thanh dưới, cột công cụ).
  final Color frame;

  /// Nền nút / ô công cụ ở trạng thái thường.
  final Color button;

  /// Màu nhấn: nút đang chọn, mục menu đang rê chuột.
  final Color accent;

  /// Màu viền sắc nét.
  final Color border;

  /// Màu chữ và icon.
  final Color text;

  /// Chữ phụ (status bar, nút bị vô hiệu).
  final Color mutedText;

  /// Màu mặt bảng: nền canvas mặc định, lưới, vòng tẩy, đổi màu mực.
  final BoardPalette board;

  /// Bảng màu vẽ mặc định. Bố cục khung xếp thành 2 hàng.
  final List<int> swatches;

  final double borderWidth;

  /// Bo góc chung — 0 = vuông sắc nét kiểu retro.
  final double radius;

  final String? fontFamily;
  final List<String>? fontFamilyFallback;

  bool get isDark => brightness == Brightness.dark;

  BorderRadius get borderRadius => BorderRadius.circular(radius);

  BorderSide get borderSide => BorderSide(color: border, width: borderWidth);

  /// Viền chìm của khung canvas: cạnh trên-trái tối, cạnh dưới-phải sáng.
  Color get bevelShadow => border.withValues(alpha: 0.35);
  Color get bevelLight => isDark
      ? Colors.white.withValues(alpha: 0.12)
      : Colors.white.withValues(alpha: 0.85);

  static NotetiThemeData of(BuildContext context) =>
      Theme.of(context).extension<NotetiThemeData>()!;

  /// [ThemeData] Material tương ứng: màu, bo góc, font cho menu/tooltip/nút.
  ThemeData toMaterialTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    ).copyWith(
      surface: frame,
      onSurface: text,
      onSurfaceVariant: mutedText,
      secondaryContainer: accent,
      onSecondaryContainer: text,
      outline: border,
      outlineVariant: border.withValues(alpha: 0.4),
    );
    final shape = RoundedRectangleBorder(borderRadius: borderRadius);
    final boxedShape =
        RoundedRectangleBorder(borderRadius: borderRadius, side: borderSide);
    final menuItemStyle = ButtonStyle(
      shape: WidgetStatePropertyAll(shape),
      foregroundColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.disabled) ? mutedText : text),
      iconColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.disabled) ? mutedText : text),
      overlayColor: WidgetStatePropertyAll(accent.withValues(alpha: 0.55)),
      minimumSize: const WidgetStatePropertyAll(Size(48, 30)),
      padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12)),
      visualDensity: VisualDensity.compact,
    );

    final base = ThemeData(
      colorScheme: scheme,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      scaffoldBackgroundColor: frame,
      dividerColor: border.withValues(alpha: 0.4),
      extensions: <ThemeExtension<dynamic>>[this],
    );
    return base.copyWith(
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: text,
          borderRadius: BorderRadius.circular(radius == 0 ? 0 : 4),
        ),
        textStyle: TextStyle(color: frame, fontSize: 12),
        waitDuration: const Duration(milliseconds: 400),
      ),
      menuBarTheme: MenuBarThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(frame),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(0),
          shape: WidgetStatePropertyAll(shape),
          padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(button),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: WidgetStatePropertyAll(radius == 0 ? 0 : 3),
          shape: WidgetStatePropertyAll(boxedShape),
          padding:
              const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 2)),
        ),
      ),
      menuButtonTheme: MenuButtonThemeData(style: menuItemStyle),
      popupMenuTheme: PopupMenuThemeData(
        color: button,
        surfaceTintColor: Colors.transparent,
        shape: radius == 0 ? boxedShape : null,
        textStyle: TextStyle(color: text),
      ),
      iconButtonTheme: radius == 0
          ? IconButtonThemeData(
              style: IconButton.styleFrom(shape: shape, foregroundColor: text))
          : null,
      textButtonTheme: radius == 0
          ? TextButtonThemeData(
              style: TextButton.styleFrom(shape: shape, foregroundColor: text))
          : null,
    );
  }

  @override
  NotetiThemeData copyWith({
    NotetiLayout? layout,
    BoardPalette? board,
    List<int>? swatches,
  }) {
    return NotetiThemeData(
      id: id,
      name: name,
      layout: layout ?? this.layout,
      brightness: brightness,
      frame: frame,
      button: button,
      accent: accent,
      border: border,
      text: text,
      mutedText: mutedText,
      board: board ?? this.board,
      swatches: swatches ?? this.swatches,
      borderWidth: borderWidth,
      radius: radius,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
    );
  }

  /// Đổi theme là chuyển tức thì (MaterialApp tắt hiệu ứng theme), nên
  /// không cần nội suy từng màu.
  @override
  NotetiThemeData lerp(NotetiThemeData? other, double t) =>
      other == null || t < 0.5 ? this : other;
}
