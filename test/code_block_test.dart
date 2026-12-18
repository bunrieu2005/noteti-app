import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/code_block_renderer.dart';
import 'package:noteti/canvas/code_editor_overlay.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/canvas/page_layout.dart';
import 'package:noteti/models/code_block.dart';
import 'package:noteti/models/page_document.dart';
import 'package:noteti/models/text_node.dart';
import 'package:noteti/storage/document_codec.dart';
import 'package:noteti/storage/file_actions.dart';

const String _cpp = '#include <iostream>\n'
    'using namespace std;\n'
    'int main() {\n'
    '    cout << "Xin chao";\n'
    '    return 0;\n'
    '}';

CodeBlockElement _block(
    {String code = _cpp,
    double x = 100,
    double fontSize = 18,
    double? boxWidth}) {
  final size = CodeBlockRenderer.measure(code, CodeLanguage.cpp, fontSize,
      x: x, boxWidth: boxWidth);
  return CodeBlockElement(
    x: x,
    y: 100,
    code: code,
    language: CodeLanguage.cpp,
    fontSize: fontSize,
    width: size.width,
    height: size.height,
    boxWidth: boxWidth,
  );
}

/// Controller có sẵn 1 khối code (đang chọn).
DrawingController _withBlock([CodeBlockElement? block]) =>
    DrawingController()..insertElement(block ?? _block());

CodeBlockElement _code(DrawingController c, [int i = 0]) =>
    c.elements[i] as CodeBlockElement;

TextEditingValue _enter(String before, {int? caret}) {
  final at = caret ?? before.length;
  final old = TextEditingValue(
      text: before, selection: TextSelection.collapsed(offset: at));
  final typed = TextEditingValue(
    text: before.replaceRange(at, at, '\n'),
    selection: TextSelection.collapsed(offset: at + 1),
  );
  return const CodeAutoIndentFormatter().formatEditUpdate(old, typed);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CodeBlockRenderer', () {
    test('đo: cao theo số dòng, rộng không vượt lề phải trang', () {
      final one = _block(code: 'int a;');
      final six = _block();
      expect(six.height, greaterThan(one.height));
      final long = _block(code: 'x' * 400, x: 600);
      expect(long.x + long.width,
          lessThanOrEqualTo(PageLayout.pageWidth - 24 + 0.01));
      // Dòng quá dài tự xuống dòng → cao hơn 1 dòng.
      expect(long.height, greaterThan(_block(code: 'x', x: 600).height));
    });

    test('khung cố định hẹp → xuống dòng, cao hơn', () {
      final wide = _block(code: 'int a = 1 + 2 + 3 + 4 + 5 + 6 + 7 + 8;');
      final narrow =
          _block(code: 'int a = 1 + 2 + 3 + 4 + 5 + 6 + 7 + 8;', boxWidth: 260);
      expect(narrow.width, 260);
      expect(narrow.height, greaterThan(wide.height));
    });

    test('nút Copy nằm trong thanh tiêu đề, sát phải', () {
      final b = _block();
      final r = CodeBlockRenderer.copyButtonRect(b);
      expect(r.right, lessThanOrEqualTo(b.x + b.width));
      expect(r.left, greaterThan(b.x + b.width / 2));
      expect(r.top, greaterThan(b.y));
      expect(r.bottom, lessThan(b.y + b.fontSize * 1.7));
    });
  });

  group('chọn / kéo khối code', () {
    test('chọn được; tẩy không xóa', () {
      final c = _withBlock();
      expect(c.selectedCode, isNotNull);
      final b = _code(c);
      expect(c.selectableAt(Offset(b.x + 10, b.y + b.height / 2)), 0);
      c.tool = DrawingTool.eraser;
      c.beginErase(Offset(b.x - 5, b.y + 30));
      c.eraseTo(Offset(b.x + b.width + 5, b.y + 30));
      c.endErase();
      expect(c.elements, hasLength(1));
      c.dispose();
    });

    test('kéo góc dưới-phải: đổi cỡ chữ (12–48), 1 bước Undo', () {
      final c = _withBlock();
      final b = _code(c);
      c.beginDrag(0, Offset(b.x + b.width, b.y + b.height),
          SelectionHandle.bottomRight);
      c.dragTo(Offset(b.x + b.width * 2, b.y + b.height * 2));
      c.endDrag();
      expect(_code(c).fontSize, 36);
      c.beginDrag(0, Offset.zero, SelectionHandle.bottomRight);
      c.dragTo(Offset(b.x + 1, b.y + 1));
      c.endDrag();
      expect(_code(c).fontSize, CodeBlockElement.minFontSize);
      c.undo();
      expect(_code(c).fontSize, 36);
      c.undo();
      expect(_code(c).fontSize, 18);
      c.dispose();
    });

    test('kéo cạnh phải: khung cố định, kéo thân: di chuyển', () {
      final c = _withBlock();
      final b = _code(c);
      c.beginDrag(
          0, Offset(b.x + b.width, b.y + 40), SelectionHandle.rightEdge);
      c.dragTo(Offset(b.x + 300, b.y + 40));
      c.endDrag();
      expect(_code(c).boxWidth, 300);
      expect(_code(c).width, 300);
      c.beginDrag(0, Offset(b.x + 10, b.y + 10), SelectionHandle.body);
      c.dragTo(Offset(b.x + 60, b.y + 30));
      c.endDrag();
      expect(_code(c).x, b.x + 50);
      expect(_code(c).y, b.y + 20);
      c.dispose();
    });

    test('[−] / [+] cỡ chữ, đổi ngôn ngữ — Undo được', () {
      final c = _withBlock();
      c.stepSelectedFontSize(1);
      expect(_code(c).fontSize, 20);
      c.setSelectedCodeLanguage(CodeLanguage.python);
      expect(_code(c).language, CodeLanguage.python);
      expect(c.codeLanguage, CodeLanguage.python);
      c.undo();
      expect(_code(c).language, CodeLanguage.cpp);
      c.dispose();
    });

    test('Copy: nút trên khung và thanh nổi gọi onCopyText', () {
      final c = _withBlock();
      final copied = <String>[];
      c.onCopyText = copied.add;
      final r = CodeBlockRenderer.copyButtonRect(_code(c));
      expect(c.codeCopyButtonAt(r.center), 0);
      expect(c.codeCopyButtonAt(r.center + const Offset(0, 200)), isNull);
      c.copyCodeAt(0);
      c.copySelectedCode();
      expect(copied, [_cpp, _cpp]);
      c.dispose();
    });
  });

  group('chuyển chữ ↔ code', () {
    test('chữ → code (tự nhận Python) → chữ, Undo từng bước', () {
      final c = DrawingController();
      c.tool = DrawingTool.text;
      c.startTextEdit(at: const Offset(100, 100));
      c.textInput.text = 'def f(x):\n    return x';
      c.commitTextEdit();
      c.select(0);
      c.convertSelectedTextToCode();
      expect(_code(c).language, CodeLanguage.python);
      expect(_code(c).code, 'def f(x):\n    return x');
      expect(c.selectedCode, isNotNull);
      c.convertSelectedCodeToText();
      expect((c.elements[0] as TextElement).text, 'def f(x):\n    return x');
      c.undo();
      expect(c.elements[0], isA<CodeBlockElement>());
      c.undo();
      expect(c.elements[0], isA<TextElement>());
      c.dispose();
    });
  });

  group('sửa tại chỗ', () {
    test('công cụ Code: gõ khối mới → tạo + chọn; bấm đúp sửa → 1 bước Undo',
        () {
      final c = DrawingController()..tool = DrawingTool.code;
      c.startCodeEdit(at: const Offset(200, 200));
      expect(c.isEditingCode, isTrue);
      expect(c.textInput.language, CodeLanguage.cpp);
      c.textInput.text = 'int a = 1;\n\n\n';
      c.commitTextEdit();
      expect(_code(c).code, 'int a = 1;'); // bỏ dòng trống cuối
      expect(c.selectedIndex, 0);

      c.activate(0);
      expect(c.isEditingCode, isTrue);
      expect(c.editingIndex, 0);
      c.textInput.text = 'int a = 2;';
      c.commitTextEdit();
      expect(_code(c).code, 'int a = 2;');
      c.undo();
      expect(_code(c).code, 'int a = 1;');

      // Gõ chữ thường sau đó: ô nhập không còn tô màu code.
      c.startTextEdit(at: const Offset(50, 600));
      expect(c.textInput.language, isNull);
      c.commitTextEdit();
      c.dispose();
    });

    test('xóa hết code khi sửa → xóa khối (Undo lấy lại)', () {
      final c = _withBlock();
      c.activate(0);
      c.textInput.text = '   ';
      c.commitTextEdit();
      expect(c.elements, isEmpty);
      c.undo();
      expect(c.elements, hasLength(1));
      c.dispose();
    });

    test('Enter giữ thụt lề, +4 sau ":" hoặc "{"', () {
      expect(_enter('    x = 1').text, '    x = 1\n    ');
      expect(_enter('if x:').text, 'if x:\n    ');
      expect(_enter('  int main() {').text, '  int main() {\n      ');
      expect(_enter('a').text, 'a\n');
      final v = _enter('def f():\n    pass', caret: 8);
      expect(v.text, 'def f():\n    \n    pass');
      expect(v.selection.baseOffset, 13);
    });
  });

  group('dán', () {
    test('chuẩn hóa: \\r\\n, Tab → 4 dấu cách, bỏ dòng trống đầu/cuối', () {
      expect(FileActions.normalizePastedText('\r\n\r\n\tif x:\r\n\t\ty()\r\n'),
          '    if x:\n        y()');
    });

    test('code dài → thu nhỏ chữ cho vừa trang, nằm trong lề', () {
      final code = List.generate(60, (i) => 'a[$i] = $i;').join('\n');
      final b = FileActions.codeBlockFor(code, CodeLanguage.c,
          center: const Offset(640, 388));
      expect(b.fontSize, lessThan(CodeBlockElement.defaultFontSize));
      expect(b.fontSize, greaterThanOrEqualTo(CodeBlockElement.minFontSize));
      expect(b.x, greaterThanOrEqualTo(FileActions.pasteMargin));
      expect(b.x + b.width, lessThanOrEqualTo(PageLayout.pageWidth));
      expect(b.y, greaterThanOrEqualTo(FileActions.pasteMargin));
    });

    test('code ngắn: cỡ mặc định, đặt giữa điểm nhìn', () {
      final b = FileActions.codeBlockFor('int a;', CodeLanguage.cpp,
          center: const Offset(640, 388));
      expect(b.fontSize, CodeBlockElement.defaultFontSize);
      expect(b.x + b.width / 2, closeTo(640, 1));
      expect(b.y + b.height / 2, closeTo(388, 1));
    });

    test('chữ thường → khối chữ giữa điểm nhìn', () {
      final t = FileActions.textElementFor('Bài 1: tính tổng',
          center: const Offset(640, 388),
          fontSize: 20,
          font: TextFont.sans,
          color: 0xFF000000);
      expect(t.x + t.width / 2, closeTo(640, 1));
      expect(t.text, 'Bài 1: tính tổng');
    });
  });

  test('lưu / mở giữ nguyên khối code', () {
    final b = _block(boxWidth: 420);
    final doc = decodeDocument(encodeDocument(NotetiDocument(pages: [
      PageDocument(elements: [b]),
    ])));
    final d = doc.pages.single.elements.single as CodeBlockElement;
    expect(d.code, _cpp);
    expect(d.language, CodeLanguage.cpp);
    expect(d.fontSize, 18);
    expect(d.boxWidth, 420);
    expect(d.x, 100);
  });
}
