import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/geometry/element_transform.dart';
import 'package:noteti/geometry/math_stamps/catalog.dart';
import 'package:noteti/geometry/math_stamps/figure.dart';
import 'package:noteti/geometry/math_stamps/solid3d.dart';
import 'package:noteti/models/math_stamp.dart';
import 'package:noteti/models/page_document.dart';
import 'package:noteti/storage/document_codec.dart';

MathStampElement _stamp({
  String id = 'pyr4-regular',
  double x = 100,
  double y = 100,
  double width = 300,
  double height = 320,
  bool labels = true,
  bool construction = true,
}) =>
    MathStampElement(
      stampId: id,
      x: x,
      y: y,
      width: width,
      height: height,
      color: 0xFF1F1F1F,
      strokeWidth: 2,
      showLabels: labels,
      showConstruction: construction,
    );

/// Hình lập phương ABCD.A'B'C'D' cạnh 1 (D ở góc sau-trái-dưới).
Solid _cube() {
  const p = {
    'A': V3(0, 0, 0),
    'B': V3(1, 0, 0),
    'C': V3(1, 1, 0),
    'D': V3(0, 1, 0),
    "A'": V3(0, 0, 1),
    "B'": V3(1, 0, 1),
    "C'": V3(1, 1, 1),
    "D'": V3(0, 1, 1),
  };
  return Solid(p, const [
    ['A', 'B', 'C', 'D'],
    ["A'", "B'", "C'", "D'"],
    ['A', 'B', "B'", "A'"],
    ['B', 'C', "C'", "B'"],
    ['C', 'D', "D'", "C'"],
    ['D', 'A', "A'", "D'"],
  ]);
}

Set<String> _hidden(Solid s) => {
      for (final (a, b, visible) in s.edges)
        if (!visible) ([a, b]..sort()).join(),
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Hình chiếu 3D: nét thấy / khuất', () {
    test('Lập phương: đúng 3 cạnh khuất quanh đỉnh D', () {
      expect(_hidden(_cube()), {'AD', 'CD', "DD'"});
    });

    test('Chóp tứ giác đều: khuất SD, AD, CD; SM trên mặt SBC là nét liền', () {
      final s = Solid({
        'A': const V3(-1, -1, 0),
        'B': const V3(1, -1, 0),
        'C': const V3(1, 1, 0),
        'D': const V3(-1, 1, 0),
        'S': const V3(0, 0, 2),
        'O': const V3(0, 0, 0),
        'M': const V3(1, 0, 0),
      }, const [
        ['A', 'B', 'C', 'D'],
        ['S', 'A', 'B'],
        ['S', 'B', 'C'],
        ['S', 'C', 'D'],
        ['S', 'D', 'A'],
      ]);
      expect(_hidden(s), {'AD', 'CD', 'DS'});
      expect(s.segmentVisible(s['S'], s['M']), isTrue);
      // Đường cao SO nằm trong lòng khối; đường chéo đáy nằm trên mặt khuất.
      expect(s.segmentVisible(s['S'], s['O']), isFalse);
      expect(s.segmentVisible(s['A'], s['C']), isFalse);
    });
  });

  group('Đặt nhãn', () {
    test('Nét đi xuống từ điểm neo → nhãn đặt phía trên', () {
      final samples = [
        for (var i = 1; i <= 20; i++) ...[
          Vec(-i.toDouble(), i * 2.0),
          Vec(i.toDouble(), i * 2.0),
        ],
      ];
      final d = labelDirection(Vec.zero, samples, const Vec(0, 50));
      expect(d.y, lessThan(-0.9));
    });

    test('Hai nhãn cùng điểm neo không đè lên nhau', () {
      final fig = Fig()
        ..line(Vec.zero, const Vec(100, 0))
        ..label('P', Vec.zero)
        ..label('Q', Vec.zero);
      final f = fig.build();
      final pos = placeLabels(
          f, const [(width: 10, height: 14), (width: 10, height: 14)]);
      final overlapX = (pos[0].x - pos[1].x).abs() < 10;
      final overlapY = (pos[0].y - pos[1].y).abs() < 14;
      expect(overlapX && overlapY, isFalse);
    });
  });

  group('Danh mục mẫu', () {
    test('id duy nhất; mỗi nhóm có cả hình cơ bản và chi tiết', () {
      final ids = StampCatalog.all.map((d) => d.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final g in StampGroup.values) {
        final defs = StampCatalog.inGroup(g);
        if (g == StampGroup.basic) {
          // "Hình cơ bản": toàn hình trơn kéo vẽ được.
          expect(defs.length, 15);
          expect(defs.every((d) => d.basic && d.drawable), isTrue);
          continue;
        }
        expect(defs.where((d) => d.basic), isNotEmpty, reason: g.name);
        expect(defs.where((d) => !d.basic), isNotEmpty, reason: g.name);
        // "Cơ bản" luôn xếp trước.
        final firstDetail = defs.indexWhere((d) => !d.basic);
        expect(defs.skip(firstDetail).every((d) => !d.basic), isTrue);
      }
    });

    test(
        'Mọi mẫu dựng được, nét nằm trọn trong khung, có nét đứt / nhãn hợp lệ',
        () {
      for (final d in StampCatalog.all) {
        final f = d.figure;
        expect(f.width, greaterThan(40), reason: d.id);
        expect(f.height, greaterThan(40), reason: d.id);
        expect(f.paths, isNotEmpty, reason: d.id);
        for (final p in f.paths) {
          // Hình cơ bản ôm sát khung (lề 0): vạch "bằng nhau" trên cạnh
          // biên lòi ra ngoài một chút; nét chính vẫn phải nằm trọn.
          final tol =
              d.group == StampGroup.basic && p.layer == StampLayer.construction
                  ? 8.0
                  : 1.0;
          for (final v in p.flatten()) {
            expect(v.x.isFinite && v.y.isFinite, isTrue, reason: d.id);
            expect(v.x, inInclusiveRange(-tol, f.width + tol), reason: d.id);
            expect(v.y, inInclusiveRange(-tol, f.height + tol), reason: d.id);
          }
        }
        for (final l in f.labels) {
          expect(l.text, isNotEmpty, reason: d.id);
          expect(l.anchor.x.isFinite && l.anchor.y.isFinite, isTrue,
              reason: d.id);
        }
      }
    });

    test('Hình không gian có cạnh khuất vẽ nét đứt', () {
      for (final id in ['pyr3', 'pyr4', 'prism3', 'box', 'cube', 'cone']) {
        final f = StampCatalog.byId(id)!.figure;
        expect(
            f.paths.any((p) =>
                p.kind == StrokeKind.dashed && p.layer == StampLayer.main),
            isTrue,
            reason: id);
      }
    });

    test('Bảng bỏ dấu đủ cặp; foldVietnamese', () {
      expect(foldVietnamese('Hình Lập Phương ĐỀU'), 'hinh lap phuong deu');
      expect(foldVietnamese('ỹ ự ổ ẵ'), 'y u o a');
    });

    test('Tìm kiếm: có dấu khớp đúng dấu, không dấu khớp rộng', () {
      List<String> ids(String q) =>
          StampCatalog.search(q).map((d) => d.id).toList();

      final plain = StampCatalog.search('trơn');
      expect(plain, isNotEmpty);
      expect(plain.every((d) => d.name.toLowerCase().contains('trơn')), isTrue);
      expect(ids('trơn'), isNot(contains('circle-detail')));
      expect(ids('tron'), contains('circle-detail'));

      expect(ids('Oxyz'), ['axes-oxyz']);
      // Venn tĩnh đã ẩn (thay bằng Venn tương tác bên Đại số).
      expect(ids('venn'), isEmpty);
      expect(ids('trục số'), hasLength(4));
      expect(
          ids('đều'),
          containsAll([
            'pyr3-regular',
            'pyr4-regular',
            'pentagon',
            'hexagon',
            'triangle-equilateral'
          ]));
      expect(
          ids('vuông'),
          containsAll(
              ['tetra-right', 'triangle-right', 'square', 'angle-right']));
      expect(ids('lập phương'), containsAll(['cube', 'cube-diagonals']));
      expect(ids('chóp cơ bản'), containsAll(['pyr3', 'pyr4']));
      expect(ids('không có hình này'), isEmpty);
      expect(StampCatalog.search('  '),
          hasLength(StampCatalog.visible.length));
    });
  });

  group('Lưu / mở file', () {
    test('Mẫu hình giữ id, khung, màu, nét và 2 cờ hiển thị', () {
      final doc = NotetiDocument(pages: [
        PageDocument(elements: [
          _stamp(labels: false),
          _stamp(id: 'cube', construction: false),
        ]),
      ]);
      final back = decodeDocument(encodeDocument(doc));
      final a = back.pages.single.elements[0] as MathStampElement;
      final b = back.pages.single.elements[1] as MathStampElement;
      expect(a.stampId, 'pyr4-regular');
      expect((a.x, a.y, a.width, a.height), (100.0, 100.0, 300.0, 320.0));
      expect(a.color, 0xFF1F1F1F);
      expect(a.strokeWidth, 2);
      expect(a.showLabels, isFalse);
      expect(a.showConstruction, isTrue);
      expect(b.stampId, 'cube');
      expect(b.showLabels, isTrue);
      expect(b.showConstruction, isFalse);
    });

    test('Mẫu lạ (file bản mới hơn) vẫn mở được và lưu lại nguyên id', () {
      final doc = NotetiDocument(pages: [
        PageDocument(elements: [_stamp(id: 'future-shape')]),
      ]);
      final back = decodeDocument(encodeDocument(doc));
      final e = back.pages.single.elements.single as MathStampElement;
      expect(e.stampId, 'future-shape');
      expect(encodeDocument(back), contains('"future-shape"'));
    });

    test('Thiếu cờ (file cũ / viết tay) → mặc định bật cả hai', () {
      const json = '{"format":"noteti","version":3,"pages":[{"elements":['
          '{"type":"stamp","stamp":"cube","x":0,"y":0,"width":100,'
          '"height":100,"color":0,"strokeWidth":2}]}]}';
      final e =
          decodeDocument(json).pages.single.elements.single as MathStampElement;
      expect(e.showLabels, isTrue);
      expect(e.showConstruction, isTrue);
    });

    test('transformElement co cả khung và nét', () {
      final t = transformElement(_stamp(), 0.5, 10, 20) as MathStampElement;
      expect((t.x, t.y, t.width, t.height, t.strokeWidth),
          (60.0, 70.0, 150.0, 160.0, 1.0));
    });
  });

  group('Thao tác trên bảng', () {
    test('Chèn → chọn ngay, chuyển sang công cụ Chọn; Undo gỡ hình', () {
      final c = DrawingController()..insertStamp(_stamp());
      expect(c.selectedStamp, isNotNull);
      expect(c.tool, DrawingTool.select);
      c.undo();
      expect(c.elements, isEmpty);
      c.dispose();
    });

    test('Bật / tắt Nhãn và Đường phụ: mỗi lần 1 bước Undo / Redo', () {
      final c = DrawingController()..insertStamp(_stamp());
      c.toggleSelectedStampLabels();
      expect((c.elements.single as MathStampElement).showLabels, isFalse);
      c.select(0);
      c.toggleSelectedStampConstruction();
      final s = c.elements.single as MathStampElement;
      expect((s.showLabels, s.showConstruction), (false, false));

      c.undo();
      expect((c.elements.single as MathStampElement).showConstruction, isTrue);
      c.undo();
      expect((c.elements.single as MathStampElement).showLabels, isTrue);
      c.redo();
      expect((c.elements.single as MathStampElement).showLabels, isFalse);
      c.dispose();
    });

    test('Shift + kéo góc / nút [+] đổi cỡ giữ tỉ lệ; kéo thân di chuyển', () {
      final c = DrawingController()..insertStamp(_stamp());
      c.beginDrag(0, const Offset(400, 420), SelectionHandle.bottomRight);
      c.dragTo(const Offset(550, 500), keepAspect: true);
      c.endDrag();
      var s = c.elements.single as MathStampElement;
      expect(s.width / s.height, closeTo(300 / 320, 1e-9));
      expect((s.x, s.y), (100.0, 100.0));
      expect(s.strokeWidth, 2); // nét không đổi khi đổi cỡ

      c.scaleSelectedImage(DrawingController.imageScaleStep);
      final before = s;
      s = c.elements.single as MathStampElement;
      expect(s.width, closeTo(before.width * 1.15, 1e-6));
      expect(s.width / s.height, closeTo(300 / 320, 1e-9));

      c.beginDrag(0, const Offset(200, 200), SelectionHandle.body);
      c.dragTo(const Offset(230, 250));
      c.endDrag();
      final moved = c.elements.single as MathStampElement;
      expect(moved.x - s.x, closeTo(30, 1e-9));
      expect(moved.y - s.y, closeTo(50, 1e-9));
      c.dispose();
    });

    test('8 tay nắm: góc kéo tự do, cạnh chỉ đổi 1 chiều', () {
      final c = DrawingController()..insertStamp(_stamp());
      // Khung 100,100 → 400,420.
      expect(c.selectionHandleAt(const Offset(100, 260)),
          SelectionHandle.leftEdge);
      expect(c.selectionHandleAt(const Offset(401, 260)),
          SelectionHandle.rightEdge);
      expect(
          c.selectionHandleAt(const Offset(250, 99)), SelectionHandle.topEdge);
      expect(c.selectionHandleAt(const Offset(250, 421)),
          SelectionHandle.bottomEdge);
      expect(c.selectionHandleAt(const Offset(400, 420)),
          SelectionHandle.bottomRight);
      expect(c.selectionHandleAt(const Offset(250, 260)), SelectionHandle.body);

      MathStampElement s() => c.elements.single as MathStampElement;

      // Cạnh phải: chỉ kéo rộng.
      c.beginDrag(0, const Offset(400, 260), SelectionHandle.rightEdge);
      c.dragTo(const Offset(600, 999));
      c.endDrag();
      expect(
          (s().x, s().y, s().width, s().height), (100.0, 100.0, 500.0, 320.0));

      // Cạnh trên: chỉ kéo dài lên, đáy đứng yên.
      c.beginDrag(0, const Offset(300, 100), SelectionHandle.topEdge);
      c.dragTo(const Offset(-50, 20));
      c.endDrag();
      expect(
          (s().x, s().y, s().width, s().height), (100.0, 20.0, 500.0, 400.0));

      // Góc trên-trái: tự do cả 2 chiều, góc dưới-phải đứng yên.
      c.beginDrag(0, const Offset(100, 20), SelectionHandle.topLeft);
      c.dragTo(const Offset(300, 120));
      c.endDrag();
      expect(
          (s().x, s().y, s().right, s().bottom), (300.0, 120.0, 600.0, 420.0));

      // Kéo quá cạnh đối diện: dừng ở cỡ tối thiểu, không lật.
      c.beginDrag(0, const Offset(600, 300), SelectionHandle.rightEdge);
      c.dragTo(const Offset(0, 300));
      c.endDrag();
      expect(s().width, MathStampElement.minSide);
      expect(s().x, 300);

      // Mỗi lượt kéo 1 bước Undo.
      for (var i = 0; i < 4; i++) {
        c.undo();
      }
      expect((s().width, s().height), (300.0, 320.0));
      c.dispose();
    });

    test('Đặt lại tỉ lệ chuẩn: về tỉ lệ mẫu, giữ tâm & diện tích', () {
      final aspect = DrawingController.stampAspect(_stamp())!;
      final c = DrawingController()
        ..insertStamp(_stamp(width: 300, height: 300 / aspect));
      expect(c.selectedStampDistorted, isFalse);

      c.beginDrag(0, const Offset(400, 260), SelectionHandle.rightEdge);
      c.dragTo(const Offset(1000, 260));
      c.endDrag();
      final stretched = c.elements.single as MathStampElement;
      expect(c.selectedStampDistorted, isTrue);

      c.resetSelectedStampAspect();
      final s = c.elements.single as MathStampElement;
      expect(s.width / s.height, closeTo(aspect, 1e-9));
      expect(s.width * s.height,
          closeTo(stretched.width * stretched.height, 1e-6));
      expect(s.y + s.height / 2,
          closeTo(stretched.y + stretched.height / 2, 1e-9));
      expect(c.selectedStampDistorted, isFalse);
      c.undo();
      expect((c.elements.single as MathStampElement).width, stretched.width);
      c.dispose();
    });

    test('Lưu / mở giữ đúng khung đã kéo lệch tỉ lệ', () {
      final doc = NotetiDocument(pages: [
        PageDocument(elements: [_stamp(width: 600, height: 120)]),
      ]);
      final back = decodeDocument(encodeDocument(doc))
          .pages
          .single
          .elements
          .single as MathStampElement;
      expect((back.width, back.height), (600.0, 120.0));
    });

    test('Tẩy không xóa mẫu hình; công cụ Chữ không chọn mẫu hình', () {
      final c = DrawingController()..insertStamp(_stamp());
      c.tool = DrawingTool.eraser;
      c.beginErase(const Offset(90, 200));
      c.eraseTo(const Offset(420, 200));
      c.endErase();
      expect(c.elements.single, isA<MathStampElement>());

      expect(c.selectableAt(const Offset(200, 200)), 0);
      expect(
          c.selectableAt(const Offset(200, 200), includeStamps: false), isNull);
      c.tool = DrawingTool.select;
      c.select(0);
      c.tool = DrawingTool.text; // sang Chữ → bỏ chọn hình
      expect(c.selectedIndex, isNull);
      c.dispose();
    });
  });
}
