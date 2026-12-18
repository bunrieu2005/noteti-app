import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/canvas/page_layout.dart';
import 'package:noteti/geometry/element_transform.dart';
import 'package:noteti/geometry/sim_layout.dart';
import 'package:noteti/models/array_element.dart';
import 'package:noteti/models/page_document.dart';
import 'package:noteti/models/sim/sim_array.dart';
import 'package:noteti/models/sim/sim_element.dart';
import 'package:noteti/models/sim/sim_matrix.dart';
import 'package:noteti/storage/document_codec.dart';

SimArray _array([List<String> values = const ['5', '2', '9', '1', '7']]) =>
    SimArray(x: 100, y: 100, values: values);

/// Tâm ô [i] của mảng [a].
Offset _cellCenter(SimElement e, int i) {
  final b = simCellBox(e, i);
  return Offset(b.x + b.width / 2, b.y + b.height / 2);
}

DrawingController _with(SimElement e) => DrawingController()..insertSim(e);

SimElement _sim(DrawingController c, [int i = 0]) =>
    c.elements[i] as SimElement;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('model + hình học (Dart thuần)', () {
    test('parseSimValues: dấu phẩy, chấm phẩy, khoảng trắng, ngoặc', () {
      expect(parseSimValues('5, 2, 9, 1, 7'), ['5', '2', '9', '1', '7']);
      expect(parseSimValues('[1;2; 3]'), ['1', '2', '3']);
      expect(parseSimValues('  4 8   15 '), ['4', '8', '15']);
      expect(parseSimValues('{a, , b}'), ['a', 'b']);
      expect(parseSimValues('   '), isEmpty);
    });

    test('mảng: thêm / bớt, con trỏ kẹp vào mảng mới, màu giữ lại', () {
      var a = _array().withMark(4, CellMark.done).togglePointer('i', at: 4);
      a = a.removeLast();
      expect(a.length, 4);
      expect(a.pointer('i')!.index, 3); // kẹp vào ô cuối mới
      a = a.append('8');
      expect(a.values.last, '8');
      expect(a.marks.last, CellMark.none);
      expect(a.removeLast().removeLast().removeLast().removeLast().length, 1);
      expect(SimArray(x: 0, y: 0, values: const ['1']).removeLast().length, 1);
      expect(a.togglePointer('i').pointers, isEmpty);
    });

    test('mảng: bấm trúng ô, hít con trỏ vào ô gần nhất trong 0..n−1', () {
      final a = _array();
      final c2 = _cellCenter(a, 2);
      expect(simCellAt(a, c2.dx, c2.dy), 2);
      expect(simCellAt(a, c2.dx, a.y + 2), isNull); // dải con trỏ
      expect(snapPointerIndex(a, a.x + 2.6 * a.cell), 2);
      expect(snapPointerIndex(a, a.x - 500), 0);
      expect(snapPointerIndex(a, a.x + 500 * a.cell), 4);
    });

    test('con trỏ: bấm trúng mũi tên; cùng ô thì dàn ngang', () {
      final a = _array().togglePointer('i', at: 1).togglePointer('j', at: 1);
      final si = pointerShape(a, a.pointer('i')!);
      final sj = pointerShape(a, a.pointer('j')!);
      expect(si.x, lessThan(sj.x));
      expect(si.tipY, greaterThan(a.cellBottom));
      expect(pointerAt(a, si.x, si.labelY), 'i');
      expect(pointerAt(a, sj.x, sj.labelY), 'j');
      final up = a.flipPointer('i');
      final s = pointerShape(up, up.pointer('i')!);
      expect(s.tipY, lessThan(up.cellTop));
      expect(pointerAt(up, s.x, s.labelY), 'i');
    });

    test('bảng: đổi kích thước giữ giá trị, ô (r, c)', () {
      var m = SimMatrix(x: 0, y: 0, rows: 2, cols: 3, values: const [
        'a', 'b', 'c', //
        'd', 'e', 'f',
      ]).withMark(4, CellMark.path);
      m = m.resized(3, 2);
      expect(m.values, ['a', 'b', 'd', 'e', '', '']);
      expect(m.markAt(1, 1), CellMark.path);
      expect(m.resized(99, 99).rows, SimMatrix.maxRows);
      final c = _cellCenter(m, m.indexOf(2, 1));
      expect(simCellAt(m, c.dx, c.dy), m.indexOf(2, 1));
      expect(simCellAt(m, m.x + 2, c.dy), isNull); // cột chỉ số hàng
    });

    test('màu xoay vòng trắng → vàng → xanh → hồng → xanh dương → trắng', () {
      var m = CellMark.none;
      final seen = <CellMark>[];
      for (var i = 0; i < 5; i++) {
        m = m.next;
        seen.add(m);
      }
      expect(seen, [
        CellMark.active,
        CellMark.done,
        CellMark.error,
        CellMark.path,
        CellMark.none,
      ]);
    });

    test('transformElement co giãn ô', () {
      final t = transformElement(_array(), 0.5, 10, 20) as SimArray;
      expect(t.x, 60);
      expect(t.cell, _array().cell * 0.5);
    });
  });

  group('controller: mỗi thao tác 1 bước Undo', () {
    test('chèn → vừa trang, chọn sẵn, công cụ Chọn', () {
      final c = DrawingController()..tool = DrawingTool.pen;
      c.insertSim(SimArray(
          x: 1200, y: 760, values: List.filled(SimArray.maxLength, '0')));
      final a = _sim(c);
      expect(c.tool, DrawingTool.select);
      expect(c.selectedSim, isNotNull);
      expect(a.x + a.width, lessThanOrEqualTo(PageLayout.pageWidth));
      expect(a.y + a.height, lessThanOrEqualTo(PageLayout.pageHeight));
      expect(a.x, greaterThanOrEqualTo(0));
      c.dispose();
    });

    test('kéo con trỏ hít từng ô; Undo lùi đúng từng bước', () {
      final c = _with(_array());
      c.toggleSimPointer('i');
      for (final target in [1, 2, 3]) {
        final a = _sim(c) as SimArray;
        final s = pointerShape(a, a.pointer('i')!);
        c.beginDrag(0, Offset(s.x, s.labelY), SelectionHandle.body);
        c.dragTo(Offset(a.cellCenterX(target) + a.cell * 0.3, s.labelY + 9));
        c.endDrag();
        expect((_sim(c) as SimArray).pointer('i')!.index, target);
        expect(_sim(c).x, a.x); // kéo con trỏ không dời mảng
      }
      c.undo();
      expect((_sim(c) as SimArray).pointer('i')!.index, 2);
      expect(c.selectedSim, isNotNull); // vẫn chọn để Undo tiếp
      c.undo();
      expect((_sim(c) as SimArray).pointer('i')!.index, 1);
      c.redo();
      expect((_sim(c) as SimArray).pointer('i')!.index, 2);
      c.dispose();
    });

    test('kéo con trỏ về chỗ cũ → không thêm bước Undo', () {
      final c = _with(_array());
      c.toggleSimPointer('j');
      final a = _sim(c) as SimArray;
      final s = pointerShape(a, a.pointer('j')!);
      c.beginDrag(0, Offset(s.x, s.labelY), SelectionHandle.body);
      c.dragTo(Offset(a.cellCenterX(3), s.labelY));
      c.dragTo(Offset(a.cellCenterX(0), s.labelY));
      c.endDrag();
      c.undo(); // gỡ bước "thêm con trỏ"
      expect((_sim(c) as SimArray).pointers, isEmpty);
      c.dispose();
    });

    test('bấm ô → chọn ô; tô màu; chuột phải xoay màu; Undo', () {
      final c = _with(_array());
      final p = _cellCenter(_sim(c), 3);
      c.beginDrag(0, p, SelectionHandle.body);
      c.endDrag();
      expect(c.simFocus, 3);
      expect(c.active.cellFocus, isNotNull);
      c.setFocusedMark(CellMark.active);
      expect((_sim(c) as SimArray).marks[3], CellMark.active);
      expect(c.cycleSimMarkAt(_cellCenter(_sim(c), 1)), isTrue);
      expect((_sim(c) as SimArray).marks[1], CellMark.active);
      expect(c.cycleSimMarkAt(_cellCenter(_sim(c), 1)), isTrue);
      expect((_sim(c) as SimArray).marks[1], CellMark.done);
      expect(c.cycleSimMarkAt(const Offset(5, 5)), isFalse);
      c.undo();
      expect((_sim(c) as SimArray).marks[1], CellMark.active);
      c.clearSimMarks();
      expect((_sim(c) as SimArray).marks.toSet(), {CellMark.none});
      c.dispose();
    });

    test('bấm đúp ô → sửa giá trị, Tab sang ô kế; mỗi ô 1 bước Undo', () {
      final c = _with(SimMatrix(x: 100, y: 100, rows: 2, cols: 2));
      c.activateAt(0, _cellCenter(_sim(c), 0));
      expect(c.textEdit.value?.simIndex, 0);
      c.textInput.text = ' 7 ';
      expect(c.editNextSimCell(), isTrue);
      expect(c.textEdit.value?.cell, 1);
      c.textInput.text = '8';
      c.commitTextEdit();
      final m = _sim(c) as SimMatrix;
      expect(m.values, ['7', '8', '', '']);
      expect(c.simFocus, 1);
      c.undo();
      expect((_sim(c) as SimMatrix).values, ['7', '', '', '']);
      c.dispose();
    });

    test('bấm đúp con trỏ → lật lên / xuống', () {
      final c = _with(_array());
      c.toggleSimPointer('mid');
      final a = _sim(c) as SimArray;
      final s = pointerShape(a, a.pointer('mid')!);
      c.activateAt(0, Offset(s.x, s.labelY));
      expect((_sim(c) as SimArray).pointer('mid')!.above, isTrue);
      expect(c.isEditingText, isFalse);
      c.dispose();
    });

    test('nhập nhanh, thêm / bớt phần tử, thêm hàng / cột', () {
      final c = _with(_array());
      c.setSimArrayValues('[3, 1, 4, 1, 5, 9, 2, 6]');
      expect((_sim(c) as SimArray).values.join(), '31415926');
      c.simAppend();
      c.simRemoveLast();
      c.simRemoveLast();
      expect((_sim(c) as SimArray).length, 7);
      c.undo();
      c.undo();
      c.undo();
      expect((_sim(c) as SimArray).values.join(), '31415926');
      c.dispose();

      final m = _with(SimMatrix(x: 100, y: 100, rows: 3, cols: 3));
      m.resizeSimMatrix(rows: 1);
      m.resizeSimMatrix(cols: -1);
      final grid = _sim(m) as SimMatrix;
      expect((grid.rows, grid.cols), (4, 2));
      m.dispose();
    });

    test('kéo góc đổi cỡ ô (không vượt trang), kéo thân di chuyển', () {
      final c = _with(_array());
      final a = _sim(c);
      c.beginDrag(0, Offset(a.x + a.width, a.y + a.height),
          SelectionHandle.bottomRight);
      c.dragTo(Offset(a.x + a.width * 1.5, a.y + a.height * 1.5));
      c.endDrag();
      expect(_sim(c).cell, closeTo(a.cell * 1.5, 0.01));
      c.beginDrag(0, Offset(a.x + 5, a.y + 5), SelectionHandle.bottomRight);
      c.dragTo(const Offset(5000, 5000));
      c.endDrag();
      final big = _sim(c);
      expect(big.x + big.width, lessThanOrEqualTo(PageLayout.pageWidth + 0.01));
      expect(
          big.y + big.height, lessThanOrEqualTo(PageLayout.pageHeight + 0.01));
      c.dispose();
    });

    test('tẩy không xóa; nét bút vẽ đè được lên mảng', () {
      final c = _with(_array());
      final a = _sim(c);
      c.tool = DrawingTool.eraser;
      c.beginErase(Offset(a.x - 5, a.y + a.height / 2));
      c.eraseTo(Offset(a.x + a.width + 5, a.y + a.height / 2));
      c.endErase();
      expect(c.elements, hasLength(1));
      expect(c.selectedSim, isNull); // đổi sang tẩy → bỏ chọn
      c.dispose();
    });

    test('Array vẽ tay → chọn bằng công cụ Chọn, nâng cấp giữ giá trị', () {
      final c = DrawingController();
      c.loadElements([
        ArrayElement(
          x: 200,
          y: 300,
          cellWidth: 50,
          height: 50,
          values: const ['3', '', '8'],
          color: 0xFF000000,
          strokeWidth: 2,
        ),
      ]);
      expect(c.selectableAt(const Offset(230, 320)), 0);
      expect(
          c.selectableAt(const Offset(230, 320), includeStamps: false), isNull);
      c.select(0);
      c.upgradeSelectedArray();
      final s = _sim(c) as SimArray;
      expect(s.values, ['3', '', '8']);
      expect(s.cellTop, closeTo(300, 0.01));
      expect(s.x, 200);
      c.undo();
      expect(c.elements.single, isA<ArrayElement>());
      c.dispose();
    });
  });

  test('lưu / mở giữ nguyên giá trị, màu, con trỏ, kích thước', () {
    final a = _array()
        .withMark(2, CellMark.error)
        .togglePointer('l', at: 1)
        .togglePointer('r', at: 4)
        .flipPointer('r');
    final m = SimMatrix(
      x: 50,
      y: 400,
      rows: 2,
      cols: 3,
      cell: 40,
      values: const ['0', '1', '1', '2', '', '∞'],
    ).withMark(5, CellMark.path);
    final doc = decodeDocument(encodeDocument(NotetiDocument(pages: [
      PageDocument(elements: [a, m]),
    ])));
    final [da as SimArray, dm as SimMatrix] = doc.pages.single.elements;
    expect(da.values, a.values);
    expect(da.marks, a.marks);
    expect(da.pointers, a.pointers);
    expect(da.cell, a.cell);
    expect((dm.rows, dm.cols, dm.cell), (2, 3, 40.0));
    expect(dm.values, m.values);
    expect(dm.markAt(1, 2), CellMark.path);
  });
}
