import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/models/array_element.dart';
import 'package:noteti/models/page_document.dart';
import 'package:noteti/models/shape.dart';
import 'package:noteti/models/stroke.dart';
import 'package:noteti/models/stroke_point.dart';
import 'package:noteti/models/text_node.dart';

/// Kẻ một nét tay ngang (tắt Smart Shape để giữ nguyên là nét tay).
void _drawLine(DrawingController c, double y) {
  final smart = c.smartShape;
  c.smartShape = false;
  c.beginStroke(StrokePoint(0, y), pressureSensitive: false);
  for (var x = 5.0; x <= 100; x += 5) {
    c.extendStroke(StrokePoint(x, y));
  }
  c.endStroke();
  c.smartShape = smart;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // để đo chữ bằng TextPainter

  test('vẽ → undo → redo', () {
    final c = DrawingController();
    _drawLine(c, 10);
    _drawLine(c, 50);
    expect(c.elements, hasLength(2));

    c.undo();
    expect(c.elements, hasLength(1));
    expect(c.canRedo, isTrue);

    c.redo();
    expect(c.elements, hasLength(2));
    c.dispose();
  });

  test('một lượt tẩy xóa nhiều nét = 1 lệnh undo, giữ thứ tự', () {
    final c = DrawingController();
    _drawLine(c, 10);
    _drawLine(c, 50);
    _drawLine(c, 90);
    final original = List.of(c.elements);

    c.beginErase(const Offset(50, 0));
    c.eraseTo(const Offset(50, 100));
    c.endErase();
    expect(c.elements, isEmpty);

    c.undo();
    expect(c.elements, orderedEquals(original));

    c.redo();
    expect(c.elements, isEmpty);
    c.dispose();
  });

  test('tẩy chỉ một nét ở giữa rồi undo trả về đúng vị trí', () {
    final c = DrawingController();
    _drawLine(c, 10);
    _drawLine(c, 50);
    _drawLine(c, 90);
    final original = List.of(c.elements);

    c.beginErase(const Offset(50, 50));
    c.endErase();
    expect(c.elements, [original[0], original[2]]);

    c.undo();
    expect(c.elements, orderedEquals(original));
    c.dispose();
  });

  test('nét mới xóa lịch sử redo', () {
    final c = DrawingController();
    _drawLine(c, 10);
    c.undo();
    expect(c.canRedo, isTrue);
    _drawLine(c, 20);
    expect(c.canRedo, isFalse);
    c.dispose();
  });

  test('bán kính tẩy tính theo pixel màn hình khi zoom', () {
    final c = DrawingController();
    _drawLine(c, 0);
    c.camera.zoomAt(Offset.zero, 4); // radius world = 10 / 4 = 2.5
    c.beginErase(const Offset(50, 8)); // cách nét 8 > 2.5 + 1.5
    c.endErase();
    expect(c.elements, hasLength(1));
    c.dispose();
  });

  group('hình khối', () {
    test('kéo tạo hình chữ nhật, Shift ép thành hình vuông', () {
      final c = DrawingController();
      c.beginShape(ShapeKind.rectangle, Offset.zero);
      c.updateShape(const Offset(40, 20), constrain: true);
      c.endShape();
      final s = c.elements.single as ShapeElement;
      expect((s.x2, s.y2), (40.0, 40.0));
      c.dispose();
    });

    test('bấm nhầm (kéo quá ngắn) không tạo hình', () {
      final c = DrawingController();
      c.beginShape(ShapeKind.ellipse, Offset.zero);
      c.updateShape(const Offset(1, 1));
      c.endShape();
      expect(c.elements, isEmpty);
      expect(c.canUndo, isFalse);
      c.dispose();
    });
  });

  group('Smart Shape', () {
    test('Draw & Hold nắn thẳng: Ctrl+Z lần 1 trả lại nét tay gốc', () {
      final c = DrawingController();
      c.beginStroke(const StrokePoint(0, 100), pressureSensitive: false);
      for (var x = 5.0; x <= 200; x += 5) {
        c.extendStroke(StrokePoint(x, 100 + (x % 10 == 0 ? 1 : -1)));
      }
      expect(c.trySnapActiveStroke(), isTrue);
      c.endStroke();
      final line = c.elements.single as ShapeElement;
      expect(line.kind, ShapeKind.line);
      expect(line.y1, line.y2);

      c.undo();
      expect(c.elements.single, isA<Stroke>());
      c.undo();
      expect(c.elements, isEmpty);
      c.redo();
      c.redo();
      expect(c.elements.single, isA<ShapeElement>());
      c.dispose();
    });

    test('nhấc bút là nắn ngay, không cần giữ yên', () {
      final c = DrawingController();
      c.beginStroke(const StrokePoint(0, 0), pressureSensitive: false);
      for (var x = 5.0; x <= 150; x += 5) {
        c.extendStroke(StrokePoint(x, x * 0.02));
      }
      c.endStroke(); // không gọi trySnapActiveStroke
      expect((c.elements.single as ShapeElement).kind, ShapeKind.line);
      c.undo();
      expect(c.elements.single, isA<Stroke>());
      c.dispose();
    });

    test('tắt Smart Shape → không nắn, không gộp Array', () {
      final c = DrawingController()..smartShape = false;
      c.beginStroke(const StrokePoint(0, 0), pressureSensitive: false);
      c.extendStroke(const StrokePoint(50, 0));
      c.extendStroke(const StrokePoint(100, 0));
      expect(c.trySnapActiveStroke(), isFalse);
      c.endStroke();

      c.beginShape(ShapeKind.rectangle, const Offset(0, 100));
      c.updateShape(const Offset(200, 150));
      c.endShape();
      c.beginShape(ShapeKind.line, const Offset(100, 95));
      c.updateShape(const Offset(100, 155));
      c.endShape();
      expect(c.elements, hasLength(3));
      expect(c.elements.whereType<ArrayElement>(), isEmpty);
      c.dispose();
    });
  });

  group('Array', () {
    DrawingController withArray() {
      final c = DrawingController();
      c.beginShape(ShapeKind.rectangle, Offset.zero);
      c.updateShape(const Offset(200, 50));
      c.endShape();
      c.beginShape(ShapeKind.line, const Offset(100, -4));
      c.updateShape(const Offset(100, 54));
      c.endShape();
      return c;
    }

    test('khung + vạch dọc → 1 Array; Undo tách lại khung và vạch', () {
      final c = withArray();
      final a = c.elements.single as ArrayElement;
      expect(a.cellCount, 2);

      c.undo();
      expect(c.elements, hasLength(2));
      expect(c.elements.whereType<ArrayElement>(), isEmpty);
      c.redo();
      expect(c.elements.single, isA<ArrayElement>());
      c.dispose();
    });

    test('kẻ tay vạch dọc qua Array có sẵn → thêm ô', () {
      final c = withArray();
      c.beginStroke(const StrokePoint(50, -3), pressureSensitive: false);
      for (var y = 2.0; y <= 53; y += 5) {
        c.extendStroke(StrokePoint(50.5, y));
      }
      c.endStroke();
      expect((c.elements.single as ArrayElement).cellCount, 3);
      c.dispose();
    });

    test('kéo cạnh phải: thêm ô; Shift: giãn đều; mỗi lần 1 bước undo', () {
      final c = withArray(); // 2 ô × 100
      final i = c.arrayRightEdgeAt(const Offset(201, 25))!;
      c.beginArrayResize(i);
      c.resizeArrayTo(const Offset(390, 25));
      c.endArrayResize();
      expect((c.elements.single as ArrayElement).cellCount, 4);

      c.beginArrayResize(i);
      c.resizeArrayTo(const Offset(600, 25), stretch: true);
      c.endArrayResize();
      final a = c.elements.single as ArrayElement;
      expect(a.cellCount, 4);
      expect(a.cellWidth, 150);

      c.undo();
      expect((c.elements.single as ArrayElement).cellWidth, 100);
      c.dispose();
    });

    test('gõ giá trị vào ô; Undo xóa giá trị', () {
      final c = withArray();
      final (index, cell) = c.arrayCellAt(const Offset(150, 25))!;
      expect(cell, 1);
      c.startCellEdit(index, cell);
      c.textInput.text = ' 42 ';
      c.commitTextEdit();
      expect((c.elements.single as ArrayElement).values, ['', '42']);
      c.undo();
      expect((c.elements.single as ArrayElement).values, ['', '']);
      c.dispose();
    });

    test('chạm bút không di chuyển trong ô Array không tạo chấm', () {
      final c = withArray();
      c.beginStroke(const StrokePoint(50, 25), pressureSensitive: false);
      c.endStroke();
      expect(c.elements, hasLength(1));
      c.dispose();
    });

    test('tẩy chạm vạch → xóa cả Array; Undo khôi phục', () {
      final c = withArray();
      c.beginErase(const Offset(100, 25));
      c.endErase();
      expect(c.elements, isEmpty);
      c.undo();
      expect(c.elements.single, isA<ArrayElement>());
      c.dispose();
    });
  });

  group('văn bản', () {
    test('gõ → xác nhận tạo chữ; sửa nội dung = 1 lệnh undo', () {
      final c = DrawingController();
      c.startTextEdit(at: const Offset(100, 100));
      c.textInput.text = 'Hello';
      c.commitTextEdit();
      final t = c.elements.single as TextElement;
      expect(t.text, 'Hello');
      expect(t.width, greaterThan(0));

      final index = c.textIndexAt(Offset(t.x + 2, t.y + 2));
      expect(index, 0);
      c.startTextEdit(index: index, at: Offset.zero);
      c.textInput.text = 'Hello world';
      c.commitTextEdit();
      expect((c.elements.single as TextElement).text, 'Hello world');

      c.undo();
      expect((c.elements.single as TextElement).text, 'Hello');
      c.dispose();
    });

    test('chữ rỗng không tạo phần tử; xóa hết chữ cũ = xóa phần tử', () {
      final c = DrawingController();
      c.startTextEdit(at: Offset.zero);
      c.textInput.text = '   ';
      c.commitTextEdit();
      expect(c.elements, isEmpty);

      c.startTextEdit(at: Offset.zero);
      c.textInput.text = 'x';
      c.commitTextEdit();
      c.startTextEdit(index: 0, at: Offset.zero);
      c.textInput.text = '';
      c.commitTextEdit();
      expect(c.elements, isEmpty);
      c.undo();
      expect(c.elements, hasLength(1));
      c.dispose();
    });

    test('kéo di chuyển chữ = 1 lệnh undo', () {
      final c = DrawingController();
      c.startTextEdit(at: Offset.zero);
      c.textInput.text = 'A';
      c.commitTextEdit();
      final before = c.elements.single as TextElement;

      c.beginMoveText(0, Offset.zero);
      c.moveTextTo(const Offset(10, 5));
      c.moveTextTo(const Offset(30, 20));
      c.endMoveText();
      final after = c.elements.single as TextElement;
      expect(after.x, before.x + 30);
      expect(after.y, before.y + 20);

      c.undo();
      expect(c.elements.single, same(before));
      c.dispose();
    });
  });

  group('Phân trang', () {
    test('mỗi trang có nội dung và lịch sử Undo/Redo riêng', () {
      final c = DrawingController();
      _drawLine(c, 10);
      _drawLine(c, 20);
      c.addPage();
      expect(c.pageCount, 2);
      expect(c.activePageIndex, 1);
      expect(c.elements, isEmpty);
      expect(c.canUndo, isFalse); // trang mới: lịch sử rỗng

      _drawLine(c, 30);
      c.undo();
      expect(c.elements, isEmpty);
      expect(c.pages[0].elements, hasLength(2)); // trang 1 không bị đụng

      c.setActivePage(0);
      expect(c.canUndo, isTrue);
      expect(c.canRedo, isFalse);
      c.undo();
      expect(c.elements, hasLength(1));

      c.setActivePage(1);
      expect(c.canRedo, isTrue);
      c.redo();
      expect(c.elements, hasLength(1));
      expect(c.pages[0].elements, hasLength(1));
      c.dispose();
    });

    test('không đổi trang khi đang vẽ dở', () {
      final c = DrawingController()..addPage();
      c.beginStroke(const StrokePoint(0, 0), pressureSensitive: false);
      expect(c.setActivePage(0), isFalse);
      expect(c.activePageIndex, 1);
      c.endStroke();
      expect(c.setActivePage(0), isTrue);
      c.dispose();
    });

    test('xóa trang: giữ ít nhất 1 trang, trang đang chọn dịch đúng', () {
      final c = DrawingController()
        ..addPage()
        ..addPage();
      _drawLine(c, 10); // vẽ lên trang 3
      final third = c.pages[2];
      c.deletePage(0);
      expect(c.pageCount, 2);
      expect(c.activePageIndex, 1);
      expect(c.pages[c.activePageIndex], same(third));

      c.deletePage(1); // xóa trang đang chọn (cuối) → chọn trang trước
      expect(c.pageCount, 1);
      expect(c.activePageIndex, 0);

      c.deletePage(0); // trang cuối cùng: không xóa
      expect(c.pageCount, 1);
      c.dispose();
    });

    test('loadPages thay toàn bộ cuốn vở và chọn đúng trang', () {
      final c = DrawingController();
      _drawLine(c, 10);
      c.loadPages([PageDocument(), PageDocument(), PageDocument()],
          activePage: 7);
      expect(c.pageCount, 3);
      expect(c.activePageIndex, 2);
      expect(c.elements, isEmpty);
      expect(c.canUndo, isFalse);
      c.dispose();
    });
  });
}
