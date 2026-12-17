import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/models/shape.dart';
import 'package:noteti/models/stroke_point.dart';
import 'package:noteti/models/text_node.dart';

void _drawLine(DrawingController c, double y) {
  c.beginStroke(StrokePoint(0, y), pressureSensitive: false);
  for (var x = 5.0; x <= 100; x += 5) {
    c.extendStroke(StrokePoint(x, y));
  }
  c.endStroke();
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
}
