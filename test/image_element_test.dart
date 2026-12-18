import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/canvas/image_cache.dart';
import 'package:noteti/models/image_element.dart';
import 'package:noteti/models/page_document.dart';
import 'package:noteti/models/stroke.dart';
import 'package:noteti/models/stroke_point.dart';
import 'package:noteti/storage/document_codec.dart';
import 'package:noteti/storage/image_importer.dart';
import 'package:noteti/storage/png_exporter.dart';
import 'package:noteti/ui/app_settings.dart';
import 'package:noteti/ui/theme/themes.dart';

/// PNG 1 × 1 px hợp lệ.
final Uint8List _png1x1 = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==');

ImageElement _image({
  String id = 'img1',
  double x = 100,
  double y = 100,
  double width = 200,
  double height = 100,
}) =>
    ImageElement(
      imageId: id,
      bytes: _png1x1,
      x: x,
      y: y,
      width: width,
      height: height,
    );

void _drawLine(DrawingController c, double y) {
  c.smartShape = false;
  c.beginStroke(StrokePoint(0, y), pressureSensitive: false);
  for (var x = 5.0; x <= 400; x += 5) {
    c.extendStroke(StrokePoint(x, y));
  }
  c.endStroke();
}

/// Tạo PNG [w] × [h] px (phải chạy trong runAsync).
Future<Uint8List> _makePng(int w, int h) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      ui.Paint()..color = const ui.Color(0xFF3366FF));
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('controller', () {
    test('chèn ảnh = 1 bước Undo, ảnh được chọn ngay, công cụ giữ nguyên', () {
      final c = DrawingController()..tool = DrawingTool.pen;
      c.insertImage(_image());
      expect(c.elements.single, isA<ImageElement>());
      expect(c.selectedIndex, 0);
      expect(c.tool, DrawingTool.pen);

      c.undo();
      expect(c.elements, isEmpty);
      expect(c.selectedIndex, isNull);
      c.redo();
      expect(c.elements.single, isA<ImageElement>());
      c.dispose();
    });

    test('kéo di chuyển ảnh = 1 bước Undo', () {
      final c = DrawingController()..insertImage(_image());
      c.beginDrag(0, const Offset(150, 150), SelectionHandle.body);
      c.dragTo(const Offset(160, 155));
      c.dragTo(const Offset(200, 170));
      c.endDrag();
      final moved = c.elements.single as ImageElement;
      expect((moved.x, moved.y), (150.0, 120.0));
      expect((moved.width, moved.height), (200.0, 100.0));

      c.undo();
      final back = c.elements.single as ImageElement;
      expect((back.x, back.y), (100.0, 100.0));
      c.dispose();
    });

    test('kéo góc đổi cỡ giữ tỉ lệ', () {
      final c = DrawingController()..insertImage(_image());
      final handle = c.selectionHandleAt(const Offset(301, 199));
      expect(handle, SelectionHandle.bottomRight);
      c.beginDrag(0, const Offset(300, 200), handle!);
      c.dragTo(const Offset(500, 220));
      c.endDrag();
      final r = c.elements.single as ImageElement;
      expect((r.x, r.y), (100.0, 100.0));
      expect(r.width / r.height, closeTo(2, 1e-9));
      expect(r.width, 400);
      c.dispose();
    });

    test('bấm rồi thả không kéo → không ghi lịch sử', () {
      final c = DrawingController()..insertImage(_image());
      c.undo();
      c.redo();
      expect(c.canRedo, isFalse);
      c.beginDrag(0, const Offset(150, 150), SelectionHandle.body);
      c.endDrag();
      c.undo();
      expect(c.elements, isEmpty,
          reason: 'Undo phải bỏ lệnh chèn, '
              'không phải một lệnh kéo rỗng');
      c.dispose();
    });

    test('Delete xóa ảnh đang chọn; Undo khôi phục đúng chỗ', () {
      final c = DrawingController();
      _drawLine(c, 10);
      c.insertImage(_image());
      _drawLine(c, 50);
      c.tool = DrawingTool.select;
      c.select(1);
      expect(c.deleteSelected(), isTrue);
      expect(c.elements.whereType<ImageElement>(), isEmpty);
      expect(c.elements, hasLength(2));
      expect(c.deleteSelected(), isFalse);

      c.undo();
      expect(c.elements[1], isA<ImageElement>());
      c.dispose();
    });

    test('tẩy quét qua ảnh không xóa ảnh, chỉ xóa nét đè lên', () {
      final c = DrawingController()..insertImage(_image());
      c.tool = DrawingTool.pen;
      c.select(null);
      _drawLine(c, 150); // nét cắt ngang ảnh
      c.beginErase(const Offset(150, 0));
      c.eraseTo(const Offset(150, 400));
      c.endErase();
      expect(c.elements.single, isA<ImageElement>());
      c.dispose();
    });

    test('đổi sang công cụ khác Chọn → bỏ chọn ảnh', () {
      final c = DrawingController()..tool = DrawingTool.select;
      c.insertImage(_image());
      expect(c.selectedIndex, 0);
      c.tool = DrawingTool.eraser;
      expect(c.selectedIndex, isNull);
      c.dispose();
    });

    test('selectableAt chọn ảnh trên cùng, bỏ qua nét', () {
      final c = DrawingController()
        ..insertImage(_image(id: 'a'))
        ..insertImage(_image(id: 'b', x: 150));
      _drawLine(c, 150);
      expect(c.selectableAt(const Offset(200, 150)), 1);
      expect(c.selectableAt(const Offset(120, 150)), 0);
      expect(c.selectableAt(const Offset(20, 20)), isNull);
      c.dispose();
    });
  });

  group('lưu file v3', () {
    test('round-trip: ảnh lưu 1 lần trong bảng "images", vị trí giữ nguyên',
        () {
      final a = _image(id: 'a');
      final moved = a.copyWith(x: 300);
      final doc = NotetiDocument(pages: [
        PageDocument(elements: [a]),
        PageDocument(elements: [moved, _image(id: 'b')]),
      ]);
      final json = jsonDecode(encodeDocument(doc)) as Map<String, Object?>;
      expect(json['version'], 3);
      final images = json['images']! as Map<String, Object?>;
      expect(images.keys, unorderedEquals(['a', 'b']));

      final back = decodeDocument(encodeDocument(doc));
      final p2 = back.pages[1].elements;
      final img = p2.first as ImageElement;
      expect(img.imageId, 'a');
      expect(
          (img.x, img.y, img.width, img.height), (300.0, 100.0, 200.0, 100.0));
      expect(img.bytes, _png1x1);
      // Hai phần tử cùng ảnh dùng chung 1 mảng bytes.
      expect(
          identical(
              (back.pages[0].elements.single as ImageElement).bytes, img.bytes),
          isTrue);
    });

    test('không có ảnh → không ghi bảng "images"', () {
      final json = jsonDecode(encodeDocument(NotetiDocument(pages: [
        PageDocument(),
      ]))) as Map<String, Object?>;
      expect(json.containsKey('images'), isFalse);
    });

    test('thiếu dữ liệu ảnh → FormatException rõ ràng', () {
      expect(
        () => decodeDocument('{"format":"noteti","version":3,"pages":[{'
            '"elements":[{"type":"image","image":"x","x":0,"y":0,'
            '"width":10,"height":10}]}]}'),
        throwsA(isA<FormatException>().having(
            (e) => e.message, 'message', contains('thiếu dữ liệu ảnh'))),
      );
    });

    test('base64 hỏng → FormatException', () {
      expect(
        () => decodeDocument('{"format":"noteti","version":3,"pages":[],'
            '"images":{"x":"không phải base64!"}}'),
        throwsFormatException,
      );
    });

    test('file v2 (không ảnh) vẫn mở được', () {
      final doc = decodeDocument('{"format":"noteti","version":2,'
          '"pages":[{"elements":[]}]}');
      expect(doc.pages, hasLength(1));
    });
  });

  group('ảnh thật (giải mã)', () {
    setUp(ImageDecodeCache.clear);

    testWidgets('xuất PNG có ảnh: chờ giải mã xong rồi vẽ', (tester) async {
      final png = await tester.runAsync(() async {
        final bytes = await _makePng(40, 20);
        return PngExporter.export(
          elements: [
            ImageElement(
                imageId: 'export',
                bytes: bytes,
                x: 0,
                y: 0,
                width: 40,
                height: 20),
          ],
          palette: NotetiThemes.pastelRetro.board,
          background: BoardBackground.plain,
          showIndices: false,
          area: ExportArea.content,
        );
      });
      expect(png, isNotNull);
      // Ảnh đã nằm sẵn trong cache sau khi xuất.
      expect(
          ImageDecodeCache.get(ImageElement(
              imageId: 'export',
              bytes: _png1x1,
              x: 0,
              y: 0,
              width: 1,
              height: 1)),
          isNotNull);
    });

    testWidgets('ảnh quá to được thu nhỏ còn cạnh dài 2560 px', (tester) async {
      final size = await tester.runAsync(() async {
        final prepared = await ImageImporter.prepare(await _makePng(3000, 600));
        final s = (prepared.width, prepared.height);
        // Dữ liệu lưu cũng là bản đã thu nhỏ.
        final codec = await ui.instantiateImageCodec(prepared.bytes);
        final frame = await codec.getNextFrame();
        final stored = (frame.image.width, frame.image.height);
        frame.image.dispose();
        prepared.image.dispose();
        return (s, stored);
      });
      expect(size!.$1, (2560, 512));
      expect(size.$2, (2560, 512));
    });

    testWidgets('dữ liệu không phải ảnh → FormatException', (tester) async {
      final error = await tester.runAsync(() async {
        try {
          await ImageImporter.prepare(Uint8List.fromList([1, 2, 3, 4]));
          return null;
        } catch (e) {
          return e;
        }
      });
      expect(error, isA<FormatException>());
    });
  });

  test('Stroke vẫn mã hóa như cũ khi có ảnh cùng trang', () {
    final doc = NotetiDocument(pages: [
      PageDocument(elements: [
        _image(),
        Stroke(
          points: const [StrokePoint(0, 0, 0.5), StrokePoint(10, 10, 0.5)],
          color: 0xFF000000,
          width: 2,
          pressureSensitive: false,
        ),
      ]),
    ]);
    final back = decodeDocument(encodeDocument(doc));
    expect(back.pages.single.elements.last, isA<Stroke>());
  });
}
