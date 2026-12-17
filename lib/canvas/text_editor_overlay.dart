// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/board_theme.dart';
import 'drawing_controller.dart';
import 'element_renderer.dart';
import 'page_layout.dart';

/// Ô nhập chữ nổi trên canvas, đặt đúng vị trí bảng và co giãn theo zoom.
///
/// - Chữ tự do: nhiều dòng; Esc hoặc bấm ra ngoài → xác nhận.
/// - Ô Array: một dòng, căn giữa ô; Enter / Esc / bấm ra ngoài → xác nhận.
///
/// Phải đặt NGOÀI vùng phím tắt của bảng để gõ "r", "a"... không đổi công cụ.
class TextEditorOverlay extends StatelessWidget {
  const TextEditorOverlay({
    super.key,
    required this.controller,
    required this.palette,
  });

  final DrawingController controller;
  final BoardPalette palette;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditSession?>(
      valueListenable: controller.textEdit,
      builder: (context, session, _) {
        if (session == null) return const SizedBox.shrink();
        return ListenableBuilder(
          listenable: controller.camera,
          builder: (context, _) {
            final cam = controller.camera;
            // Phiên gõ luôn thuộc trang đang chọn (không đổi trang khi đang gõ).
            final origin = PageLayout.origin(controller.activePageIndex);
            final pos = cam.toScreen(origin + Offset(session.x, session.y));
            final box = _TextBox(
              key: ValueKey<int>(session.id),
              controller: controller,
              fontSize: session.fontSize,
              scale: cam.scale,
              color: palette.ink(session.color),
              cellSize: session.isCell
                  ? Size(session.boxWidth * cam.scale,
                      session.boxHeight * cam.scale)
                  : null,
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [Positioned(left: pos.dx, top: pos.dy, child: box)],
            );
          },
        );
      },
    );
  }
}

class _TextBox extends StatefulWidget {
  const _TextBox({
    super.key,
    required this.controller,
    required this.fontSize,
    required this.scale,
    required this.color,
    this.cellSize,
  });

  final DrawingController controller;
  final double fontSize;
  final double scale;
  final Color color;

  /// Kích thước ô Array trên màn hình (null = chữ tự do).
  final Size? cellSize;

  @override
  State<_TextBox> createState() => _TextBoxState();
}

class _TextBoxState extends State<_TextBox> {
  final FocusNode _focus = FocusNode(debugLabel: 'text-editor');

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
    // autofocus không lấy được focus khi bảng đang giữ focus → xin trực tiếp.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _onFocusChange() {
    if (!_focus.hasFocus) widget.controller.commitTextEdit();
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChange)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final input = widget.controller.textInput;
    final screenFontSize = widget.fontSize * widget.scale;
    final style = ElementRenderer.textStyle(screenFontSize, widget.color);
    final cell = widget.cellSize;

    final Widget editor;
    if (cell != null) {
      editor = SizedBox(
        width: cell.width,
        height: cell.height,
        child: Center(
          child: TextField(
            controller: input,
            focusNode: _focus,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: style,
            cursorColor: widget.color,
            decoration: const InputDecoration.collapsed(hintText: ''),
            onSubmitted: (_) => widget.controller.commitTextEdit(),
            onTapOutside: (_) => _focus.unfocus(),
          ),
        ),
      );
    } else {
      editor = ListenableBuilder(
        listenable: input,
        builder: (context, _) {
          // Ô nhập rộng đúng bằng nội dung + chỗ cho con trỏ.
          final measured =
              ElementRenderer.measureText(input.text, screenFontSize);
          return SizedBox(
            width: measured.width + screenFontSize,
            child: TextField(
              controller: input,
              focusNode: _focus,
              maxLines: null,
              style: style,
              cursorColor: widget.color,
              decoration: const InputDecoration.collapsed(hintText: ''),
              onTapOutside: (_) => _focus.unfocus(),
            ),
          );
        },
      );
    }

    return MediaQuery.withNoTextScaling(
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape):
              widget.controller.commitTextEdit,
        },
        child: editor,
      ),
    );
  }
}
