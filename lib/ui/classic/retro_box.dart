// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/noteti_theme.dart';

/// Nút ô vuông có viền của bố cục khung: nền [NotetiThemeData.button],
/// đang chọn → nền màu nhấn. Không có hiệu ứng gợn sóng (retro: đổi màu tức
/// thì) và không nhận focus để phím tắt của bảng luôn chạy.
class RetroButton extends StatelessWidget {
  const RetroButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.tooltip,
    this.selected = false,
    this.width,
    this.height,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool selected;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    final fg = onPressed == null ? t.mutedText : t.text;
    final shape = RoundedRectangleBorder(
        side: t.borderSide, borderRadius: t.borderRadius);
    Widget button = Material(
      color: selected ? t.accent : t.button,
      shape: shape,
      child: InkWell(
        onTap: onPressed,
        customBorder: shape,
        canRequestFocus: false,
        splashFactory: NoSplash.splashFactory,
        hoverColor: t.accent.withValues(alpha: selected ? 0 : 0.4),
        highlightColor: t.accent.withValues(alpha: 0.8),
        child: IconTheme.merge(
          data: IconThemeData(color: fg, size: 18),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: fg, fontSize: 11, height: 1.1),
            child: SizedBox(
              width: width,
              height: height,
              child: Padding(padding: padding, child: Center(child: child)),
            ),
          ),
        ),
      ),
    );
    final tip = tooltip;
    if (tip != null) button = Tooltip(message: tip, child: button);
    return Semantics(selected: selected, child: button);
  }
}

/// Khung canvas: viền chìm nhẹ (bevel) + viền sắc nét bên trong.
///
/// Chỉ là trang trí tĩnh; [child] nằm trong [RepaintBoundary] riêng nên mỗi
/// lần vẽ nét chỉ lớp canvas vẽ lại, khung không bị vẽ lại.
class SunkenFrame extends StatelessWidget {
  const SunkenFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    final shadow = BorderSide(color: t.bevelShadow, width: 2);
    final light = BorderSide(color: t.bevelLight, width: 2);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: shadow, left: shadow, bottom: light, right: light),
      ),
      child: Container(
        decoration: BoxDecoration(border: Border.fromBorderSide(t.borderSide)),
        child: RepaintBoundary(child: child),
      ),
    );
  }
}

/// Dải nền khung với một đường viền phía trên (ngăn cách các vùng).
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
