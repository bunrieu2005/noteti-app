import '../character/character_geometry.dart';
import '../character/character_spec.dart';
import '../models/algebra/algebra_element.dart';
import '../models/algebra/contingency_table.dart';
import '../models/algebra/dice_grid.dart';
import '../models/algebra/formula_card.dart';
import '../models/algebra/function_graph.dart';
import '../models/algebra/number_line.dart';
import '../models/algebra/prob_tree.dart';
import '../models/algebra/slot_box.dart';
import '../models/algebra/urn_model.dart';
import '../models/algebra/variation_table.dart';
import '../models/algebra/venn.dart';
import '../models/character_element.dart';
import '../models/text_node.dart';

/// Mã hóa / giải mã đối tượng Đại số trong file .noteti
/// (`{"type": "algebra", "kind": …}`).
///
/// Đọc lỏng tay: thiếu trường / sai kiểu → giá trị mặc định (file sửa tay
/// hoặc từ bản khác vẫn mở được); chỉ thiếu khung / loại lạ mới báo lỗi.
Map<String, Object?> encodeAlgebra(AlgebraElement e) {
  double r(double v) => (v * 100).roundToDouble() / 100;
  final m = <String, Object?>{
    'type': 'algebra',
    'kind': e.kind,
    'x': r(e.x),
    'y': r(e.y),
    'width': r(e.width),
    'height': r(e.height),
    'color': e.color,
  };
  switch (e) {
    case ProbTree t:
      m['first'] = [
        for (final n in t.first) [n.label, n.prob]
      ];
      m['second'] = [
        for (final g in t.second)
          [
            for (final n in g) [n.label, n.prob]
          ]
      ];
      m['auto'] = t.auto;
      m['highlights'] = t.highlights.toList()..sort();
    case ContingencyTable t:
      m['corner'] = t.corner;
      m['rows'] = t.rowLabels;
      m['cols'] = t.colLabels;
      m['cells'] = t.cells;
      m['totals'] = t.totals;
      m['auto'] = t.autoSum;
      m['marks'] = [
        for (final k in t.marks.keys.toList()..sort()) [k, t.marks[k]]
      ];
    case VennDiagram v:
      m['sets'] = v.sets;
      m['labels'] = v.labels;
      m['universe'] = v.universe;
      m['shaded'] = v.shaded;
    case SlotBox s:
      m['labels'] = s.labels;
      m['values'] = s.values;
      m['counts'] = s.counts;
    case UrnModel u:
      m['two'] = u.two;
      m['titles'] = u.titles;
      m['counts'] = u.counts;
      m['transfer'] = u.transfer;
      m['white'] = u.white;
    case DiceGrid d:
      m['marked'] = d.marked;
      m['sums'] = d.showSums;
    case FormulaCard f:
      m['topic'] = f.topic;
    case FunctionGraph g:
      m['f'] = g.f;
      m['g'] = g.g;
      m['window'] = [g.xMin, g.xMax, g.yMin, g.yMax];
      m['grid'] = g.grid;
      m['asymptotes'] = g.asymptotes;
      m['area'] = g.area;
      m['a'] = g.a;
      m['b'] = g.b;
    case CharacterElement c:
      m['spec'] = c.spec.toJson();
      if (c.bubble != null) m['bubble'] = c.bubble;
      m['bubbleRight'] = c.bubbleRight;
      if (c.bubble != null) m['bubbleSize'] = [c.bubbleWidth, c.bubbleHeight];
      m['bubbleFont'] = c.bubbleFont.name;
    case NumberLineElement n:
      m['labels'] = n.labels;
      m['marks'] = n.marks;
      m['hatched'] = n.hatched;
    case VariationTable t:
      m['rows'] = t.rows;
      m['labels'] = t.labels;
      m['xs'] = t.xs;
      m['signs'] = t.signs;
      m['yv'] = t.yv;
      m['yl'] = t.yl;
  }
  return m;
}

AlgebraElement decodeAlgebra(Map<String, Object?> m) {
  final kind = m['kind'];
  final x = _d(m['x']), y = _d(m['y']);
  final w = _d(m['width']), h = _d(m['height']);
  if (x == null || y == null || w == null || h == null || w <= 0 || h <= 0) {
    throw const FormatException('đối tượng Đại số thiếu khung');
  }
  final color =
      m['color'] is int ? m['color']! as int : AlgebraElement.defaultInk;
  switch (kind) {
    case 'prob-tree':
      final first = [
        for (final n in _list(m['first'])) _node(n),
      ];
      if (first.length < ProbTree.minFirst ||
          first.length > ProbTree.maxFirst) {
        return ProbTree.create(x: x, y: y, color: color).withFrame(x, y, w, h);
      }
      var second = [
        for (final g in _list(m['second']))
          [for (final n in _list(g)) _node(n)],
      ];
      // Số nhánh con phải đều nhau và đủ cho mọi nhánh tầng 1.
      final count = second.isEmpty ? 0 : second.first.length;
      if (second.length != first.length ||
          count < ProbTree.minSecond ||
          count > ProbTree.maxSecond ||
          second.any((g) => g.length != count)) {
        second = [
          for (var i = 0; i < first.length; i++)
            [for (final l in ProbTree.defaultLabels('B', 2)) TreeNode(l)],
        ];
      }
      return ProbTree(
        x: x,
        y: y,
        width: w,
        height: h,
        color: color,
        first: first,
        second: second,
        auto: m['auto'] != false,
        highlights: {
          for (final k in _list(m['highlights']))
            if (k is int) k
        },
      );
    case 'contingency':
      return ContingencyTable(
        x: x,
        y: y,
        width: w,
        height: h,
        color: color,
        corner: _s(m['corner']),
        rowLabels: _strings(m['rows'], 2, const ['A', 'A\u0304']),
        colLabels: _strings(m['cols'], 2, const ['B', 'B\u0304']),
        cells: _strings(m['cells'], 4, const ['', '', '', '']),
        totals: _strings(m['totals'], 5, const ['', '', '', '', '']),
        autoSum: m['auto'] != false,
        marks: {
          for (final p in _list(m['marks']))
            if (p is List &&
                p.length == 2 &&
                p[0] is int &&
                (p[1] == 1 || p[1] == 2))
              p[0] as int: p[1] as int,
        },
      );
    case 'venn':
      final sets = m['sets'] == 3 ? 3 : 2;
      return VennDiagram(
        x: x,
        y: y,
        width: w,
        height: h,
        color: color,
        sets: sets,
        labels: _strings(m['labels'], 3, const ['A', 'B', 'C']),
        universe: m['universe'] is String ? m['universe']! as String : 'Ω',
        shaded: (m['shaded'] is int ? m['shaded']! as int : 0) &
            ((1 << (1 << sets)) - 1),
      );
    case 'slot-box':
      final labels = [for (final v in _list(m['labels'])) _s(v)];
      final n = labels.length.clamp(SlotBox.minSlots, SlotBox.maxSlots);
      return SlotBox(
        x: x,
        y: y,
        width: w,
        height: h,
        color: color,
        labels: _strings(m['labels'], n,
            [for (var i = 1; i <= n; i++) SlotBox.defaultLabel(i)]),
        values: _strings(m['values'], n, List.filled(n, '')),
        counts: _strings(m['counts'], n, List.filled(n, '')),
      );
    case 'urn':
      final counts = _list(m['counts']);
      return UrnModel(
        x: x,
        y: y,
        width: w,
        height: h,
        color: color,
        two: m['two'] == true,
        titles: _strings(m['titles'], 2, const ['Hộp I', 'Hộp II']),
        counts: [
          for (var u = 0; u < 2; u++)
            _strings(
                u < counts.length ? counts[u] : null, 3, const ['0', '0', '0']),
        ],
        transfer: m['transfer'] is String ? m['transfer']! as String : '',
        white: m['white'] == true,
      );
    case 'dice':
      final marked = m['marked'] is int ? m['marked']! as int : 0;
      return DiceGrid(
        x: x,
        y: y,
        width: w,
        height: h,
        color: color,
        marked: marked & ((1 << 36) - 1),
        showSums: m['sums'] == true,
      );
    case 'formula-card':
      return FormulaCard(
        x: x,
        y: y,
        width: w,
        height: h,
        color: color,
        topic: _s(m['topic']),
      );
    case 'graph':
      final win = [for (final v in _list(m['window'])) _d(v)];
      final ok = win.length == 4 &&
          win.every((v) => v != null) &&
          win[1]! > win[0]! &&
          win[3]! > win[2]!;
      return FunctionGraph(
        x: x,
        y: y,
        width: w,
        height: h,
        color: color,
        f: m['f'] is String ? m['f']! as String : FunctionGraph.defaultF,
        g: _s(m['g']),
        xMin: ok ? win[0]! : -5,
        xMax: ok ? win[1]! : 5,
        yMin: ok ? win[2]! : -5,
        yMax: ok ? win[3]! : 5,
        grid: m['grid'] != false,
        asymptotes: m['asymptotes'] != false,
        area: m['area'] == true,
        a: m['a'] is String ? m['a']! as String : '-1',
        b: m['b'] is String ? m['b']! as String : '1',
      );
    case 'character':
      // File cũ không có cỡ / kiểu chữ bong bóng → cỡ gốc, chữ viết tay.
      final size = _list(m['bubbleSize']);
      double side(int i, double lo, double hi) {
        final v = i < size.length ? size[i] : null;
        return v is num ? v.toDouble().clamp(lo, hi) : lo;
      }

      return CharacterElement(
        x: x,
        y: y,
        width: w,
        height: h,
        spec: CharacterSpec.fromJson(m['spec']),
        bubble: m['bubble'] is String ? m['bubble']! as String : null,
        bubbleRight: m['bubbleRight'] != false,
        bubbleWidth: side(
            0, CharacterGeometry.bubbleWidth, CharacterGeometry.bubbleMaxWidth),
        bubbleHeight: side(1, CharacterGeometry.bubbleHeight,
            CharacterGeometry.bubbleMaxHeight),
        bubbleFont: m['bubbleFont'] is String
            ? TextFont.byName(m['bubbleFont'])
            : TextFont.hand,
      );
    case 'number-line':
      final n = _list(m['labels'])
          .length
          .clamp(NumberLineElement.minPoints, NumberLineElement.maxPoints);
      final marks = _strings(m['marks'], n, const []);
      return NumberLineElement(
        x: x,
        y: y,
        width: w,
        height: h,
        color: color,
        labels: _strings(m['labels'], n, const []),
        marks: [
          for (final s in marks)
            NumberLineElement.markCycle.contains(s) ? s : '',
        ],
        hatched: (m['hatched'] is int ? m['hatched']! as int : 0) &
            ((1 << (n + 1)) - 1),
      );
    case 'variation':
      final rows = m['rows'] == 2 ? 2 : 3;
      final n = _list(m['xs'])
          .length
          .clamp(VariationTable.minPoints, VariationTable.maxPoints);
      final signs = _strings(m['signs'], 2 * n - 1, const []);
      return VariationTable(
        x: x,
        y: y,
        width: w,
        height: h,
        color: color,
        rows: rows,
        labels: _strings(m['labels'], 3, VariationTable.defaultLabels(rows)),
        xs: _strings(m['xs'], n, const []),
        signs: [
          for (final s in signs) VariationTable.signCycle.contains(s) ? s : '',
        ],
        yv: _strings(m['yv'], n, const []),
        yl: _strings(m['yl'], n, const []),
      );
    default:
      throw FormatException('loại đối tượng Đại số "$kind" không hợp lệ');
  }
}

double? _d(Object? v) => v is num && v.isFinite ? v.toDouble() : null;

String _s(Object? v) => v is String ? v : '';

List<Object?> _list(Object? v) => v is List ? v : const [];

/// Đúng [n] chuỗi (thiếu → lấy từ [fallback], thừa → cắt).
List<String> _strings(Object? v, int n, List<String> fallback) {
  final l = _list(v);
  return [
    for (var i = 0; i < n; i++)
      i < l.length && l[i] is String
          ? l[i]! as String
          : (i < fallback.length ? fallback[i] : ''),
  ];
}

TreeNode _node(Object? v) {
  final l = _list(v);
  return TreeNode(
    l.isNotEmpty ? _s(l[0]) : '',
    l.length > 1 ? _s(l[1]) : '',
  );
}
