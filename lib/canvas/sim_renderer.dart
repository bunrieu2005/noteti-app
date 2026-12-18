import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../geometry/sim_layout.dart';
import '../models/sim/sim_array.dart';
import '../models/sim/sim_element.dart';
import '../models/sim/sim_matrix.dart';
import '../ui/board_theme.dart';
import 'element_renderer.dart';

/// Chữ đã layout của một đối tượng mô phỏng (theo bảng màu lúc layout).
class _SimText {
  _SimText(this.palette, this.values, this.indices, this.extra);

  final SimPalette palette;

  /// Giá trị từng ô (null = ô trống).
  final List<TextPainter?> values;

  /// Mảng: chỉ số ô; bảng: chỉ số cột rồi chỉ số hàng.
  final List<TextPainter> indices;

  /// Mảng: nhãn con trỏ (theo thứ tự [SimArray.pointers]).
  final List<TextPainter> extra;
}

/// Vẽ các đối tượng mô phỏng cấu trúc dữ liệu: viền mảnh góc vuông, nền ô
/// theo trạng thái, màu theo theme ([SimPalette]).
abstract final class SimRenderer {
  static final Expando<_SimText> _cache = Expando<_SimText>('sim-text');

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
    }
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
      _ => _SimText(p, const [], const [], const []),
    };
    _cache[e] = t;
    return t;
  }

  /// Giá trị trong ô: dài quá thì thu nhỏ cho vừa.
  static TextPainter? _value(String v, double cell, SimPalette p) {
    if (v.isEmpty) return null;
    final max = cell * 0.88;
    final tp = _label(v, cell * valueRatio, p.text);
    if (tp.width <= max) return tp;
    final fitted = _label(v, cell * valueRatio * max / tp.width, p.text);
    tp.dispose();
    return fitted;
  }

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
