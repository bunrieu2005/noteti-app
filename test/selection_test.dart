import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/canvas/element_renderer.dart';
import 'package:noteti/canvas/page_layout.dart';
import 'package:noteti/models/image_element.dart';
import 'package:noteti/models/page_document.dart';
import 'package:noteti/models/text_node.dart';
import 'package:noteti/storage/document_codec.dart';

final Uint8List _png1x1 = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==');

ImageElement _image({double x = 100, double width = 200}) => ImageElement(
    imageId: 'img', bytes: _png1x1, x: x, y: 100, width: width, height: 100);

/// Gõ chữ [text] tại [at] bằng công cụ Chữ; trả về chỉ số phần tử.
int _type(DrawingController c, String text,
    {Offset at = const Offset(100, 100)}) {
  c.tool = DrawingTool.text;
  c.startTextEdit(at: at);
  c.textInput.text = text;
  c.commitTextEdit();
  return c.elements.length - 1;
}

TextElement _text(DrawingController c, int i) => c.elements[i] as TextElement;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('chọn chung', () {
    test('selectableAt: chữ nằm trên ảnh được ưu tiên', () {
      final c = DrawingController()..insertImage(_image());
      final t = _type(c, 'xin chào', at: const Offset(150, 150));
      final p = Offset(_text(c, t).x + 4, _text(c, t).y + 4);
      expect(c.selectableAt(p), t);
      expect(c.selectableAt(const Offset(110, 105)), 0);
      expect(c.selectableAt(const Offset(900, 600)), isNull);
      c.dispose();
    });

    test('đổi sang Bút / Tẩy / Hình → bỏ chọn; Chọn / Chữ giữ chọn', () {
      final c = DrawingController()..insertImage(_image());
      c.tool = DrawingTool.text;
      expect(c.selectedIndex, 0);
      c.tool = DrawingTool.select;
      expect(c.selectedIndex, 0);
      c.tool = DrawingTool.rectangle;
      expect(c.selectedIndex, isNull);
      c.dispose();
    });

    test('tẩy quét qua chữ không xóa chữ (chỉ Delete mới xóa)', () {
      final c = DrawingController();
      final t = _text(c, _type(c, 'abc'));
      c.tool = DrawingTool.eraser;
      c.beginErase(Offset(t.x - 10, t.y + t.height / 2));
      c.eraseTo(Offset(t.x + t.width + 10, t.y + t.height / 2));
      c.endErase();
      expect(c.elements.single, isA<TextElement>());
      expect(c.canRedo, isFalse);
      c.dispose();
    });

    test('Esc bỏ chọn; Delete xóa chữ (Undo khôi phục)', () {
      final c = DrawingController();
      final t = _type(c, 'abc');
      c.select(t);
      c.escape();
      expect(c.selectedIndex, isNull);

      c.select(t);
      expect(c.deleteSelected(), isTrue);
      expect(c.elements, isEmpty);
      c.undo();
      expect(c.elements.single, isA<TextElement>());
      c.dispose();
    });
  });

  group('khối chữ', () {
    test('chữ dài tự xuống dòng trước lề phải trang', () {
      final c = DrawingController();
      final t = _text(
          c,
          _type(c, List.filled(80, 'chữ').join(' '),
              at: const Offset(900, 100)));
      expect(
          t.x + t.width,
          lessThanOrEqualTo(
              PageLayout.pageWidth - ElementRenderer.textRightPadding + 0.5));
      expect(t.height, greaterThan(t.fontSize * 2)); // nhiều dòng
      c.dispose();
    });

    test('kéo thân: di chuyển, không vượt lề trái / phải; 1 bước Undo', () {
      final c = DrawingController();
      final i = _type(c, 'abc');
      final o = _text(c, i);
      c.beginDrag(i, Offset(o.x, o.y), SelectionHandle.body);
      c.dragTo(Offset(o.x - 5000, o.y + 40));
      c.endDrag();
      expect(_text(c, i).x, 0);
      expect(_text(c, i).y, closeTo(o.y + 40, 1e-9));

      c.beginDrag(i, Offset.zero, SelectionHandle.body);
      c.dragTo(const Offset(5000, 0));
      c.endDrag();
      final moved = _text(c, i);
      expect(moved.x + moved.width,
          lessThanOrEqualTo(PageLayout.pageWidth + 1e-9));

      c.undo();
      expect(_text(c, i).x, 0);
      c.dispose();
    });

    test('kéo cạnh phải: đặt bề ngang khung → chữ xuống dòng', () {
      final c = DrawingController();
      final i = _type(c, 'một hai ba bốn năm sáu bảy tám chín mười');
      final o = _text(c, i);
      c.select(i);
      final edge = Offset(o.x + o.frameWidth, o.y + o.height / 2);
      expect(c.selectionHandleAt(edge), SelectionHandle.rightEdge);
      c.beginDrag(i, edge, SelectionHandle.rightEdge);
      c.dragTo(Offset(o.x + 80, edge.dy));
      c.endDrag();
      final t = _text(c, i);
      expect(t.boxWidth, closeTo(80, 1e-9));
      expect(t.width, lessThanOrEqualTo(80 + 1e-9));
      expect(t.height, greaterThan(o.height));
      c.undo();
      expect(_text(c, i).boxWidth, isNull);
      c.dispose();
    });

    test('kéo góc dưới-phải: đổi cỡ chữ, kẹp 10–96', () {
      final c = DrawingController();
      final i = _type(c, 'abc');
      final o = _text(c, i);
      c.select(i);
      final corner = Offset(o.x + o.frameWidth, o.y + o.height);
      expect(c.selectionHandleAt(corner), SelectionHandle.bottomRight);
      c.beginDrag(i, corner, SelectionHandle.bottomRight);
      c.dragTo(Offset(o.x + o.frameWidth * 2, o.y + o.height * 2));
      expect(_text(c, i).fontSize, closeTo(o.fontSize * 2, 1e-6));
      c.dragTo(Offset(o.x + 5000, o.y + 5000));
      expect(_text(c, i).fontSize, TextElement.maxFontSize);
      c.dragTo(Offset(o.x + 1, o.y + 1));
      expect(_text(c, i).fontSize, TextElement.minFontSize);
      c.endDrag();
      c.dispose();
    });

    test('thanh nổi: [−]/[+] cỡ chữ và đổi font — mỗi lần 1 bước Undo', () {
      final c = DrawingController();
      final i = _type(c, 'abc');
      final fs = _text(c, i).fontSize;
      c.select(i);
      c.stepSelectedFontSize(1);
      expect(_text(c, i).fontSize, fs + DrawingController.fontStep);
      c.textFont = TextFont.hand;
      expect(_text(c, i).font, TextFont.hand);
      expect(c.textFont, TextFont.hand);
      c.undo();
      expect(_text(c, i).font, TextFont.sans);
      c.undo();
      expect(_text(c, i).fontSize, fs);
      c.dispose();
    });

    test('bấm đúp sửa tại chỗ: giữ font, cỡ, bề ngang; xong vẫn chọn', () {
      final c = DrawingController();
      final i = _type(c, 'abc');
      c.select(i);
      c.textFont = TextFont.mono;
      c.beginDrag(i, Offset.zero, SelectionHandle.rightEdge);
      c.dragTo(Offset(_text(c, i).x + 300, 0));
      c.endDrag();
      final before = _text(c, i);

      c.activate(i);
      expect(c.isEditingText, isTrue);
      expect(c.textEdit.value!.font, TextFont.mono);
      expect(c.textEdit.value!.textBox, before.boxWidth);
      c.textInput.text = 'abc def';
      c.commitTextEdit();

      final after = _text(c, i);
      expect(after.text, 'abc def');
      expect(after.font, TextFont.mono);
      expect(after.fontSize, before.fontSize);
      expect(after.boxWidth, before.boxWidth);
      expect(c.selectedIndex, i);
      c.dispose();
    });
  });

  group('khối ảnh', () {
    test('kéo không vượt lề trái / phải trang', () {
      final c = DrawingController()..insertImage(_image());
      c.beginDrag(0, const Offset(150, 150), SelectionHandle.body);
      c.dragTo(const Offset(5000, 150));
      c.endDrag();
      final img = c.elements.single as ImageElement;
      expect(img.right, PageLayout.pageWidth);
      c.dispose();
    });

    test('[−]/[+], xoay 90°, mỗi thao tác 1 bước Undo', () {
      final c = DrawingController()..insertImage(_image());
      c.scaleSelectedImage(2);
      var img = c.elements.single as ImageElement;
      expect((img.width, img.height), (400.0, 200.0));
      expect((img.x + img.width / 2, img.y + img.height / 2), (200.0, 150.0));

      c.rotateSelectedImage();
      img = c.elements.single as ImageElement;
      expect(img.quarterTurns, 1);
      expect((img.width, img.height), (200.0, 400.0));

      c.undo();
      expect((c.elements.single as ImageElement).quarterTurns, 0);
      c.undo();
      expect((c.elements.single as ImageElement).width, 200);
      c.dispose();
    });

    test('đổi ảnh: giữ vị trí & bề rộng, chiều cao theo tỉ lệ ảnh mới', () {
      final c = DrawingController()..insertImage(_image());
      c.rotateSelectedImage();
      final old = c.elements.single as ImageElement;
      c.replaceImage(0,
          imageId: 'new', bytes: _png1x1, pixelWidth: 400, pixelHeight: 100);
      final img = c.elements.single as ImageElement;
      expect(img.imageId, 'new');
      expect((img.x, img.y, img.width), (old.x, old.y, old.width));
      expect(img.height, old.width / 4);
      expect(img.quarterTurns, 0);
      c.undo();
      expect((c.elements.single as ImageElement).imageId, 'img');
      c.dispose();
    });
  });

  test('lưu / mở giữ font, khung chữ và góc xoay ảnh', () {
    final doc = NotetiDocument(pages: [
      PageDocument(elements: [
        _image().copyWith(quarterTurns: 3),
        TextElement(
          x: 10,
          y: 10,
          text: 'a',
          fontSize: 20,
          color: 0,
          width: 10,
          height: 26,
          font: TextFont.hand,
          boxWidth: 150,
        ),
      ]),
    ]);
    final back = decodeDocument(encodeDocument(doc)).pages.single.elements;
    expect((back[0] as ImageElement).quarterTurns, 3);
    final t = back[1] as TextElement;
    expect(t.font, TextFont.hand);
    expect(t.boxWidth, 150);

    // File cũ (chưa có font / khung) → chữ thường, tự xuống dòng.
    final old = decodeDocument('{"format":"noteti","version":2,"pages":[{'
        '"elements":[{"type":"text","x":0,"y":0,"text":"a","fontSize":20,'
        '"color":0,"width":10,"height":26}]}]}');
    final ot = old.pages.single.elements.single as TextElement;
    expect(ot.font, TextFont.sans);
    expect(ot.boxWidth, isNull);
  });
}
