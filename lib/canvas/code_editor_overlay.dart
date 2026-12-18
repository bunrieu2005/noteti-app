// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/board_theme.dart';
import 'code_block_renderer.dart';
import 'drawing_controller.dart';

/// Số dấu cách cho một mức thụt lề (Tab).
const int codeIndent = 4;

/// Ô sửa khối code tại chỗ (đặt trong [TextEditorOverlay]).
///
/// Vẽ khung, thanh tiêu đề và số dòng y như trên bảng (theo zoom); ô nhập
/// nằm đúng vùng code, tô màu cú pháp khi gõ.
/// - Tab: chèn 4 dấu cách.
/// - Enter: giữ thụt lề dòng trên (+4 sau `:` hoặc `{`).
/// - Esc hoặc bấm ra ngoài: lưu.
class CodeEditBox extends StatefulWidget {
  const CodeEditBox({
    super.key,
    required this.controller,
    required this.session,
    required this.palette,
    required this.scale,
  });

  final DrawingController controller;
  final TextEditSession session;
  final CodePalette palette;
  final double scale;

  @override
  State<CodeEditBox> createState() => _CodeEditBoxState();
}

const double _cursorWidth = 2;

/// Phần bề rộng EditableText giữ cho con trỏ (cursorWidth + khe 1px).
const double _caretMargin = _cursorWidth + 1;

class _CodeEditBoxState extends State<CodeEditBox> {
  final FocusNode _focus = FocusNode(debugLabel: 'code-editor');

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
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

  /// Thay vùng chọn bằng [text] (Tab → 4 dấu cách).
  void _insert(String text) {
    final input = widget.controller.textInput;
    final v = input.value;
    final sel = v.selection;
    if (!sel.isValid) return;
    input.value = TextEditingValue(
      text: v.text.replaceRange(sel.start, sel.end, text),
      selection: TextSelection.collapsed(offset: sel.start + text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final input = widget.controller.textInput..palette = widget.palette;
    final fs = s.fontSize * widget.scale;

    return MediaQuery.withNoTextScaling(
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape):
              widget.controller.commitTextEdit,
          const SingleActivator(LogicalKeyboardKey.tab): () =>
              _insert(' ' * codeIndent),
        },
        child: ListenableBuilder(
          listenable: input,
          builder: (context, _) {
            final layout = CodeBlockRenderer.layout(
              code: input.text,
              language: s.language!,
              fontSize: s.fontSize,
              x: s.x,
              boxWidth: s.textBox,
              palette: widget.palette,
              scale: widget.scale,
              withCode: false,
            );
            return SizedBox(
              width: layout.width,
              height: layout.height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _ChromePainter(layout, widget.palette),
                    ),
                  ),
                  Positioned(
                    left: layout.codeOrigin.dx,
                    top: layout.codeOrigin.dy,
                    width: layout.codeWidth + _caretMargin,
                    child: TextField(
                      controller: input,
                      focusNode: _focus,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      style:
                          CodeBlockRenderer.codeStyle(fs, widget.palette.text),
                      strutStyle: CodeBlockRenderer.codeStrut(fs),
                      cursorWidth: _cursorWidth,
                      cursorColor: widget.palette.text,
                      inputFormatters: const <TextInputFormatter>[
                        CodeAutoIndentFormatter(),
                      ],
                      decoration: const InputDecoration.collapsed(hintText: ''),
                      onTapOutside: (_) => _focus.unfocus(),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ChromePainter extends CustomPainter {
  _ChromePainter(this.layout, this.palette);

  final CodeLayout layout;
  final CodePalette palette;

  @override
  void paint(Canvas canvas, Size size) =>
      CodeBlockRenderer.paintLayout(canvas, layout, Offset.zero, palette,
          withCode: false);

  @override
  bool shouldRepaint(_ChromePainter old) =>
      !identical(old.layout, layout) || old.palette != palette;
}

/// Enter trong khối code: dòng mới giữ thụt lề của dòng trên; dòng trên kết
/// thúc bằng `:` (Python) hoặc `{` (C/C++) thì thụt thêm [codeIndent].
class CodeAutoIndentFormatter extends TextInputFormatter {
  const CodeAutoIndentFormatter();

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final old = oldValue.selection;
    final sel = newValue.selection;
    if (!old.isValid || !sel.isValid || !sel.isCollapsed) return newValue;
    final text = newValue.text;
    final at = sel.start;
    // Chỉ xử lý đúng 1 ký tự '\n' vừa gõ thay cho vùng chọn cũ.
    if (at < 1 ||
        old.start != at - 1 ||
        text.length != oldValue.text.length - (old.end - old.start) + 1 ||
        text[at - 1] != '\n') {
      return newValue;
    }
    final lineStart = at >= 2 ? text.lastIndexOf('\n', at - 2) + 1 : 0;
    final prev = text.substring(lineStart, at - 1);
    var indent = prev.length - prev.trimLeft().length;
    final trimmed = prev.trimRight();
    if (trimmed.endsWith(':') || trimmed.endsWith('{')) indent += codeIndent;
    if (indent == 0) return newValue;
    final pad = ' ' * indent;
    return TextEditingValue(
      text: text.replaceRange(at, at, pad),
      selection: TextSelection.collapsed(offset: at + indent),
    );
  }
}
