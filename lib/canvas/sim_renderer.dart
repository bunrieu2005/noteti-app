import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../geometry/sim_layout.dart';
import '../models/sim/sim_array.dart';
import '../models/sim/sim_element.dart';
import '../models/sim/sim_graph.dart';
import '../models/sim/sim_linked_list.dart';
import '../models/sim/sim_matrix.dart';
import '../models/sim/sim_stack_queue.dart';
import '../models/sim/sim_var.dart';
import '../ui/board_theme.dart';
import 'element_renderer.dart';

/// Chữ đã layout của một đối tượng mô phỏng (theo bảng màu lúc layout).
class _SimText {
  _SimText(this.palette, this.values, this.indices, this.extra,
      [this.labels = const <String, TextPainter>{}]);

  final SimPalette palette;

  /// Giá trị từng ô (null = ô trống).
  final List<TextPainter?> values;

  /// Mảng: chỉ số ô; bảng: chỉ số cột rồi chỉ số hàng.
  final List<TextPainter> indices;

  /// Mảng: nhãn con trỏ (theo thứ tự [SimArray.pointers]).
  final List<TextPainter> extra;

  /// Nhãn cố định: 'top', 'front', 'rear', 'head', 'NULL', 'empty', 'out'.
  final Map<String, TextPainter> labels;
}

/// Vẽ các đối tượng mô phỏng cấu trúc dữ liệu: viền mảnh góc vuông, nền ô
/// theo trạng thái, màu theo theme ([SimPalette]).
abstract final class SimRenderer {
  static final Expando<_SimText> _cache = Expando<_SimText>('sim-text');
  static final Expando<(SimPalette, String, double, TextPainter)> _names =
      Expando('sim-name');

  /// Cỡ chữ giá trị so với cạnh ô.
  static const double valueRatio = 0.42;

  static Color markColor(CellMark mark, SimPalette p) => switch (mark) {
        CellMark.none => p.fill,
        CellMark.active => p.active,
        CellMark.done => p.done,
        CellMark.error => p.error,
        CellMark.path => p.path,
      };

  /// Màu con trỏ theo nhãn (i, j, k, l, r, mid; nhãn lạ → màu đầu).
  static Color pointerColor(String label, SimPalette p) =>
      p.pointerColor(math.max(0, SimArray.pointerLabels.indexOf(label)));

  /// [hiddenCell]: ô đang sửa (ô nhập hiển thị thay) — không vẽ giá trị.
  static void paint(Canvas canvas, SimElement e, SimPalette p,
      {int? hiddenCell}) {
    switch (e) {
      case SimArray a:
        _paintArray(canvas, a, p, hiddenCell);
      case SimMatrix m:
        _paintMatrix(canvas, m, p, hiddenCell);
      case SimStack st:
        _paintStack(canvas, st, p, hiddenCell);
      case SimQueue q:
        _paintQueue(canvas, q, p, hiddenCell);
      case SimLinkedList l:
        _paintList(canvas, l, p, hiddenCell);
      case SimGraph g:
        _paintGraph(canvas, g, p, hiddenCell);
      case SimVar v:
        _paintVar(canvas, v, p, hiddenCell);
    }
    if (e.name.isNotEmpty) _paintName(canvas, e, p);
  }

  /// Tên đối tượng: mảng → bên trái hàng ô; đồ thị → góc trên-trái trong
  /// khung; còn lại → dải tên phía trên.
  static void _paintName(Canvas canvas, SimElement e, SimPalette p) {
    final size = switch (e) {
      SimArray() => e.cell * valueRatio,
      SimVar() => e.cell * 0.38,
      _ => e.cell * 0.36,
    };
    final text = e is SimVar ? '${e.name} =' : e.name;
    final c = _names[e];
    final TextPainter t;
    if (c != null && identical(c.$1, p) && c.$2 == text && c.$3 == size) {
      t = c.$4;
    } else {
      t = _label(text, size, p.text, bold: true);
      _names[e] = (p, text, size, t);
    }
    switch (e) {
      case SimVar v:
        // "tên =" bên trái ô; dài hơn dải thì thu nhỏ cho vừa.
        final room = v.labelWidth - v.cell * 0.12;
        final k = t.width > room && room > 0 ? room / t.width : 1.0;
        canvas
          ..save()
          ..translate(v.boxLeft - v.cell * 0.12 - t.width * k, v.y + v.cell / 2)
          ..scale(k);
        t.paint(canvas, Offset(0, -t.height / 2));
        canvas.restore();
      case SimArray a:
        final room = a.nameBand - a.cell * 0.15;
        if (t.width > room && room > 0) {
          // Tên dài hơn dải: thu nhỏ cho vừa.
          canvas.save();
          final k = room / t.width;
          canvas
            ..translate(a.x, a.cellTop + a.cell / 2)
            ..scale(k);
          t.paint(canvas, Offset(0, -t.height / 2));
          canvas.restore();
        } else {
          t.paint(
              canvas,
              Offset(a.cellLeft - a.cell * 0.15 - t.width,
                  a.cellTop + (a.cell - t.height) / 2));
        }
      case SimGraph g:
        t.paint(canvas, Offset(g.x + g.cell * 0.15, g.y + g.cell * 0.1));
      default:
        t.paint(canvas, Offset(e.x, e.y + (e.titleBand - t.height) / 2));
    }
  }

  /// [hiddenCell] ≥ 0: nhãn đỉnh đang sửa; −(k+1): trọng số cạnh k đang sửa.
  static void _paintGraph(
      Canvas canvas, SimGraph g, SimPalette p, int? hiddenCell) {
    final t = _textOf(g, p);
    if (g.vertices.isEmpty) {
      final frame = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, p.strokeWidth)
        ..color = p.index.withValues(alpha: 0.5);
      canvas.drawRect(Rect.fromLTWH(g.x, g.y, g.width, g.height), frame);
      _paintCentered(canvas, t.labels['empty']!,
          Offset(g.x + g.width / 2, g.y + g.height / 2));
      return;
    }
    final aw = _arrowWidth(g.cell);
    final line = Paint()
      ..color = p.stroke
      ..strokeWidth = aw
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    for (var k = 0; k < g.edges.length; k++) {
      final s = edgeShape(g, k);
      final from = Offset(s.x1, s.y1), to = Offset(s.x2, s.y2);
      if (g.directed) {
        _arrow(canvas, from, to, p.stroke, aw, g.cell * 0.18);
      } else {
        canvas.drawLine(from, to, line);
      }
    }
    if (g.weighted) {
      final bg = Paint()..color = p.fill;
      for (var k = 0; k < g.edges.length; k++) {
        final w = t.extra[k];
        if (g.edges[k].weight.isEmpty || hiddenCell == -(k + 1)) continue;
        final s = edgeShape(g, k);
        final c = Offset(s.labelX, s.labelY);
        canvas.drawRect(
            Rect.fromCenter(
                center: c,
                width: w.width + g.cell * 0.1,
                height: w.height + g.cell * 0.04),
            bg);
        _paintCentered(canvas, w, c);
      }
    }
    final stroke = _stroke(p, g.cell);
    final fill = Paint()..isAntiAlias = true;
    for (var i = 0; i < g.vertices.length; i++) {
      final c = g.center(i);
      final o = Offset(c.x, c.y);
      fill.color = markColor(g.vertices[i].mark, p);
      canvas
        ..drawCircle(o, g.radius, fill)
        ..drawCircle(o, g.radius, stroke);
      final v = t.values[i];
      if (v != null && i != hiddenCell) _paintCentered(canvas, v, o);
    }
  }

  /// Thành ống (ngăn xếp / hàng đợi): đậm hơn viền ô.
  static Paint _wall(SimPalette p, double cell) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(p.strokeWidth * 1.6, cell * 0.05)
    ..strokeCap = StrokeCap.square
    ..strokeJoin = StrokeJoin.miter
    ..color = p.stroke
    ..isAntiAlias = true;

  static double _arrowWidth(double cell) => math.max(1.5, cell * 0.035);

  static void _paintCentered(Canvas canvas, TextPainter t, Offset c) =>
      t.paint(canvas, c - Offset(t.width / 2, t.height / 2));

  static void _paintStack(
      Canvas canvas, SimStack st, SimPalette p, int? hiddenCell) {
    final t = _textOf(st, p);
    _paintCells(canvas, st, st.marks, t.values, p, hiddenCell);
    final lip = st.slotHeight * 0.25;
    canvas.drawPath(
      Path()
        ..moveTo(st.tubeLeft, st.tubeTop - lip)
        ..lineTo(st.tubeLeft, st.tubeBottom)
        ..lineTo(st.tubeRight, st.tubeBottom)
        ..lineTo(st.tubeRight, st.tubeTop - lip),
      _wall(p, st.cell),
    );
    for (var i = 0; i < st.length; i++) {
      final b = simCellBox(st, i);
      final idx = t.indices[i];
      idx.paint(
          canvas,
          Offset(st.tubeRight + st.rightBand * 0.22,
              b.y + (b.height - idx.height) / 2));
    }
    final color = p.pointerColor(1);
    if (st.isEmpty) {
      _paintCentered(
          canvas,
          t.labels['empty']!,
          Offset((st.tubeLeft + st.tubeRight) / 2,
              st.tubeBottom - st.slotHeight / 2));
      final top = t.labels['topEmpty']!;
      top.paint(
          canvas,
          Offset(st.tubeLeft - top.width - st.cell * 0.12,
              st.tubeBottom - st.slotHeight / 2 - top.height / 2));
    } else {
      final b = simCellBox(st, st.length - 1);
      final cy = b.y + b.height / 2;
      final start = st.x + st.leftBand * 0.62;
      _arrow(
          canvas,
          Offset(start, cy),
          Offset(st.tubeLeft - st.cell * 0.08, cy),
          color,
          _arrowWidth(st.cell),
          st.cell * 0.16);
      final top = t.labels['top']!;
      top.paint(canvas,
          Offset(start - top.width - st.cell * 0.06, cy - top.height / 2));
    }
    final out = t.labels['out'];
    if (out != null) {
      _paintCentered(canvas, out,
          Offset((st.tubeLeft + st.tubeRight) / 2, st.top + st.topBand * 0.4));
    }
  }

  static void _paintQueue(
      Canvas canvas, SimQueue q, SimPalette p, int? hiddenCell) {
    final t = _textOf(q, p);
    _paintCells(canvas, q, q.marks, t.values, p, hiddenCell);
    final wall = _wall(p, q.cell);
    final ext = q.cell * 0.3;
    canvas
      ..drawLine(Offset(q.tubeLeft - ext, q.tubeTop),
          Offset(q.tubeRight + ext, q.tubeTop), wall)
      ..drawLine(Offset(q.tubeLeft - ext, q.tubeBottom),
          Offset(q.tubeRight + ext, q.tubeBottom), wall);
    for (var i = 0; i < q.length; i++) {
      final b = simCellBox(q, i);
      final idx = t.indices[i];
      idx.paint(
          canvas,
          Offset(b.x + (b.width - idx.width) / 2,
              q.tubeBottom + q.bottomBand * 0.18));
    }
    if (q.isEmpty) {
      _paintCentered(
          canvas,
          t.labels['empty']!,
          Offset(
              (q.tubeLeft + q.tubeRight) / 2, (q.tubeTop + q.tubeBottom) / 2));
    } else {
      final same = q.length == 1;
      for (final (name, i, color, shift) in [
        ('front', 0, p.pointerColor(2), same ? -0.24 : 0.0),
        ('rear', q.length - 1, p.pointerColor(1), same ? 0.24 : 0.0),
      ]) {
        final b = simCellBox(q, i);
        final cx = b.x + b.width / 2 + shift * q.slotWidth;
        _arrow(
            canvas,
            Offset(cx, q.top + q.topBand * 0.5),
            Offset(cx, q.tubeTop - q.cell * 0.06),
            color,
            _arrowWidth(q.cell),
            q.cell * 0.16);
        _paintCentered(
            canvas, t.labels[name]!, Offset(cx, q.top + q.topBand * 0.24));
      }
    }
    final out = t.labels['out'];
    if (out != null) {
      _paintCentered(canvas, out,
          Offset(q.x + q.leftBand * 0.42, (q.tubeTop + q.tubeBottom) / 2));
    }
  }

  static void _paintList(
      Canvas canvas, SimLinkedList l, SimPalette p, int? hiddenCell) {
    final t = _textOf(l, p);
    _paintCells(canvas, l, l.marks, t.values, p, hiddenCell);
    final stroke = _stroke(p, l.cell);
    final fill = Paint()..color = p.fill;
    final dot = Paint()..color = p.stroke;
    final aw = _arrowWidth(l.cell);
    final head = l.cell * 0.15;
    final link = Paint()
      ..color = p.stroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = aw
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < l.length; i++) {
      final n = listNodeBox(l, i);
      final ptr =
          Rect.fromLTWH(n.x + l.dataWidth, n.y, l.pointerWidth, n.height);
      canvas
        ..drawRect(ptr, fill)
        ..drawRect(ptr, stroke)
        ..drawCircle(ptr.center, l.cell * 0.07, dot);
      // Mũi tên tới node sau (hoặc NULL).
      final from = ptr.center;
      final next = l.slot(i + 1);
      final to = Offset(next.left, next.top + l.nodeHeight / 2);
      if ((to.dy - from.dy).abs() < 0.5) {
        _arrow(canvas, from, to, p.stroke, aw, head);
      } else {
        // Xuống hàng: vòng ra phải, xuống khe giữa 2 hàng, về trái rồi vào.
        final outX = n.x + l.nodeWidth + l.gap * 0.45;
        final midY = n.y + l.nodeHeight + l.rowGap / 2;
        final inX = to.dx - l.gap * 0.45;
        canvas.drawPath(
          Path()
            ..moveTo(from.dx, from.dy)
            ..lineTo(outX, from.dy)
            ..lineTo(outX, midY)
            ..lineTo(inX, midY)
            ..lineTo(inX, to.dy),
          link,
        );
        _arrow(canvas, Offset(inX, to.dy), to, p.stroke, aw, head);
      }
    }
    final nul = t.labels['NULL']!;
    final ns = l.slot(l.length);
    nul.paint(
        canvas,
        Offset(
            ns.left + l.cell * 0.08, ns.top + (l.nodeHeight - nul.height) / 2));
    // head → node đầu (hoặc NULL nếu rỗng).
    final h = t.labels['head']!;
    final first = l.slot(0);
    final hx = l.isEmpty
        ? first.left + l.cell * 0.08 + nul.width / 2
        : first.left + l.dataWidth / 2;
    _arrow(canvas, Offset(hx, l.top + l.topBand * 0.48),
        Offset(hx, first.top - l.cell * 0.05), p.pointerColor(0), aw, head);
    _paintCentered(canvas, h, Offset(hx, l.top + l.topBand * 0.22));
  }

  static Paint _stroke(SimPalette p, double cell) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(p.strokeWidth, cell * 0.025)
    ..color = p.stroke
    ..isAntiAlias = true;

  /// Nền + viền các ô, rồi giá trị căn giữa.
  static void _paintCells(Canvas canvas, SimElement e, List<CellMark> marks,
      List<TextPainter?> values, SimPalette p, int? hiddenCell) {
    final n = simCellCount(e);
    final fill = Paint();
    for (var i = 0; i < n; i++) {
      final b = simCellBox(e, i);
      fill.color = markColor(marks[i], p);
      canvas.drawRect(Rect.fromLTWH(b.x, b.y, b.width, b.height), fill);
    }
    final stroke = _stroke(p, e.cell);
    for (var i = 0; i < n; i++) {
      final b = simCellBox(e, i);
      canvas.drawRect(Rect.fromLTWH(b.x, b.y, b.width, b.height), stroke);
      final v = values[i];
      if (v != null && i != hiddenCell) {
        v.paint(
            canvas,
            Offset(b.x + (b.width - v.width) / 2,
                b.y + (b.height - v.height) / 2));
      }
    }
  }

  static void _paintArray(
      Canvas canvas, SimArray a, SimPalette p, int? hiddenCell) {
    final t = _textOf(a, p);
    _paintCells(canvas, a, a.marks, t.values, p, hiddenCell);
    for (var i = 0; i < a.length; i++) {
      final idx = t.indices[i];
      idx.paint(
          canvas,
          Offset(a.cellCenterX(i) - idx.width / 2,
              a.cellTop - idx.height - a.indexBand * 0.08));
    }
    for (var k = 0; k < a.pointers.length; k++) {
      final ptr = a.pointers[k];
      final s = pointerShape(a, ptr);
      final color = pointerColor(ptr.label, p);
      _arrow(canvas, Offset(s.x, s.tailY), Offset(s.x, s.tipY), color,
          math.max(1.5, a.cell * 0.035), a.cell * 0.16);
      final label = t.extra[k];
      label.paint(
          canvas, Offset(s.x - label.width / 2, s.labelY - label.height / 2));
    }
  }

  /// Biến: "tên =" (tên vẽ ở [_paintName]) rồi ô vuông chứa giá trị.
  static void _paintVar(Canvas canvas, SimVar v, SimPalette p, int? hiddenCell) {
    final t = _textOf(v, p);
    _paintCells(canvas, v, v.cellMarks, t.values, p, hiddenCell);
  }

  static void _paintMatrix(
      Canvas canvas, SimMatrix m, SimPalette p, int? hiddenCell) {
    final t = _textOf(m, p);
    _paintCells(canvas, m, m.marks, t.values, p, hiddenCell);
    for (var c = 0; c < m.cols; c++) {
      final idx = t.indices[c];
      idx.paint(
          canvas,
          Offset(m.gridLeft + (c + 0.5) * m.cell - idx.width / 2,
              m.gridTop - idx.height - m.colBand * 0.12));
    }
    for (var r = 0; r < m.rows; r++) {
      final idx = t.indices[m.cols + r];
      idx.paint(
          canvas,
          Offset(m.gridLeft - idx.width - m.rowBand * 0.2,
              m.gridTop + (r + 0.5) * m.cell - idx.height / 2));
    }
  }

  /// Mũi tên từ [from] tới [to], đầu tam giác đặc.
  static void _arrow(Canvas canvas, Offset from, Offset to, Color color,
      double width, double head) {
    final d = to - from;
    final len = d.distance;
    if (len == 0) return;
    final u = d / len;
    final n = Offset(-u.dy, u.dx);
    final base = to - u * head;
    canvas
      ..drawLine(
          from,
          base,
          Paint()
            ..color = color
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round)
      ..drawPath(
          Path()
            ..moveTo(to.dx, to.dy)
            ..lineTo(base.dx + n.dx * head * 0.55, base.dy + n.dy * head * 0.55)
            ..lineTo(base.dx - n.dx * head * 0.55, base.dy - n.dy * head * 0.55)
            ..close(),
          Paint()
            ..color = color
            ..isAntiAlias = true);
  }

  static _SimText _textOf(SimElement e, SimPalette p) {
    final cached = _cache[e];
    if (cached != null && identical(cached.palette, p)) return cached;
    final t = switch (e) {
      SimArray a => _SimText(
          p,
          [for (final v in a.values) _value(v, a.cell, p)],
          [
            for (var i = 0; i < a.length; i++)
              _label('$i', a.cell * 0.28, p.index),
          ],
          [
            for (final ptr in a.pointers)
              _label(ptr.label, a.cell * 0.32, pointerColor(ptr.label, p),
                  bold: true),
          ],
        ),
      SimVar v => _SimText(
          p,
          [_value(v.value, v.cell, p, maxWidth: v.boxWidth * 0.9)],
          const <TextPainter>[],
          const <TextPainter>[],
        ),
      SimMatrix m => _SimText(
          p,
          [for (final v in m.values) _value(v, m.cell, p)],
          [
            for (var c = 0; c < m.cols; c++)
              _label('$c', m.cell * 0.28, p.index),
            for (var r = 0; r < m.rows; r++)
              _label('$r', m.cell * 0.28, p.index),
          ],
          const <TextPainter>[],
        ),
      SimStack st => _SimText(
          p,
          [
            for (final v in st.items)
              _value(v, st.cell, p, maxWidth: st.slotWidth * 0.9),
          ],
          [
            for (var i = 0; i < st.length; i++)
              _label('$i', st.cell * 0.26, p.index),
          ],
          const <TextPainter>[],
          {
            'top': _label('top', st.cell * 0.32, p.pointerColor(1), bold: true),
            'topEmpty': _label('top = −1', st.cell * 0.28, p.pointerColor(1),
                bold: true),
            'empty': _label('(rỗng)', st.cell * 0.28, p.index),
            if (st.lastOut != null)
              'out': _faded('Pop ↑ ${st.lastOut}', st.cell * 0.3, p),
          },
        ),
      SimQueue q => _SimText(
          p,
          [
            for (final v in q.items)
              _value(v, q.cell, p, maxWidth: q.slotWidth * 0.9),
          ],
          [
            for (var i = 0; i < q.length; i++)
              _label('$i', q.cell * 0.26, p.index),
          ],
          const <TextPainter>[],
          {
            'front':
                _label('front', q.cell * 0.3, p.pointerColor(2), bold: true),
            'rear': _label('rear', q.cell * 0.3, p.pointerColor(1), bold: true),
            'empty': _label('(rỗng)', q.cell * 0.28, p.index),
            if (q.lastOut != null)
              'out': _faded('← ${q.lastOut}', q.cell * 0.32, p),
          },
        ),
      SimLinkedList l => _SimText(
          p,
          [
            for (final v in l.values)
              _value(v, l.cell, p, maxWidth: l.dataWidth * 0.9),
          ],
          const <TextPainter>[],
          const <TextPainter>[],
          {
            'head': _label('head', l.cell * 0.3, p.pointerColor(0), bold: true),
            'NULL': _label('NULL', l.cell * 0.32, p.index, bold: true),
          },
        ),
      SimGraph g => _SimText(
          p,
          [
            for (final v in g.vertices)
              _value(v.label, g.cell, p, maxWidth: g.radius * 1.7),
          ],
          const <TextPainter>[],
          [
            for (final e in g.edges)
              _label(e.weight, g.cell * 0.3, p.index, bold: true),
          ],
          {
            'empty': _label('(Bấm đúp để thêm đỉnh)', g.cell * 0.3, p.index),
          },
        ),
      _ => _SimText(p, const [], const [], const []),
    };
    _cache[e] = t;
    return t;
  }

  /// Giá trị trong ô: dài quá thì thu nhỏ cho vừa.
  static TextPainter? _value(String v, double cell, SimPalette p,
      {double? maxWidth}) {
    if (v.isEmpty) return null;
    final max = maxWidth ?? cell * 0.88;
    final tp = _label(v, cell * valueRatio, p.text);
    if (tp.width <= max) return tp;
    final fitted = _label(v, cell * valueRatio * max / tp.width, p.text);
    tp.dispose();
    return fitted;
  }

  /// Chữ mờ (giá trị vừa lấy ra khỏi ngăn xếp / hàng đợi).
  static TextPainter _faded(String text, double fontSize, SimPalette p) =>
      _label(text, fontSize, p.text.withValues(alpha: 0.45), bold: true);

  static TextPainter _label(String text, double fontSize, Color color,
          {bool bold = false}) =>
      TextPainter(
        text: TextSpan(
          text: text,
          style: ElementRenderer.textStyle(fontSize, color)
              .copyWith(height: 1, fontWeight: bold ? FontWeight.w700 : null),
        ),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout();
}
