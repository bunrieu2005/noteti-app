import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/canvas/page_layout.dart';
import 'package:noteti/geometry/element_transform.dart';
import 'package:noteti/geometry/sim_layout.dart';
import 'package:noteti/models/array_element.dart';
import 'package:noteti/models/page_document.dart';
import 'package:noteti/models/sim/sim_array.dart';
import 'dart:math' as math;

import 'package:noteti/models/sim/sim_element.dart';
import 'package:noteti/models/sim/sim_generate.dart';
import 'package:noteti/models/sim/sim_graph.dart';
import 'package:noteti/models/sim/sim_linked_list.dart';
import 'package:noteti/models/sim/sim_matrix.dart';
import 'package:noteti/models/sim/sim_stack_queue.dart';
import 'package:noteti/models/sim/sim_var.dart';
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

    test('biến: tạo độc lập dưới mảng (chưa có giá trị), kéo đi, bấm đúp '
        'ghi giá trị, Undo', () {
      final c = _with(_array());
      final a = _sim(c) as SimArray;
      c.addSimVariables(const ['sum', ' ', 'max']); // tên trống → bỏ
      expect(c.elements.length, 3);
      expect(c.elements.first, same(a)); // mảng không đổi
      final sum = _sim(c, 1) as SimVar, max = _sim(c, 2) as SimVar;
      expect((sum.name, sum.value), ('sum', ''));
      expect(max.name, 'max');
      // Xếp dưới mảng, không đè nhau, đều trong trang.
      expect(sum.y, greaterThan(a.y + a.height));
      expect(max.x, greaterThan(sum.x + sum.width));
      expect(c.selectedElement, same(max));

      // Kéo biến sum đi chỗ khác.
      final p = _cellCenter(sum, 0);
      c.beginDrag(1, p, SelectionHandle.body);
      c.dragTo(p + const Offset(300, 120));
      c.endDrag();
      final moved = _sim(c, 1) as SimVar;
      expect((moved.x, moved.y), (sum.x + 300, sum.y + 120));

      // Bấm đúp ô → ghi giá trị; mỗi lần 1 bước Undo.
      c.activateAt(1, _cellCenter(moved, 0));
      expect(c.textEdit.value?.simIndex, 1);
      c.textInput.text = ' 15 ';
      c.commitTextEdit();
      expect((_sim(c, 1) as SimVar).value, '15');
      c.undo();
      expect((_sim(c, 1) as SimVar).value, '');
      c.undo(); // kéo
      c.undo(); // tạo cả 2 biến = 1 bước
      expect(c.elements.length, 1);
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

  group('ngăn xếp / hàng đợi / danh sách liên kết', () {
    test('Stack: push / pop, đáy ống đứng yên, lastOut', () {
      var st = SimStack(x: 100, y: 100, items: const ['3', '7', '1']);
      final bottom = st.tubeBottom;
      st = st.push('9').push('4').push('6'); // vượt minSlots → ống mọc lên
      expect(st.items, ['3', '7', '1', '9', '4', '6']);
      expect(st.tubeBottom, closeTo(bottom, 1e-9));
      st = st.pop();
      expect(st.items.last, '4');
      expect(st.lastOut, '6');
      expect(st.tubeBottom, closeTo(bottom, 1e-9));
      // Phần tử 0 ở đáy: ô 0 thấp nhất.
      expect(simCellBox(st, 0).y, greaterThan(simCellBox(st, 1).y));
      expect(SimStack(x: 0, y: 0, items: const []).pop().items, isEmpty);
      var full = SimStack(x: 0, y: 0, items: const []);
      for (var i = 0; i < 20; i++) {
        full = full.push('$i');
      }
      expect(full.length, SimContainer.maxLength);
    });

    test('Queue: enqueue vào rear, dequeue ở front, giữ màu đúng phần tử', () {
      var q = SimQueue(x: 0, y: 0, items: const ['4', '8'])
          .withCellMark(1, CellMark.active)
          .enqueue('15');
      expect(q.items, ['4', '8', '15']);
      q = q.dequeue();
      expect(q.items, ['8', '15']);
      expect(q.marks, [CellMark.active, CellMark.none]);
      expect(q.lastOut, '4');
      expect(q.enqueue('16').lastOut, isNull);
    });

    test('Linked list: chèn / xóa, xuống hàng sau perRow node', () {
      var l = SimLinkedList(x: 0, y: 0, values: const ['12', '99', '37']);
      l = l.insertAt(1, '5').removeAt(3);
      expect(l.values, ['12', '5', '99']);
      final long =
          SimLinkedList(x: 0, y: 0, values: [for (var i = 0; i < 7; i++) '$i']);
      expect(long.rows, 2);
      expect(simCellBox(long, SimLinkedList.perRow).y,
          greaterThan(simCellBox(long, 0).y));
      // Bấm vào ô con trỏ (•) cũng trúng node.
      final n = listNodeBox(long, 2);
      expect(simCellAt(long, n.x + n.width - 2, n.y + n.height / 2), 2);
      expect(SimLinkedList(x: 0, y: 0, values: const []).isEmpty, isTrue);
    });

    test('controller: Push / Pop / Enqueue — mỗi bước 1 Undo', () {
      final c = _with(SimStack(x: 300, y: 200, items: const ['3']));
      expect(c.simPush('  '), isFalse);
      expect(c.simPush('7'), isTrue);
      expect(c.simPush('1'), isTrue);
      c.simPop();
      expect((_sim(c) as SimStack).items, ['3', '7']);
      expect((_sim(c) as SimStack).lastOut, '1');
      c.undo();
      expect((_sim(c) as SimStack).items, ['3', '7', '1']);
      c.undo();
      expect((_sim(c) as SimStack).items, ['3', '7']);
      expect(c.selectedSim, isNotNull);
      c.dispose();

      final q = _with(SimQueue(x: 300, y: 200, items: const ['a', 'b']));
      q.simPop();
      q.simPush('c');
      expect((_sim(q) as SimQueue).items, ['b', 'c']);
      q.undo();
      q.undo();
      expect((_sim(q) as SimQueue).items, ['a', 'b']);
      q.dispose();
    });

    test('controller: danh sách chèn sau node đang chọn, xóa node chọn', () {
      final c = _with(SimLinkedList(x: 100, y: 100, values: const ['1', '3']));
      c.focusSimCell(0);
      c.simPush('2');
      c.simPush('2.5'); // chèn tiếp sau node vừa thêm
      expect((_sim(c) as SimLinkedList).values, ['1', '2', '2.5', '3']);
      c.focusSimCell(0);
      c.simPop();
      expect((_sim(c) as SimLinkedList).values, ['2', '2.5', '3']);
      c.simPop(); // không chọn node → xóa node cuối
      expect((_sim(c) as SimLinkedList).values, ['2', '2.5']);
      c.dispose();
    });

    test('chuột phải / bấm đúp sửa phần tử dùng chung luồng ô', () {
      final c = _with(SimQueue(x: 100, y: 100, items: const ['x', 'y']));
      final p = _cellCenter(_sim(c), 1);
      expect(c.cycleSimMarkAt(p), isTrue);
      expect((_sim(c) as SimQueue).marks[1], CellMark.active);
      c.activateAt(0, p);
      c.textInput.text = 'z';
      c.commitTextEdit();
      expect((_sim(c) as SimQueue).items, ['x', 'z']);
      c.dispose();
    });
  });

  group('cây / đồ thị', () {
    SimGraph g0() => SimGraph.binaryTree(x: 100, y: 100);
    Offset vc(SimGraph g, int i) => Offset(g.center(i).x, g.center(i).y);

    test('model: nhãn, thêm / xóa đỉnh đánh lại chỉ số cạnh', () {
      expect(SimGraph.labelFor(0, letters: true), 'A');
      expect(SimGraph.labelFor(25, letters: true), 'Z');
      expect(SimGraph.labelFor(26, letters: true), 'AA');
      var g = g0();
      expect(g.nextLabel(), '7');
      g = g.removeVertex(1); // bỏ 0–1, 1–3, 1–4
      expect(g.vertices.length, 6);
      expect(g.edges, const [SimEdge(0, 1), SimEdge(1, 4), SimEdge(1, 5)]);
      expect(g.nextLabel(), '1'); // nhãn trống nhỏ nhất
      expect(g.toggleEdge(0, 1).edges.length, 2); // vô hướng: bỏ 0–1
      expect(g.toggleEdge(1, 0).edges.length, 2);
      expect(g.toggleEdge(0, 0), same(g));
      final d = g.copyWith(directed: true);
      expect(d.toggleEdge(1, 0).edges.length, 4); // có hướng: thêm 1→0
      expect(g.withLetters(true).cellValues.first, 'A');
      expect(g.withWeighted(true).edges.first.weight, '1');
      // Cạnh không hợp lệ bị lọc.
      expect(SimGraph(x: 0, y: 0, edges: const [SimEdge(0, 1)]).edges, isEmpty);
    });

    test('hình học: trúng đỉnh / cạnh, cạnh ngược chiều tách song song', () {
      final g = g0();
      final c3 = vc(g, 3);
      expect(vertexAt(g, c3.dx, c3.dy), 3);
      expect(simCellAt(g, c3.dx, c3.dy), 3);
      final s = edgeShape(g, 0); // 0–1
      final mid = Offset((s.x1 + s.x2) / 2, (s.y1 + s.y2) / 2);
      expect(edgeAt(g, mid.dx, mid.dy), 0);
      expect(edgeAt(g, g.x + 2, g.y + 2), isNull);
      // Cắt ở mép đỉnh: đầu cạnh cách tâm đúng bán kính.
      final a = vc(g, 0);
      expect((Offset(s.x1, s.y1) - a).distance, closeTo(g.radius, 1e-6));
      final d = g.copyWith(directed: true).toggleEdge(1, 0);
      final s1 = edgeShape(d, 0), s2 = edgeShape(d, d.edges.length - 1);
      expect((Offset(s1.x1, s1.y1) - Offset(s2.x2, s2.y2)).distance,
          greaterThan(1));
      final f = graphFraction(g, g.x - 50, g.y + g.height + 50);
      expect(f.fx, closeTo(g.radius / g.width, 1e-9)); // kẹp trong khung
      expect(f.fy, closeTo(1 - g.radius / g.height, 1e-9));
    });

    test('kéo đỉnh: 1 bước Undo, khung đứng yên; bấm không kéo → không ghi',
        () {
      final c = _with(g0());
      final g = _sim(c) as SimGraph;
      final p = vc(g, 3);
      c.beginDrag(0, p, SelectionHandle.body);
      c.endDrag();
      expect(c.simFocus, 3);
      expect(c.canUndo, isTrue); // bước chèn
      c.beginDrag(0, p, SelectionHandle.body);
      c.dragTo(p + const Offset(30, -20));
      c.dragTo(p + const Offset(60, -40));
      c.endDrag();
      final moved = _sim(c) as SimGraph;
      expect((moved.x, moved.y), (g.x, g.y));
      expect(moved.center(3).x, closeTo(g.center(3).x + 60, 1e-6));
      c.undo();
      expect((_sim(c) as SimGraph).vertices[3], g.vertices[3]);
      c.undo(); // bước chèn
      expect(c.elements, isEmpty);
      c.dispose();
    });

    test('Nối cạnh: bấm A rồi B → thêm / bỏ cạnh, mỗi lần 1 Undo; Esc', () {
      final c = _with(SimGraph.sample(x: 100, y: 100));
      final g = _sim(c) as SimGraph;
      expect(g.edgeIndex(0, 5), -1);
      c.toggleSimConnect();
      expect(c.simConnectMode, isTrue);
      for (final v in [0, 5]) {
        c.beginDrag(0, vc(_sim(c) as SimGraph, v), SelectionHandle.body);
        c.dragTo(vc(_sim(c) as SimGraph, v) + const Offset(40, 40));
        c.endDrag();
      }
      var now = _sim(c) as SimGraph;
      expect(now.edgeIndex(0, 5), greaterThanOrEqualTo(0));
      expect(now.edges.last.weight, '1');
      expect(now.vertices[5], g.vertices[5]); // không kéo đỉnh
      expect(c.simEdgeFocus, now.edges.length - 1);
      expect(c.active.edgeFocus, isNotNull);
      c.undo();
      expect((_sim(c) as SimGraph).edges.length, g.edges.length);
      c.escape();
      expect(c.simConnectMode, isFalse);
      expect(c.selectedSim, isNotNull); // Esc đầu chỉ thoát chế độ nối
      c.dispose();
    });

    test('bấm đúp: chỗ trống thêm đỉnh, đỉnh sửa nhãn, cạnh sửa trọng số', () {
      final c = _with(g0());
      final g = _sim(c) as SimGraph;
      c.activateAt(0, Offset(g.x + g.width * 0.5, g.y + g.height * 0.6));
      expect((_sim(c) as SimGraph).vertices.length, 8);
      expect(c.simFocus, 7);
      c.activateAt(0, vc(_sim(c) as SimGraph, 0));
      expect(c.textEdit.value?.cell, 0);
      c.textInput.text = 'R';
      c.commitTextEdit();
      expect((_sim(c) as SimGraph).cellValues.first, 'R');
      final s = edgeShape(_sim(c) as SimGraph, 1);
      c.activateAt(0, Offset((s.x1 + s.x2) / 2, (s.y1 + s.y2) / 2));
      expect(c.textEdit.value?.cell, -2);
      c.textInput.text = '9';
      expect(c.editNextSimCell(), isTrue); // Tab → trọng số cạnh kế
      expect(c.textEdit.value?.cell, -3);
      c.commitTextEdit();
      final now = _sim(c) as SimGraph;
      expect(now.weighted, isTrue);
      expect(now.edges[1].weight, '9');
      c.undo();
      expect((_sim(c) as SimGraph).edges[1].weight, '');
      c.dispose();
    });

    test('Delete xóa đỉnh / cạnh đang chọn, nút Xóa xóa cả đồ thị', () {
      final c = _with(g0());
      final g = _sim(c) as SimGraph;
      c.beginDrag(0, vc(g, 1), SelectionHandle.body);
      c.endDrag();
      expect(c.deleteKey(), isTrue);
      expect((_sim(c) as SimGraph).vertices.length, 6);
      expect((_sim(c) as SimGraph).edges.length, 3);
      c.addSimVertex();
      expect((_sim(c) as SimGraph).vertices.length, 7);
      expect(c.simFocus, 6);
      c.toggleSimDirected();
      expect((_sim(c) as SimGraph).directed, isTrue);
      c.setSimLetters(true);
      expect((_sim(c) as SimGraph).cellValues.take(2), ['A', 'B']);
      c.focusSimCell(null);
      expect(c.deleteKey(), isTrue); // không chọn đỉnh → xóa cả đồ thị
      expect(c.elements, isEmpty);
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
    final st = SimStack(x: 10, y: 20, items: const ['1', '2'])
        .pop()
        .withCellMark(0, CellMark.done);
    final q = SimQueue(x: 30, y: 40, cell: 30, items: const ['a']);
    final l = SimLinkedList(x: 50, y: 60, values: const ['p', 'q'])
        .withCellMark(1, CellMark.error);
    final doc = decodeDocument(encodeDocument(NotetiDocument(pages: [
      PageDocument(elements: [a, m, st, q, l]),
    ])));
    final [
      da as SimArray,
      dm as SimMatrix,
      dst as SimStack,
      dq as SimQueue,
      dl as SimLinkedList,
    ] = doc.pages.single.elements;
    expect(dst.items, st.items);
    expect(dst.marks, st.marks);
    expect(dst.lastOut, '2');
    expect(dq.items, ['a']);
    expect(dq.cell, 30);
    expect(dq.lastOut, isNull);
    expect(dl.values, l.values);
    expect(dl.marks, l.marks);
    expect(da.values, a.values);
    expect(da.marks, a.marks);
    expect(da.pointers, a.pointers);
    expect(da.cell, a.cell);
    expect((dm.rows, dm.cols, dm.cell), (2, 3, 40.0));
    expect(dm.values, m.values);
    expect(dm.markAt(1, 2), CellMark.path);
  });

  group('tên + sinh dữ liệu ban đầu', () {
    test('sortedValues: số theo giá trị, chữ theo bảng chữ', () {
      expect(sortedValues(['1', '2', '4', '2', '5']), ['1', '2', '2', '4', '5']);
      expect(sortedValues(['10', '9', '-3', '2.5']), ['-3', '2.5', '9', '10']);
      expect(sortedValues(['c', 'a', 'b']), ['a', 'b', 'c']);
    });
    test('ngẫu nhiên: trong khoảng, tăng dần, không trùng', () {
      final rng = math.Random(7);
      final v = randomValues(10, min: 5, max: 20, rng: rng);
      expect(v.length, 10);
      expect(v.map(int.parse).every((x) => x >= 5 && x <= 20), isTrue);
      final s = randomValues(8,
              min: 1, max: 9, sorted: true, distinct: true, rng: rng)
          .map(int.parse)
          .toList();
      expect(s, [...s]..sort());
      expect(s.toSet().length, 8);
      // Khoảng hẹp hơn số phần tử → cho trùng, không treo.
      expect(randomValues(5, min: 1, max: 2, distinct: true).length, 5);
      expect(randomValues(3, min: 9, max: 1).length, 3); // đảo min / max
      expect(fitCount(['1', '2', '3'], 5), ['1', '2', '3', '', '']);
      expect(fitCount(['1', '2', '3'], 2), ['1', '2']);
    });

    test('cây theo tầng kiểu LeetCode: null bỏ node, con của null không ghi',
        () {
      final t =
          treeFromLevelOrder(parseSimValues('1, 2, 3, null, 5, null, 7, 8'));
      expect(t.cellValues, ['1', '2', '3', '5', '7', '8']);
      expect(t.edges, const [
        SimEdge(0, 1),
        SimEdge(0, 2),
        SimEdge(1, 3),
        SimEdge(2, 4),
        SimEdge(3, 5),
      ]);
      // 5 là con phải của 2 → nằm bên phải 2, cùng tầng với 7.
      expect(t.vertices[3].fx, greaterThan(t.vertices[1].fx));
      expect(t.vertices[3].fy, t.vertices[4].fy);
      expect(t.vertices[5].fx, lessThan(t.vertices[3].fx)); // 8 trái của 5
      expect(treeFromLevelOrder(const ['null', '1']).vertices, isEmpty);
      final full = completeTree(7, letters: true);
      expect(full.cellValues, ['A', 'B', 'C', 'D', 'E', 'F', 'G']);
      expect(full.edges.length, 6);
      // Quá 5 tầng → bỏ phần sâu hơn.
      expect(completeTree(26).vertices.length, 26);
      expect(
          treeFromLevelOrder([for (var i = 0; i < 40; i++) '$i'])
              .vertices
              .length,
          SimGraph.maxVertices);
    });

    test('danh sách cạnh: nhiều kiểu viết, bỏ cạnh sai / trùng', () {
      final p = parseEdgeList('A B 4, A-C:2\nb->d 5; A A; A Z9; B A',
          letters: true, directed: false);
      expect(p.edges,
          const [SimEdge(0, 1, '4'), SimEdge(0, 2, '2'), SimEdge(1, 3, '5')]);
      expect(p.vertices, 4);
      final d = parseEdgeList('0 1, 1 0, 2 5', letters: false, directed: true);
      expect(d.edges.length, 3); // có hướng: 0→1 và 1→0 khác nhau
      expect(d.vertices, 6);
      expect(labelIndex('AA', letters: true), 26);
      expect(labelIndex('x1', letters: false), isNull);
    });

    test('đồ thị ngẫu nhiên luôn liên thông, xếp vòng tròn', () {
      for (var seed = 0; seed < 20; seed++) {
        final n = 2 + seed % 10;
        final edges = randomEdges(n, weighted: true, rng: math.Random(seed));
        final g = circleGraph(n, edges: edges, weighted: true);
        // BFS từ 0 thăm hết.
        final seen = {0};
        final queue = [0];
        while (queue.isNotEmpty) {
          final v = queue.removeLast();
          for (final e in g.edges) {
            final w = e.from == v ? e.to : (e.to == v ? e.from : -1);
            if (w >= 0 && seen.add(w)) queue.add(w);
          }
        }
        expect(seen.length, n);
        expect(g.edges.every((e) => e.weight.isNotEmpty), isTrue);
      }
      final g = circleGraph(4);
      expect(g.vertices.first.fx, closeTo(0.5, 1e-9)); // đỉnh 0 ở trên cùng
      expect(g.vertices.first.fy, closeTo(0.1, 1e-9));
    });

    test('tên: mảng chừa dải trái, loại khác chừa dải trên; Undo đổi tên', () {
      final a = _array();
      final named = a.withName('  dp  ');
      expect(named.name, 'dp');
      expect(named.cellLeft, greaterThan(a.x));
      expect(named.width, a.width + named.nameBand);
      final c0 = _cellCenter(named, 0);
      expect(simCellAt(named, c0.dx, c0.dy), 0);
      expect(simCellAt(named, named.x + 1, c0.dy), isNull); // vùng tên
      final st = SimStack(x: 0, y: 0, items: const ['1']);
      final sn = st.withName('S');
      expect(sn.height, st.height + sn.titleBand);
      expect(sn.tubeTop, st.tubeTop + sn.titleBand);
      final m = SimMatrix(x: 0, y: 0, rows: 2, cols: 2).withName('dp');
      expect(m.resized(3, 3).name, 'dp');
      expect('x' * 40, isNot(SimElement.cleanName('x' * 40)));

      final c = _with(SimQueue(x: 100, y: 100, items: const ['1']));
      c.renameSim('Q');
      expect(_sim(c).name, 'Q');
      c.renameSim('Q '); // như cũ → không thêm bước
      c.undo();
      expect(_sim(c).name, '');
      c.dispose();
    });
  });

  test('lưu / mở giữ tên mọi loại', () {
    final els = <SimElement>[
      _array().withName('a'),
      SimMatrix(x: 0, y: 0, rows: 1, cols: 1).withName('dp'),
      SimStack(x: 0, y: 0, items: const []).withName('S'),
      SimQueue(x: 0, y: 0, items: const []).withName('Q'),
      SimLinkedList(x: 0, y: 0, values: const ['1']).withName('L'),
      SimGraph.binaryTree().withName('T'),
      SimArray(x: 0, y: 0, values: const ['1']),
    ];
    final doc = decodeDocument(encodeDocument(NotetiDocument(pages: [
      PageDocument(elements: els),
    ])));
    expect([for (final e in doc.pages.single.elements) (e as SimElement).name],
        ['a', 'dp', 'S', 'Q', 'L', 'T', '']);
  });

  test('lưu / mở biến: tên, giá trị, vị trí, cỡ, màu', () {
    final v = SimVar(x: 12, y: 34, name: 'sum', value: '3', cell: 40)
        .withCellMark(0, CellMark.done);
    final doc = decodeDocument(encodeDocument(NotetiDocument(pages: [
      PageDocument(elements: [v, SimVar(x: 0, y: 0)]),
    ])));
    final [dv as SimVar, empty as SimVar] = doc.pages.single.elements;
    expect((dv.name, dv.value, dv.x, dv.y, dv.cell, dv.mark),
        ('sum', '3', 12.0, 34.0, 40.0, CellMark.done));
    expect((empty.name, empty.value), ('', ''));
  });

  test('lưu / mở đồ thị: đỉnh, cạnh, trọng số, hướng, màu', () {
    final g = SimGraph.sample(x: 40, y: 50, directed: true)
        .withCellMark(2, CellMark.done)
        .moveVertex(1, 0.333333, 0.25);
    final doc = decodeDocument(encodeDocument(NotetiDocument(pages: [
      PageDocument(elements: [g, SimGraph(x: 0, y: 0)]),
    ])));
    final [dg as SimGraph, empty as SimGraph] = doc.pages.single.elements;
    expect(dg.vertices.length, 6);
    expect(dg.vertices[2].mark, CellMark.done);
    expect(dg.vertices[1].fx, closeTo(0.333333, 1e-4));
    expect(dg.edges, g.edges);
    expect((dg.directed, dg.weighted, dg.letters), (true, true, true));
    expect((dg.width, dg.height), (g.width, g.height));
    expect(empty.vertices, isEmpty);
    expect(empty.directed, isFalse);
  });
}
