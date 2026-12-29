import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/algebra/algebra_catalog.dart';
import 'package:noteti/algebra/expr_parser.dart';
import 'package:noteti/algebra/solver_report.dart';
import 'package:noteti/algebra/rational.dart';
import 'package:noteti/canvas/algebra_renderer.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/geometry/algebra_layout.dart';
import 'package:noteti/models/algebra/algebra_element.dart';
import 'package:noteti/models/algebra/contingency_table.dart';
import 'package:noteti/models/algebra/dice_grid.dart';
import 'package:noteti/models/algebra/formula_card.dart';
import 'package:noteti/models/algebra/function_graph.dart';
import 'package:noteti/models/algebra/number_line.dart';
import 'package:noteti/models/algebra/prob_tree.dart';
import 'package:noteti/models/algebra/slot_box.dart';
import 'package:noteti/models/algebra/urn_model.dart';
import 'package:noteti/models/algebra/variation_table.dart';
import 'package:noteti/models/algebra/venn.dart';
import 'package:noteti/models/page_document.dart';
import 'package:noteti/storage/algebra_codec.dart';
import 'package:noteti/storage/document_codec.dart';
import 'package:noteti/ui/algebra/algebra_actions.dart';
import 'package:noteti/ui/theme/themes.dart';

/// Mỗi loại một đối tượng có dữ liệu "không mặc định".
List<AlgebraElement> _samples() => [
      ProbTree.create(x: 10, y: 20)
          .withSlot(ProbTree.probSlot(ProbTree.nodeKey(0)), '3/10')
          .withSlot(ProbTree.labelSlot(ProbTree.nodeKey(1, 0)), '~B')
          .withChildCount(3)
          .tap(ProbTree.leafKey(0, 1))
          .toggleAuto(),
      ContingencyTable.create(x: 30, y: 40)
          .withSlot(5, '12')
          .tap(5)
          .tap(6)
          .tap(6)
          .toggleAutoSum(),
      VennDiagram.create(sets: 3).tap(1).tap(3).withSlot(0, 'X'),
      SlotBox.create(n: 3).withSlot(1, '9').withSlot(2, '10'),
      UrnModel.create(two: true).withSlot(0, '5').toggleWhite(),
      DiceGrid.create().markWhere((a, b) => a + b == 7).toggleSums(),
      FormulaCard.create('trig'),
      FunctionGraph.create().copyWith(
          f: '(2x+1)/(x-1)', g: 'x', area: true, a: '2', b: 'pi', grid: false),
      VariationTable.create()
          .addPoint()
          .tap(VariationTable.signRegion(2))
          .tap(VariationTable.signRegion(2))
          .withSlot(VariationTable.ySlot(1), '-inf'),
      VariationTable.create(rows: 2).removePoint(),
      NumberLineElement.create()
          .addPoint()
          .tap(NumberLineElement.pointRegion(2))
          .withSlot(2, '-1/2'),
    ];

String _json(AlgebraElement e) => jsonEncode(encodeAlgebra(e));

Offset _center(Box b) => Offset(b.cx, b.cy);

DrawingController _with(AlgebraElement e) =>
    DrawingController()..insertAlgebra(e);

T _at<T>(DrawingController c, [int i = 0]) => c.elements[i] as T;

/// Bấm 1 lần (không kéo) lên đối tượng đã chọn [i] tại [p].
void _tap(DrawingController c, Offset p, [int i = 0]) {
  c.beginDrag(i, p, SelectionHandle.body);
  c.armAlgebraTap();
  c.endDrag();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('mô hình', () {
    test('sơ đồ cây: tự gợi ý nhánh bù, tích lá, tổng đường đi tô', () {
      var t = ProbTree.create()
          .withSlot(ProbTree.probSlot(ProbTree.nodeKey(0)), '0.3')
          .withSlot(ProbTree.probSlot(ProbTree.nodeKey(0, 0)), '0.5')
          .withSlot(ProbTree.probSlot(ProbTree.nodeKey(1, 0)), '0.2');
      expect(t.probOf(1), Rational.of(7, 10));
      expect(t.isSuggested(1), isTrue);
      expect(t.product(1, 0), Rational.of(14, 100));
      t = t.tap(ProbTree.leafKey(0, 0)).tap(ProbTree.leafKey(1, 0));
      expect(t.highlightedSum!.sum, Rational.of(29, 100));
      expect(t.format(t.highlightedSum!.sum), '0,29');
      // Tắt tự tính → không gợi ý nữa.
      expect(t.toggleAuto().probOf(1), isNull);
    });

    test('sơ đồ cây: 3 nhánh đổi tên mặc định, giữ chiều cao tối thiểu', () {
      final t = ProbTree.create().withFirstCount(3);
      expect(t.first.map((n) => n.label), ['A₁', 'A₂', 'A₃']);
      expect(t.height, greaterThanOrEqualTo(t.minHeight));
      final back = t.withFirstCount(2);
      expect(back.first.map((n) => n.label), ['A', 'A\u0304']);
    });

    test('Venn: bấm vùng bật / tắt, 3 → 2 tập bỏ vùng của tập C', () {
      var v = VennDiagram.create(sets: 3);
      const c = 4; // chỉ thuộc C
      v = v.tap(c).tap(1);
      expect(v.isShaded(c), isTrue);
      expect(v.tap(c).isShaded(c), isFalse);
      final two = v.withSets(2);
      expect(two.isShaded(c), isFalse);
      expect(two.isShaded(1), isTrue);
    });

    test('xúc xắc: đếm ô & xác suất', () {
      final d = DiceGrid.create().markWhere((a, b) => a + b == 7);
      expect(d.count, 6);
      expect(d.probability, Rational.of(1, 6));
    });

    test('dãy ô: tích các ô, thêm / bớt ô', () {
      final s = SlotBox.create(n: 3)
          .withSlot(SlotBox.countSlot(0), '9')
          .withSlot(SlotBox.countSlot(1), '9')
          .withSlot(SlotBox.countSlot(2), '8');
      expect(s.product, Rational.of(648));
      expect(s.withLength(5).length, 5);
      expect(s.withLength(0).length, SlotBox.minSlots);
    });
  });

  group('hàm số', () {
    test('bảng biến thiên: bấm ô dấu xoay vòng + → − → 0 → || → trống', () {
      var t = VariationTable.create();
      final k = VariationTable.signRegion(1); // khoảng đầu, đang '+'
      final seen = <String>[];
      for (var i = 0; i < 5; i++) {
        t = t.tap(k);
        seen.add(t.signs[1]);
      }
      expect(seen, ['−', '0', '||', '', '+']);
    });

    test('bảng biến thiên: thêm / bớt mốc giữ cấu trúc 2n − 1 ô dấu', () {
      final t = VariationTable.create(); // −∞ x₁ x₂ +∞
      final more = t.addPoint();
      expect(more.xs, ['−∞', 'x₁', 'x₂', 'x₃', '+∞']);
      expect(more.signs.length, 2 * more.points - 1);
      // Khoảng mới đổi dấu so với khoảng trước nó.
      expect(more.signs, ['', '+', '0', '−', '0', '+', '0', '−', '']);
      expect(more.width, greaterThan(t.width));
      final less = more.removePoint().removePoint().removePoint();
      expect(less.points, VariationTable.minPoints);
      expect(less.signs.length, 3);
      expect(less.removePoint().points, VariationTable.minPoints);
    });

    test('bảng biến thiên: vị trí giá trị theo mũi tên; mốc || có 2 giá trị',
        () {
      final t = VariationTable.create(); // + − +
      expect(t.levelRight(0), YLevel.bottom); // đi lên từ −∞
      expect(t.levelRight(1), YLevel.top); // cực đại
      expect(t.levelRight(2), YLevel.bottom); // cực tiểu
      expect(t.levelRight(3), YLevel.top); // tới +∞
      var b = t;
      while (b.signs[2] != '||') {
        b = b.tap(VariationTable.signRegion(2));
      }
      expect(b.isBreak(1), isTrue);
      expect(b.slotValue(VariationTable.yLeftSlot(1)), '');
      expect(t.slotValue(VariationTable.yLeftSlot(1)), isNull);
      expect(b.levelLeft(1), YLevel.top);
      expect(b.levelRight(1), YLevel.top);
    });

    test('bảng biến thiên: gõ -inf → −∞; 2 hàng không có hàng y', () {
      final t = VariationTable.create()
          .withSlot(VariationTable.ySlot(0), '-inf')
          .withSlot(VariationTable.xSlot(1), '-1');
      expect(t.yv[0], '−∞');
      expect(t.xs[1], '−1');
      final two = t.withRows(2);
      expect(two.labels.take(2), ['x', 'f(x)']);
      expect(two.slotValue(VariationTable.ySlot(0)), isNull);
      expect(two.height, lessThan(t.height));
      expect(two.withRows(3).labels, ['x', "y'", 'y']);
    });

    test('bảng biến thiên: bấm gần mốc → ô tại mốc, giữa → ô khoảng', () {
      final t = VariationTable.create(x: 0, y: 0);
      final l = VariationLayout(t);
      final y = l.rowY(1) + l.unit / 2;
      expect(VariationLayout(t).regionAt(l.px(1), y),
          VariationTable.signRegion(2));
      expect(VariationLayout(t).regionAt((l.px(1) + l.px(2)) / 2, y),
          VariationTable.signRegion(3));
      expect(VariationLayout(t).regionAt(l.px(1), l.rowY(0) + 2), isNull);
    });

    test('đồ thị: cận tô là biểu thức hằng; f lỗi → không vẽ đường', () {
      final g = FunctionGraph.create().copyWith(area: true, a: '-pi/2', b: '1');
      final (lo, hi) = g.areaRange!;
      expect(lo, closeTo(-1.5708, 1e-4));
      expect(hi, 1);
      expect(g.copyWith(b: 'x').areaRange, isNull);
      expect(g.copyWith(f: '2x +').fExpr, isNull);
    });

    test('prettyExpr: x^2 → x², * → ·, sqrt → √', () {
      expect(prettyExpr('x^2 - 3*x + sqrt(x)'), 'x² − 3·x + √(x)');
      expect(prettyExpr('2^10 + pi'), '2¹⁰ + π');
    });

    test('niceStep: 1 / 2 / 5 × 10ᵏ', () {
      expect(niceStep(10, 10), 1);
      expect(niceStep(10, 4), 5);
      expect(niceStep(0.3, 5), closeTo(0.1, 1e-12));
      expect(niceStep(400, 8), 50);
    });
  });

  group('trục số & giải nhanh', () {
    test('trục số: bấm mốc xoay ngoặc, bấm đoạn gạch / bỏ gạch', () {
      var n = NumberLineElement.create(); // (−2; 3], gạch 2 tia
      expect(n.isHatched(0) && n.isHatched(2) && !n.isHatched(1), isTrue);
      n = n.tap(NumberLineElement.pointRegion(0));
      expect(n.marks[0], '[');
      n = n
          .tap(NumberLineElement.pointRegion(0))
          .tap(NumberLineElement.pointRegion(0));
      expect(n.marks[0], ']');
      n = n.tap(NumberLineElement.segmentRegion(1));
      expect(n.isHatched(1), isTrue);
      expect(n.clearHatching().hatched, 0);
      expect(n.withSlot(0, '-5').labels[0], '−5');
    });

    test('trục số: thêm / bớt mốc giữ gạch tia phải', () {
      final n = NumberLineElement.create();
      final more = n.addPoint();
      expect(more.labels, ['−2', '3', 'a₃']);
      expect(more.isHatched(2), isTrue); // đoạn (3; a₃) = tia phải cũ
      expect(more.isHatched(3), isTrue); // tia phải mới
      final back = more.removePoint();
      expect(back.labels, n.labels);
      expect(back.hatched, n.hatched);
      expect(NumberLineElement.create().removePoint().removePoint().points,
          NumberLineElement.minPoints);
    });

    test('trục số: bấm gần mốc → ngoặc, giữa → đoạn', () {
      final n = NumberLineElement.create(x: 0, y: 0);
      final l = NumberLineLayout(n);
      expect(l.regionAt(l.px(1), l.lineY), NumberLineElement.pointRegion(1));
      expect(l.regionAt((l.px(0) + l.px(1)) / 2, l.lineY),
          NumberLineElement.segmentRegion(1));
      expect(l.regionAt(l.x0 + 2, l.lineY), NumberLineElement.segmentRegion(0));
      expect(l.regionAt(l.x1 - 2, l.lineY), NumberLineElement.segmentRegion(2));
    });

    test('giải bậc 2: Δ, nghiệm vô tỉ, nghiệm kép, vô nghiệm', () {
      var r = solve(SolverKind.quadratic, ['1', '-3', '2']);
      expect(r.lines, ['x² − 3x + 2 = 0', 'Δ = 1 > 0', 'x₁ = 1;  x₂ = 2']);
      r = solve(SolverKind.quadratic, ['1', '-1', '-1']);
      expect(r.lines[1], 'Δ = 5 > 0');
      expect(r.lines[2], contains('√5'));
      r = solve(SolverKind.quadratic, ['1', '2', '1']);
      expect(r.lines.last, 'x = −1 (nghiệm kép)');
      r = solve(SolverKind.quadratic, ['1', '0', '1']);
      expect(r.lines.last, 'Phương trình vô nghiệm');
      r = solve(SolverKind.quadratic, ['1/2', '0,5', '']);
      expect(r.ok, isFalse);
      expect(r.error, 'Nhập c');
    });

    test('giải bậc 3, hệ 2 ẩn, cấp số', () {
      final cubic = solve(SolverKind.cubic, ['1', '-6', '11', '-6']);
      expect(cubic.lines.first, 'x³ − 6x² + 11x − 6 = 0');
      expect(cubic.lines.last, 'x₁ = 1;  x₂ = 2;  x₃ = 3');

      final sys = solve(SolverKind.system, ['2', '1', '5', '1', '-1', '1']);
      expect(sys.lines[0], '{ 2x + y = 5');
      expect(sys.lines[1], '{ x − y = 1');
      expect(sys.lines.last, '(x; y) = (2; 1)');
      expect(
          solve(SolverKind.system, ['1', '1', '1', '2', '2', '3']).lines.last,
          'Hệ vô nghiệm');
      expect(
          solve(SolverKind.system, ['1', '1', '1', '2', '2', '2']).lines.last,
          'Hệ có vô số nghiệm');

      final csc = solve(SolverKind.arithmetic, ['3', '2', '10']);
      expect(csc.lines[1], 'u₁₀ = u₁ + 9d = 21');
      expect(csc.lines[2], 'S₁₀ = n(u₁ + uₙ)/2 = 120');
      final csn = solve(SolverKind.geometric, ['1', '1/2', '3']);
      expect(csn.lines[1], 'u₃ = u₁·q^2 = 1/4');
      expect(csn.lines[2], 'S₃ = 7/4');
      expect(csn.lines.last, contains('= 2'));
      expect(solve(SolverKind.arithmetic, ['1', '1', '0']).error,
          'n phải là số nguyên dương');
    });
  });

  group('codec', () {
    test('mỗi loại: mã hóa → giải mã giữ nguyên', () {
      for (final e in _samples()) {
        final back =
            decodeAlgebra(jsonDecode(_json(e)) as Map<String, Object?>);
        expect(back.runtimeType, e.runtimeType);
        expect(_json(back), _json(e), reason: e.kind);
      }
    });

    test('nằm trong tài liệu .noteti', () {
      final doc = NotetiDocument(pages: [
        PageDocument(id: 'p', elements: _samples()),
      ]);
      final back = decodeDocument(encodeDocument(doc));
      final els = back.pages.single.elements;
      expect(els.length, _samples().length);
      for (var i = 0; i < els.length; i++) {
        expect(_json(els[i] as AlgebraElement), _json(_samples()[i]));
      }
    });

    test('thiếu khung / loại lạ → FormatException', () {
      expect(() => decodeAlgebra({'type': 'algebra', 'kind': 'prob-tree'}),
          throwsFormatException);
      expect(
          () => decodeAlgebra({
                'type': 'algebra',
                'kind': '???',
                'x': 0,
                'y': 0,
                'width': 100,
                'height': 100,
              }),
          throwsFormatException);
    });
  });

  group('tương tác', () {
    test('chèn: chọn luôn, vừa trang, 1 bước Undo', () {
      final c = _with(ProbTree.create(x: -500, y: 5000));
      expect(c.selectedIndex, 0);
      final t = _at<ProbTree>(c);
      expect(t.x, greaterThanOrEqualTo(0));
      c.undo();
      expect(c.elements, isEmpty);
    });

    test('bấm đường đi trên cây đã chọn → tô sáng, Undo bỏ tô', () {
      final c = _with(ProbTree.create(x: 100, y: 100));
      final t = _at<ProbTree>(c);
      _tap(c, _center(TreeLayout(t).productBox(1, 0)));
      expect(_at<ProbTree>(c).highlights, {ProbTree.leafKey(1, 0)});
      c.undo();
      expect(_at<ProbTree>(c).highlights, isEmpty);
    });

    test('bấm đúp ô xác suất: hủy cú tô vừa rồi, sửa ô, Tab sang ô kế', () {
      final c = _with(ProbTree.create(x: 100, y: 100));
      final t = _at<ProbTree>(c);
      final p = _center(TreeLayout(t).probBox(0, 0));
      expect(algebraRegionAt(t, p.dx, p.dy), isNotNull);
      _tap(c, p); // cú bấm thứ nhất của cú bấm đúp
      expect(_at<ProbTree>(c).highlights, isNotEmpty);
      c.activateAt(0, p);
      expect(_at<ProbTree>(c).highlights, isEmpty);
      expect(c.isEditingText, isTrue);
      c.textInput.text = '30%';
      expect(c.editNextAlgebraSlot(), isTrue);
      expect(_at<ProbTree>(c).second[0][0].prob, '30%');
      expect(c.isEditingText, isTrue); // đang sửa ô kế tiếp
      c.commitTextEdit();
      // Undo: bỏ số vừa nhập, rồi bỏ cả đối tượng — cú tô không còn trong
      // lịch sử.
      c.undo();
      expect(_at<ProbTree>(c).second[0][0].prob, '');
      expect(_at<ProbTree>(c).highlights, isEmpty);
      c.undo();
      expect(c.elements, isEmpty);
    });

    test('bảng chéo: bấm ô xoay vòng 2 màu rồi bỏ', () {
      final c = _with(ContingencyTable.create(x: 100, y: 100));
      final p = _center(TableLayout(_at(c)).cell(1, 1));
      final id = algebraRegionAt(_at(c), p.dx, p.dy)!;
      _tap(c, p);
      expect(_at<ContingencyTable>(c).marks[id], 1);
      _tap(c, p);
      expect(_at<ContingencyTable>(c).marks[id], 2);
      _tap(c, p);
      expect(_at<ContingencyTable>(c).marks[id], isNull);
    });

    test('Venn: bấm miền giao → tô đúng miền đó; Bỏ tô', () {
      final c = _with(VennDiagram.create(x: 100, y: 100));
      final (x, y) = VennLayout(_at(c)).regionAnchor(3);
      _tap(c, Offset(x, y));
      expect(_at<VennDiagram>(c).isShaded(3), isTrue);
      expect(_at<VennDiagram>(c).isShaded(1), isFalse);
      c.algebraClearMarks();
      expect(_at<VennDiagram>(c).shaded, 0);
    });

    test('xúc xắc: kéo quét tô cả hàng = 1 bước Undo', () {
      final c = _with(DiceGrid.create(x: 100, y: 100));
      final l = DiceLayout(_at(c));
      expect(c.beginAlgebraPaint(0, _center(l.cell(0, 0))), isTrue);
      for (var k = 1; k < 6; k++) {
        c.algebraPaintTo(_center(l.cell(0, k)));
      }
      c.endAlgebraPaint();
      expect(_at<DiceGrid>(c).count, 6);
      // Quét lại từ ô đã tô → xóa.
      c.beginAlgebraPaint(0, _center(l.cell(0, 2)));
      c.algebraPaintTo(_center(l.cell(0, 3)));
      c.endAlgebraPaint();
      expect(_at<DiceGrid>(c).count, 4);
      c.undo();
      expect(_at<DiceGrid>(c).count, 6);
      c.undo();
      expect(_at<DiceGrid>(c).count, 0);
    });

    test('kéo tay nắm góc: đổi rộng / cao độc lập, không nhỏ hơn tối thiểu',
        () {
      final c = _with(VennDiagram.create(x: 100, y: 100));
      final v = _at<VennDiagram>(c);
      c.beginDrag(0, Offset(v.right, v.bottom), SelectionHandle.bottomRight);
      c.dragTo(Offset(v.right + 200, v.bottom));
      expect(_at<VennDiagram>(c).width, closeTo(v.width + 200, 1e-6));
      expect(_at<VennDiagram>(c).height, closeTo(v.height, 1e-6));
      c.dragTo(Offset(v.x + 5, v.y + 5));
      c.endDrag();
      final r = _at<VennDiagram>(c);
      expect(r.width, greaterThanOrEqualTo(r.minWidth));
      expect(r.height, greaterThanOrEqualTo(r.minHeight));
      expect(r.x, v.x);
      expect(r.y, v.y);
    });

    test('thanh nổi: đổi số nhánh / bật tự cộng qua updateSelectedAlgebra', () {
      final c = _with(ContingencyTable.create(x: 100, y: 100));
      final before = _at<ContingencyTable>(c).autoSum;
      c.updateSelectedAlgebra((e) => (e as ContingencyTable).toggleAutoSum());
      expect(_at<ContingencyTable>(c).autoSum, !before);
      c.undo();
      expect(_at<ContingencyTable>(c).autoSum, before);
    });
  });

  group('danh mục & vẽ', () {
    test('mọi công cụ Đại số đều chèn được hoặc là hộp thoại', () {
      for (final d in AlgebraCatalog.all) {
        final e = newAlgebraElement(d.id);
        if (d.section == AlgebraSection.tools) {
          expect(e, isNull, reason: d.id);
        } else {
          expect(e, isNotNull, reason: d.id);
        }
      }
      expect(AlgebraCatalog.search('bayes').map((d) => d.id),
          contains('prob-tree'));
      expect(AlgebraCatalog.search('xuc xac').map((d) => d.id), ['dice']);
    });

    test('vẽ mọi loại không lỗi (kể cả khi ẩn ô đang sửa)', () {
      final palette = NotetiThemes.defaultTheme.board;
      for (final e in [..._samples(), for (final s in _samples()) s]) {
        final rec = ui.PictureRecorder();
        final canvas = ui.Canvas(rec);
        AlgebraRenderer.paint(canvas, e, palette);
        final slots = algebraSlots(e);
        if (slots.isNotEmpty) {
          AlgebraRenderer.paint(canvas, e, palette, hiddenSlot: slots.first.id);
        }
        rec.endRecording().dispose();
      }
    });
  });
}
