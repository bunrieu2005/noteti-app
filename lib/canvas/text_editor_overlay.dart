// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/board_theme.dart';
import 'drawing_controller.dart';
import 'element_renderer.dart';

/// Ô nhập chữ nổi trên canvas, đặt đúng vị trí bảng và co giãn theo zoom.
///
/// Esc hoặc bấm ra ngoài → xác nhận. Phải đặt NGOÀI vùng phím tắt của bảng
/// để gõ "r", "a"... không bị đổi công cụ.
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
            final pos = cam.toScreen(Offset(session.x, session.y));
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: pos.dx,
                  top: pos.dy,
                  child: _TextBox(
                    key: ValueKey<int>(session.id),
                    controller: controller,
                    fontSize: session.fontSize,
                    scale: cam.scale,
                    color: palette.ink(session.color),
                  ),
                ),
              ],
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
  });

  final DrawingController controller;
  final double fontSize;
  final double scale;
  final Color color;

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

    return MediaQuery.withNoTextScaling(
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape):
              widget.controller.commitTextEdit,
        },
        child: ListenableBuilder(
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
        ),
      ),
    );
  }
}
