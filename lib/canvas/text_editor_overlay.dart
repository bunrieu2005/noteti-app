// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../character/character_geometry.dart';
import '../models/text_node.dart';
import '../ui/board_theme.dart';
import 'character_painter.dart';
import 'character_renderer.dart';
import 'code_editor_overlay.dart';
import 'drawing_controller.dart';
import 'element_renderer.dart';

/// Ô nhập chữ nổi trên canvas, đặt đúng vị trí bảng và co giãn theo zoom.
///
/// - Chữ tự do: nhiều dòng; Esc hoặc bấm ra ngoài → xác nhận.
/// - Ô Array: một dòng, căn giữa ô; Enter / Esc / bấm ra ngoài → xác nhận.
/// - Bong bóng thoại: tự xuống dòng, khung giãn theo chữ; Enter / Esc / bấm
///   ra ngoài → xác nhận.
/// - Khối code: xem [CodeEditBox].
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
            final origin = controller.layout.origin(controller.activePageIndex);
            final pos = cam.toScreen(origin + Offset(session.x, session.y));
            final Widget box = session.isCode
                ? CodeEditBox(
                    key: ValueKey<int>(session.id),
                    controller: controller,
                    session: session,
                    palette: palette.code,
                    scale: cam.scale,
                  )
                : _TextBox(
                    key: ValueKey<int>(session.id),
                    controller: controller,
                    fontSize: session.fontSize,
                    font: session.font,
                    scale: cam.scale,
                    wrapWidth: ElementRenderer.textWrapWidth(
                            session.x, session.fontSize, session.textBox) *
                        cam.scale,
                    color: palette.ink(session.color),
                    cellSize: session.isCell
                        ? Size(session.boxWidth * cam.scale,
                            session.boxHeight * cam.scale)
                        : null,
                    bubble: session.isBubble,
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
    required this.font,
    required this.scale,
    required this.wrapWidth,
    required this.color,
    this.cellSize,
    this.bubble = false,
  });

  final DrawingController controller;
  final double fontSize;
  final TextFont font;
  final double scale;

  /// Bề rộng xuống dòng trên màn hình (tới lề phải trang).
  final double wrapWidth;
  final Color color;

  /// Kích thước ô Array trên màn hình (null = chữ tự do).
  final Size? cellSize;

  /// Bong bóng thoại của nhân vật.
  final bool bubble;

  @override
  State<_TextBox> createState() => _TextBoxState();
}

/// Ô Array luôn dùng chữ thường; chữ tự do dùng kiểu đã chọn.
TextFont _fontOf(_TextBox box) =>
    box.cellSize != null ? TextFont.sans : box.font;

const double _cursorWidth = 2;

/// Phần bề rộng EditableText giữ cho con trỏ (cursorWidth + khe 1px).
const double _caretMargin = _cursorWidth + 1;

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
    final style = ElementRenderer.textStyle(screenFontSize, widget.color,
        font: _fontOf(widget));
    final cell = widget.cellSize;

    final Widget editor;
    if (cell != null && widget.bubble) {
      editor = SizedBox(
        // Chừa chỗ con trỏ để chữ xuống dòng đúng như khi vẽ.
        width: cell.width + _caretMargin,
        height: cell.height,
        child: Center(
          child: TextField(
            controller: input,
            focusNode: _focus,
            maxLines: null,
            // Không phải ô "multiline" → Enter là xác nhận.
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              LengthLimitingTextInputFormatter(
                  CharacterGeometry.bubbleMaxChars),
            ],
            textAlign: TextAlign.center,
            style: CharacterRenderer.bubbleStyle(screenFontSize, widget.font),
            strutStyle: StrutStyle.disabled,
            cursorWidth: _cursorWidth,
            // Giấy bong bóng luôn trắng, không theo theme.
            cursorColor: CharacterPainter.outline,
            decoration: const InputDecoration.collapsed(hintText: ''),
            onSubmitted: (_) => widget.controller.commitTextEdit(),
            onTapOutside: (_) => _focus.unfocus(),
          ),
        ),
      );
    } else if (cell != null) {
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
          // Ô nhập rộng bằng nội dung + chỗ cho con trỏ, tối đa tới lề phải
          // trang → chữ xuống dòng đúng chỗ như khi đã xác nhận.
          final measured = ElementRenderer.measureText(
              input.text, screenFontSize,
              font: widget.font, maxWidth: widget.wrapWidth);
          return SizedBox(
            width: math.min(measured.width + screenFontSize,
                widget.wrapWidth + _caretMargin),
            child: TextField(
              controller: input,
              focusNode: _focus,
              maxLines: null,
              style: style,
              cursorWidth: _cursorWidth,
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
          // Ô mảng / bảng mô phỏng: Tab → lưu và sửa tiếp ô kế.
          if (cell != null)
            const SingleActivator(LogicalKeyboardKey.tab): () =>
                widget.controller.editNextSimCell() ||
                widget.controller.editNextAlgebraSlot(),
        },
        child: editor,
      ),
    );
  }
}
