// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/drawing_canvas.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/geometry/array_recognizer.dart';
import 'package:noteti/geometry/math_stamps/catalog.dart';
import 'package:noteti/geometry/shape_geometry.dart';
import 'package:noteti/main.dart';
import 'package:noteti/models/array_element.dart';
import 'package:noteti/models/element.dart';
import 'package:noteti/models/math_stamp.dart';
import 'package:noteti/models/page_document.dart';
import 'package:noteti/models/shape.dart';
import 'package:noteti/storage/document_codec.dart';
import 'package:noteti/ui/classic/retro_box.dart';

StampDef _def(String id) => StampCatalog.byId(id)!;

DrawingController _shapeTool(String id) =>
    DrawingController()..startShapeDraw(_def(id));

void _drag(DrawingController c, Offset a, Offset b, {bool shift = false}) {
  c.beginStampDraw(a);
  c.updateStampDraw(b, constrain: shift);
  c.endStampDraw(b, constrain: shift);
}

NotetiDocument _roundTrip(List<CanvasElement> elements) =>
    decodeDocument(encodeDocument(NotetiDocument(pages: [
      PageDocument(id: 'p', elements: elements),
    ])));

Future<void> _mouseDrag(WidgetTester tester, List<Offset> points) async {
  final g =
      await tester.startGesture(points.first, kind: PointerDeviceKind.mouse);
  for (final p in points.skip(1)) {
    await g.moveTo(p);
  }
  await g.up();
  await tester.pump();
}

DrawingController _controllerOf(WidgetTester tester) =>
    tester.widget<DrawingCanvas>(find.byType(DrawingCanvas)).controller;

void main() {
  group('Kiểu đường (LineStyle)', () {
    test('mỗi kiểu ánh xạ đúng ShapeKind / nét đứt / 2 đầu', () {
      expect(LineStyle.line.kind, ShapeKind.line);
      expect(LineStyle.dashed.kind, ShapeKind.line);
      expect(LineStyle.dashed.isDashed, isTrue);
      expect(LineStyle.arrow.kind, ShapeKind.arrow);
      expect(LineStyle.dashedArrow.isDashed, isTrue);
      expect(LineStyle.dashedArrow.kind, ShapeKind.arrow);
      expect(LineStyle.doubleArrow.startArrow, isTrue);
      expect(LineStyle.doubleArrow.isDashed, isFalse);
      for (final s in LineStyle.values) {
        final e = ShapeElement(
          kind: s.kind,
          x1: 0,
          y1: 0,
          x2: 10,
          y2: 0,
          color: 0,
          width: 2,
          dashed: s.isDashed,
          startArrow: s.startArrow,
        );
        expect(LineStyle.of(e), s);
      }
    });

    test('useLine: vẽ liên tiếp nhiều nét cùng kiểu, mỗi nét 1 bước Undo', () {
      final c = DrawingController()..useLine(LineStyle.dashedArrow);
      expect(c.tool, DrawingTool.line);
      for (var i = 0; i < 3; i++) {
        c.beginLine(Offset(100, 100.0 + i * 40));
        c.updateShape(Offset(300, 100.0 + i * 40));
        c.endShape();
      }
      expect(c.elements, hasLength(3));
      for (final e in c.elements.cast<ShapeElement>()) {
        expect(LineStyle.of(e), LineStyle.dashedArrow);
      }
      c.undo();
      expect(c.elements, hasLength(2));
      expect(c.tool, DrawingTool.line);
      c.dispose();
    });

    test('Shift bắt góc theo bội 15° (0°, 30°, 45°, 60°, 90°…)', () {
      expect(lineSnapStep, closeTo(math.pi / 12, 1e-12));
      for (final deg in [0, 30, 45, 60, 90, 135, 180]) {
        final a = (deg + 4) * math.pi / 180; // lệch 4° → bắt về deg
        final (x, y) = constrainShapeEnd(
            ShapeKind.line, 0, 0, 100 * math.cos(a), 100 * math.sin(a));
        final got = math.atan2(y, x) * 180 / math.pi;
        expect((got - deg).abs() % 360, closeTo(0, 1e-6), reason: '$deg°');
        expect(math.sqrt(x * x + y * y), closeTo(100, 1e-6));
      }
    });

    test('Lưu / mở .noteti giữ nét đứt & mũi tên 2 đầu', () {
      final doc = _roundTrip([
        ShapeElement(
            kind: ShapeKind.line,
            x1: 0,
            y1: 0,
            x2: 50,
            y2: 0,
            color: 0,
            width: 2,
            dashed: true),
        ShapeElement(
            kind: ShapeKind.arrow,
            x1: 0,
            y1: 10,
            x2: 50,
            y2: 10,
            color: 0,
            width: 2,
            startArrow: true),
      ]);
      final els = doc.pages.single.elements.cast<ShapeElement>();
      expect(LineStyle.of(els[0]), LineStyle.dashed);
      expect(LineStyle.of(els[1]), LineStyle.doubleArrow);
    });

    test('file cũ (không có "dashed" / "startArrow") → nét liền 1 đầu', () {
      final doc = decodeDocument('{"format":"noteti","version":2,"pages":['
          '{"id":"p","elements":['
          '{"type":"shape","kind":"arrow","x1":0,"y1":0,"x2":80,"y2":0,'
          '"color":0,"width":2},'
          '{"type":"stamp","stamp":"cube","x":100,"y":100,"width":120,'
          '"height":120,"color":0,"strokeWidth":2}]}]}');
      final els = doc.pages.single.elements;
      expect(LineStyle.of(els[0] as ShapeElement), LineStyle.arrow);
      expect((els[1] as MathStampElement).dashed, isFalse);
    });

    test('đường nét đứt không bị gộp làm vạch chia Array', () {
      final c = DrawingController();
      c.startShapeDraw(_def('basic-rectangle'));
      _drag(c, const Offset(100, 100), const Offset(400, 160));
      c.useLine(LineStyle.dashed);
      c.beginLine(const Offset(250, 95));
      c.updateShape(const Offset(250, 165));
      c.endShape();
      expect(c.elements.whereType<ArrayElement>(), isEmpty);
      c.dispose();
    });
  });

  group('Hình cơ bản: kéo vẽ trực tiếp', () {
    test('dragBox: kéo ngược chiều, ép tỉ lệ', () {
      final b = dragBox(100, 100, 40, 160);
      expect([b.x, b.y, b.width, b.height], [40, 100, 60, 60]);
      final s = dragBox(0, 0, 200, 50, aspect: 1);
      expect([s.width, s.height], [200, 200]);
      final t = dragBox(0, 0, 30, -90, aspect: 2);
      expect([t.x, t.y, t.width, t.height], [0, -90, 180, 90]);
    });

    test('kéo góc → góc: đúng khung, được chọn, 1 bước Undo, vẽ tiếp được', () {
      final c = _shapeTool('basic-rectangle');
      expect(c.tool, DrawingTool.shape);
      _drag(c, const Offset(100, 100), const Offset(300, 180));
      final e = c.elements.single as MathStampElement;
      expect(e.stampId, 'basic-rectangle');
      expect([e.x, e.y, e.width, e.height], [100, 100, 200, 80]);
      expect(c.selectedIndex, 0);
      expect(c.tool, DrawingTool.shape);

      _drag(c, const Offset(400, 300), const Offset(500, 380));
      expect(c.elements, hasLength(2));
      expect(c.selectedIndex, 1);

      c.undo();
      expect(c.elements, hasLength(1));
      c.undo();
      expect(c.elements, isEmpty);
      expect(c.canUndo, isFalse);
      c.dispose();
    });

    test('Shift: hình chữ nhật → vuông, elip → tròn, tam giác vuông cân', () {
      for (final id in [
        'basic-rectangle',
        'basic-ellipse',
        'basic-triangle-right',
      ]) {
        final c = _shapeTool(id);
        _drag(c, const Offset(100, 100), const Offset(340, 160), shift: true);
        final e = c.elements.single as MathStampElement;
        expect(e.width, closeTo(e.height, 1e-9), reason: id);
        expect(e.width, 240, reason: id);
        c.dispose();
      }
    });

    test('hình vuông / tròn / đều luôn giữ tỉ lệ, kể cả không giữ Shift', () {
      for (final id in [
        'basic-square',
        'basic-circle',
        'basic-triangle-equilateral',
        'basic-pentagon',
        'basic-hexagon',
      ]) {
        final c = _shapeTool(id);
        _drag(c, const Offset(100, 100), const Offset(400, 150));
        final e = c.elements.single as MathStampElement;
        expect(e.width / e.height, closeTo(_def(id).figure.aspect, 1e-9),
            reason: id);
        c.dispose();
      }
    });

    test('bấm 1 cái (không kéo) → cỡ mặc định, tâm tại chỗ bấm', () {
      final c = _shapeTool('basic-rectangle');
      _drag(c, const Offset(500, 400), const Offset(500, 400));
      final e = c.elements.single as MathStampElement;
      expect(math.max(e.width, e.height), DrawingController.defaultShapeSize);
      expect(e.width / e.height,
          closeTo(_def('basic-rectangle').figure.aspect, 1e-9));
      expect(e.x + e.width / 2, closeTo(500, 1e-9));
      expect(e.y + e.height / 2, closeTo(400, 1e-9));
      c.dispose();
    });

    test('kéo quá dẹt → nới tới cạnh tối thiểu', () {
      final c = _shapeTool('basic-rectangle');
      _drag(c, const Offset(100, 100), const Offset(300, 103));
      final e = c.elements.single as MathStampElement;
      expect(e.height, MathStampElement.minSide);
      c.dispose();
    });

    test('màu / độ dày theo bút; đổi màu, độ dày, nét đứt hình đang chọn', () {
      final c = DrawingController()
        ..color = 0xFFE53935
        ..width = 5;
      c.startShapeDraw(_def('basic-hexagon'));
      _drag(c, const Offset(100, 100), const Offset(260, 260));
      MathStampElement e() => c.elements.single as MathStampElement;
      expect(e().color, 0xFFE53935);
      expect(e().strokeWidth, 5);

      c.color = 0xFF1E88E5;
      expect(e().color, 0xFF1E88E5);

      // Kéo thanh độ dày liên tục → chỉ 1 bước Undo.
      for (final w in [6.0, 7.0, 8.0]) {
        c.width = w;
      }
      expect(e().strokeWidth, 8);

      c.toggleSelectedStampDashed();
      expect(e().dashed, isTrue);

      // Undo (bỏ chọn hình): nét đứt → độ dày (cả 3 lần kéo) → màu.
      c.undo();
      expect(e().dashed, isFalse);
      expect(e().strokeWidth, 8);
      c.undo();
      expect(e().strokeWidth, 5);
      expect(e().color, 0xFF1E88E5);
      c.undo();
      expect(e().color, 0xFFE53935);
      c.redo();
      c.redo();
      c.redo();
      expect(e().dashed, isTrue);
      expect(e().strokeWidth, 8);
      c.dispose();
    });

    test('Lưu / mở giữ nét đứt của hình', () {
      final doc = _roundTrip([
        const MathStampElement(
            stampId: 'basic-rhombus',
            x: 10,
            y: 10,
            width: 100,
            height: 150,
            color: 0,
            strokeWidth: 2,
            dashed: true),
      ]);
      final e = doc.pages.single.elements.single as MathStampElement;
      expect(e.dashed, isTrue);
      expect(e.stampId, 'basic-rhombus');
    });

    test('hình chữ nhật cơ bản + vạch dọc → Array (như trước)', () {
      final c = _shapeTool('basic-rectangle');
      _drag(c, const Offset(100, 100), const Offset(400, 160));
      c.useLine(LineStyle.line);
      c.beginLine(const Offset(250, 95));
      c.updateShape(const Offset(250, 165));
      c.endShape();
      final a = c.elements.single as ArrayElement;
      expect(a.cellCount, 2);
      // Hình chữ nhật nét đứt không làm khung Array.
      expect(
          arrayFrameOf(const MathStampElement(
              stampId: 'basic-rectangle',
              x: 0,
              y: 0,
              width: 300,
              height: 60,
              color: 0,
              strokeWidth: 2,
              dashed: true)),
          isNull);
      c.dispose();
    });
  });

  group('Cột công cụ Pastel Retro', () {
    testWidgets('Đường: popover chọn kiểu, icon đổi theo, vẽ liên tiếp',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      final c = _controllerOf(tester);

      await tester.tap(find.text('Đường'));
      await tester.pumpAndSettle();
      expect(c.tool, DrawingTool.line);
      // Popover: 3 hàng + hàng gọn 2 lựa chọn.
      for (final label in [
        'Đường thẳng',
        'Đường nét đứt',
        'Mũi tên',
        'Mũi tên đứt',
        '2 đầu',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      await tester.tap(find.text('Mũi tên đứt'));
      await tester.pumpAndSettle();
      expect(find.text('Đường nét đứt'), findsNothing); // popover đã đóng
      expect(c.lineStyle, LineStyle.dashedArrow);
      expect(c.tool, DrawingTool.line);

      await _mouseDrag(
          tester, const [Offset(300, 250), Offset(360, 260), Offset(420, 270)]);
      await _mouseDrag(
          tester, const [Offset(300, 350), Offset(360, 360), Offset(420, 370)]);
      final lines = c.elements.whereType<ShapeElement>().toList();
      expect(lines, hasLength(2));
      expect(
          lines.every((e) => LineStyle.of(e) == LineStyle.dashedArrow), isTrue);

      // Bấm lại "Đường" → mở lại popover để đổi kiểu.
      await tester.tap(find.text('Đường'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 đầu'));
      await tester.pumpAndSettle();
      expect(c.lineStyle, LineStyle.doubleArrow);
    });

    testWidgets(
        'Toán → Hình học → Hình cơ bản → Hình vuông → kéo vẽ trên trang',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      final c = _controllerOf(tester);

      await tester.ensureVisible(find.text('Toán'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Toán'));
      await tester.pumpAndSettle();
      // Tab đầu là Hình cơ bản.
      await tester.tap(find.text('Hình vuông'));
      await tester.pumpAndSettle();
      expect(c.tool, DrawingTool.shape);
      expect(c.drawStamp?.id, 'basic-square');
      expect(
          tester
              .widget<RetroButton>(find.ancestor(
                  of: find.byTooltip('Toán (M) — đang vẽ: Hình vuông'),
                  matching: find.byType(RetroButton)))
              .selected,
          isTrue);

      await _mouseDrag(
          tester, const [Offset(300, 250), Offset(360, 280), Offset(420, 300)]);
      final e = c.elements.single as MathStampElement;
      expect(e.stampId, 'basic-square');
      expect(e.width, closeTo(e.height, 1e-9));
      expect(c.selectedIndex, 0);
      // Thanh nổi: có Nét đứt; hình trơn không có Nhãn.
      expect(find.text('Nét đứt'), findsOneWidget);
      expect(find.text('Nhãn'), findsNothing);
    });
  });
}
