// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../board_theme.dart';

/// Kiểu bố cục khung giao diện.
enum NotetiLayout {
  /// Khung cửa sổ retro: menu bar · cột công cụ · khung canvas ·
  /// bảng màu.
  classicFrame,

  /// Canvas tràn màn hình + thanh công cụ nổi tối giản.
  floating,
}

/// Lớp "mềm" của khung giao diện: nút nghỉ trong suốt, bảng nổi có bóng
/// nhẹ. Theme không khai báo thì giữ nút có viền và bóng Material như cũ.
@immutable
class SoftChrome {
  const SoftChrome({
    required this.hover,
    required this.activeBorder,
    required this.onAccent,
    required this.popup,
    required this.popupBorder,
    required this.popupShadow,
  });

  /// Nền nút khi rê chuột.
  final Color hover;

  /// Viền mảnh và chữ / icon của nút đang chọn (nền là màu nhấn).
  final Color activeBorder;
  final Color onAccent;

  /// Nền, viền, bóng của bảng nổi (menu, hộp thoại, thanh nổi...).
  final Color popup;
  final Color popupBorder;
  final BoxShadow popupShadow;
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
    this.soft,
  });

  /// Khóa ổn định (sau này dùng để lưu lựa chọn ra file).
  final String id;

  /// Tên hiện trong menu Theme.
  final String name;

  final NotetiLayout layout;
  final Brightness brightness;

  /// Nền khung (menu, thanh dưới, cột công cụ).
  final Color frame;

  /// Nền nút / ô công cụ ở trạng thái thường.
  final Color button;

  /// Màu nhấn: nút đang chọn, mục menu đang rê chuột.
  final Color accent;

  /// Màu viền sắc nét.
  final Color border;

  /// Màu chữ và icon.
  final Color text;

  /// Chữ phụ (tên file, nút bị vô hiệu).
  final Color mutedText;

  /// Màu mặt bảng: nền canvas mặc định, lưới, vòng tẩy, đổi màu mực.
  final BoardPalette board;

  /// Bảng màu vẽ mặc định. Bố cục khung xếp thành 2 hàng.
  final List<int> swatches;

  final double borderWidth;

  /// Bo góc chung của nút, ô màu, thẻ.
  final double radius;

  final String? fontFamily;
  final List<String>? fontFamilyFallback;

  /// null = kiểu nút có viền, bảng nổi bóng Material.
  final SoftChrome? soft;

  bool get isDark => brightness == Brightness.dark;

  BorderRadius get borderRadius => BorderRadius.circular(radius);

  BorderSide get borderSide => BorderSide(color: border, width: borderWidth);

  /// Chữ / icon trên nền màu nhấn.
  Color get onAccent => soft?.onAccent ?? text;

  /// Viền đánh dấu đang chọn / đang rê chuột.
  Color get activeBorder => soft?.activeBorder ?? border;

  /// Viền nút đang chọn trên thanh nổi (null = không viền).
  BorderSide? get activeSide =>
      soft == null ? null : BorderSide(color: soft!.activeBorder);

  Color get popupColor => soft?.popup ?? frame;
  BorderSide get popupSide =>
      soft == null ? borderSide : BorderSide(color: soft!.popupBorder);

  static NotetiThemeData of(BuildContext context) =>
      Theme.of(context).extension<NotetiThemeData>()!;

  /// [ThemeData] Material tương ứng: màu, bo góc, font cho menu/tooltip/nút.
  ThemeData toMaterialTheme() {
    final soft = this.soft;
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    ).copyWith(
      surface: frame,
      onSurface: text,
      onSurfaceVariant: mutedText,
      secondaryContainer: accent,
      onSecondaryContainer: onAccent,
      outline: activeBorder,
      outlineVariant: soft?.popupBorder ?? border.withValues(alpha: 0.4),
    );
    final shape = RoundedRectangleBorder(borderRadius: borderRadius);
    final boxedShape =
        RoundedRectangleBorder(borderRadius: borderRadius, side: popupSide);
    // Phủ lên nền bảng nổi ra đúng màu hồng phấn; phủ lên nút đang chọn thì
    // không làm mất màu nhấn.
    final softOverlay = WidgetStatePropertyAll(accent.withValues(alpha: 0.38));
    // Material chỉ nhận màu bóng, không nhận BoxShadow → pha đậm hơn chút.
    final softShadow = soft?.popupShadow.color.withValues(alpha: 0.4);
    final menuItemStyle = ButtonStyle(
      shape: WidgetStatePropertyAll(shape),
      foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled) ? mutedText : text),
      iconColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled) ? mutedText : text),
      overlayColor: soft != null
          ? softOverlay
          : WidgetStatePropertyAll(accent.withValues(alpha: 0.55)),
      minimumSize: const WidgetStatePropertyAll(Size(48, 30)),
      padding:
          const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
      visualDensity: VisualDensity.compact,
    );

    final base = ThemeData(
      colorScheme: scheme,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      scaffoldBackgroundColor: frame,
      dividerColor: soft != null ? border : border.withValues(alpha: 0.4),
      extensions: <ThemeExtension<dynamic>>[this],
    );
    return base.copyWith(
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: text,
          borderRadius: BorderRadius.circular(4),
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
          backgroundColor: WidgetStatePropertyAll(soft?.popup ?? button),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(3),
          shadowColor:
              softShadow == null ? null : WidgetStatePropertyAll(softShadow),
          shape: WidgetStatePropertyAll(boxedShape),
          padding:
              const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 2)),
        ),
      ),
      menuButtonTheme: MenuButtonThemeData(
        style: soft == null
            ? menuItemStyle
            : menuItemStyle.copyWith(
                textStyle: WidgetStatePropertyAll(
                  base.textTheme.labelLarge!.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      letterSpacing: 0),
                ),
              ),
      ),
      dialogTheme: soft == null
          ? null
          : DialogThemeData(
              backgroundColor: soft.popup,
              surfaceTintColor: Colors.transparent,
              elevation: 6,
              shadowColor: softShadow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius + 3),
                side: popupSide,
              ),
            ),
      popupMenuTheme: PopupMenuThemeData(
        color: button,
        surfaceTintColor: Colors.transparent,
        shape: soft != null ? boxedShape : null,
        textStyle: TextStyle(color: text),
      ),
      iconTheme: soft == null ? null : base.iconTheme.copyWith(color: text),
      filledButtonTheme: soft == null
          ? null
          : FilledButtonThemeData(style: FilledButton.styleFrom(shape: shape)),
      iconButtonTheme: soft != null
          ? IconButtonThemeData(
              style: IconButton.styleFrom(shape: shape, foregroundColor: text)
                  .copyWith(overlayColor: softOverlay))
          : null,
      textButtonTheme: soft != null
          ? TextButtonThemeData(
              style: TextButton.styleFrom(shape: shape, foregroundColor: text)
                  .copyWith(overlayColor: softOverlay))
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
      soft: soft,
    );
  }

  /// Đổi theme là chuyển tức thì (MaterialApp tắt hiệu ứng theme), nên
  /// không cần nội suy từng màu.
  @override
  NotetiThemeData lerp(NotetiThemeData? other, double t) =>
      other == null || t < 0.5 ? this : other;
}
