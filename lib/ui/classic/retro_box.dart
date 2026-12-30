// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/noteti_theme.dart';

/// Thời gian / nhịp chuyển màu chung của nút khi rê chuột, chọn.
const Duration kChromeFade = Duration(milliseconds: 120);
const Curve kChromeCurve = Curves.easeOut;

/// Nút của bố cục khung và các bảng nổi. Đang chọn → nền màu nhấn. Không
/// nhận focus để phím tắt của bảng luôn chạy.
///
/// Theme có [SoftChrome]: lúc nghỉ trong suốt, không viền; chỉ hiện nền mềm
/// khi rê chuột / đang chọn. [outlined] giữ viền mờ cho thẻ trong bảng nổi.
class RetroButton extends StatefulWidget {
  const RetroButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.tooltip,
    this.selected = false,
    this.outlined = false,
    this.width,
    this.height,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool selected;
  final bool outlined;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry padding;

  @override
  State<RetroButton> createState() => _RetroButtonState();
}

class _RetroButtonState extends State<RetroButton> {
  bool _hover = false;
  bool _pressed = false;

  /// (nền, viền) theo trạng thái.
  (Color, Color) _colors(NotetiThemeData t, bool hover, bool pressed) {
    final soft = t.soft;
    if (soft == null) {
      if (widget.selected) return (t.accent, t.border);
      final tint = pressed ? 0.8 : (hover ? 0.4 : 0.0);
      return (
        Color.alphaBlend(t.accent.withValues(alpha: tint), t.button),
        t.border,
      );
    }
    if (widget.selected) return (t.accent, soft.activeBorder);
    return (
      pressed
          ? Color.lerp(soft.hover, t.accent, 0.5)!
          // Cùng tông với màu rê chuột để lúc chuyển không ngả xám.
          : soft.hover.withValues(alpha: hover ? 1 : 0),
      soft.popupBorder.withValues(alpha: widget.outlined ? 1 : 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    final enabled = widget.onPressed != null;
    final fg = !enabled
        ? (t.soft == null ? t.mutedText : t.mutedText.withValues(alpha: 0.55))
        : widget.selected
            ? t.onAccent
            : t.text;
    final (fill, border) = _colors(t, enabled && _hover, enabled && _pressed);
    Widget button = AnimatedContainer(
      duration: kChromeFade,
      curve: kChromeCurve,
      decoration: BoxDecoration(color: fill, borderRadius: t.borderRadius),
      // Viền ở lớp trên để không chiếm chỗ của nội dung.
      foregroundDecoration: BoxDecoration(
        borderRadius: t.borderRadius,
        border: Border.all(color: border, width: t.borderWidth),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onPressed,
          onHover: (v) => setState(() => _hover = v),
          onHighlightChanged: (v) => setState(() => _pressed = v),
          canRequestFocus: false,
          splashFactory: NoSplash.splashFactory,
          hoverColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: IconTheme.merge(
            data: IconThemeData(color: fg, size: 18),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: fg,
                fontSize: t.soft == null ? 11 : 11.5,
                height: 1.1,
                fontWeight: t.soft == null
                    ? null
                    : widget.selected
                        ? FontWeight.w500
                        : FontWeight.w400,
                letterSpacing: t.soft == null ? null : 0,
              ),
              child: SizedBox(
                width: widget.width,
                height: widget.height,
                child: Padding(
                  padding: widget.padding,
                  child: Center(child: widget.child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final tip = widget.tooltip;
    if (tip != null) button = Tooltip(message: tip, child: button);
    return Semantics(selected: widget.selected, child: button);
  }
}

/// Nền của bảng nổi (chọn kiểu đường, thanh nổi, bảng Toán). Theme có
/// [SoftChrome]: viền mảnh + bóng nhẹ; theme khác: bóng Material
/// [elevation], viền theo [bordered].
class PopupSurface extends StatelessWidget {
  const PopupSurface({
    super.key,
    required this.child,
    required this.elevation,
    this.radius,
    this.bordered = false,
  });

  final Widget child;
  final double elevation;

  /// Bo góc của theme không "mềm"; null = theo theme.
  final double? radius;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    final soft = t.soft;
    if (soft == null) {
      return Material(
        elevation: elevation,
        color: t.frame,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius ?? t.radius),
          side: bordered ? t.borderSide : BorderSide.none,
        ),
        child: child,
      );
    }
    final corners = BorderRadius.circular(t.radius + 3);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [soft.popupShadow],
      ),
      child: Material(
        color: soft.popup,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: corners, side: t.popupSide),
        child: child,
      ),
    );
  }
}

/// Dải nền khung với một đường kẻ phía trên (ngăn cách các vùng).
class RetroBar extends StatelessWidget {
  const RetroBar({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.topBorder = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool topBorder;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: t.frame,
        border: topBorder ? Border(top: t.borderSide) : null,
      ),
      child: child,
    );
  }
}
