import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../algebra/rational.dart';
import '../geometry/algebra_layout.dart';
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
import '../ui/board_theme.dart';
import 'algebra_function_renderer.dart';
import 'character_renderer.dart';
import 'math_text_painter.dart';

/// Màu dùng chung khi vẽ đối tượng Đại số.
class AlgebraColors {
  AlgebraColors(BoardPalette palette, int argb)
      : ink = palette.ink(argb),
        highlight = palette.sim.active,
        condition = palette.sim.path,
        shade = palette.sim.path,
        good = palette.sim.done;

  final Color ink;

  /// Vàng pastel — đang xét / tô sáng.
  final Color highlight;

  /// Xanh pastel — điều kiện (mẫu số của P(A|B)).
  final Color condition;

  /// Tô miền Venn.
  final Color shade;
  final Color good;

  Color get muted => ink.withValues(alpha: 0.5);
  Color get faint => ink.withValues(alpha: 0.07);
}

/// Vẽ các đối tượng Đại số. [hiddenSlot]: ô đang sửa (ô nhập hiển thị
/// thay) — không vẽ chữ ô đó.
abstract final class AlgebraRenderer {
  static double strokeFor(double fontSize) =>
      (fontSize * 0.075).clamp(1.2, 2.4).toDouble();

  static void paint(Canvas canvas, AlgebraElement e, BoardPalette palette,
      {int? hiddenSlot}) {
    final c = AlgebraColors(palette, e.color);
    switch (e) {
      case ProbTree t:
        _paintTree(canvas, t, c, hiddenSlot);
      case ContingencyTable t:
        _paintTable(canvas, t, c, hiddenSlot);
      case VennDiagram v:
        _paintVenn(canvas, v, c, hiddenSlot);
      case SlotBox s:
        _paintSlotBox(canvas, s, c, hiddenSlot);
      case UrnModel u:
        _paintUrn(canvas, u, c, hiddenSlot);
      case DiceGrid d:
        _paintDice(canvas, d, c);
      case FormulaCard f:
        _paintCard(canvas, f, c);
      case FunctionGraph g:
        FunctionRenderer.paintGraph(canvas, g, c);
      case VariationTable t:
        FunctionRenderer.paintVariation(canvas, t, c, hiddenSlot);
      case NumberLineElement n:
        FunctionRenderer.paintNumberLine(canvas, n, c, hiddenSlot);
      case CharacterElement ch:
        CharacterRenderer.paint(canvas, ch, hiddenSlot: hiddenSlot);
      default:
        // Loại từ bản mới hơn: khung chờ.
        canvas.drawRect(
          Rect.fromLTWH(e.x, e.y, e.width, e.height),
          _stroke(c.muted, 1),
        );
    }
  }

  // ---------------------------------------------------------- Tiện ích

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static Paint _fill(Color color) => Paint()..color = color;

  static Rect _rect(Box b) => Rect.fromLTWH(b.x, b.y, b.w, b.h);

  /// Chữ một dòng căn trong [box]; quá rộng → thu nhỏ cho vừa.
  static void text(
    Canvas canvas,
    String s,
    Box box,
    double fontSize,
    Color color, {
    TextAlign align = TextAlign.center,
    bool italic = false,
    bool bold = false,
  }) {
    if (s.isEmpty || box.w <= 0) return;
    TextPainter build(double fs) => TextPainter(
          text: TextSpan(
            text: s,
            style: TextStyle(
              fontSize: fs,
              color: color,
              fontStyle: italic ? FontStyle.italic : FontStyle.normal,
              fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
              height: 1.1,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
    var tp = build(fontSize);
    final room = box.w - 2;
    if (tp.width > room) {
      tp = build(math.max(6, fontSize * room / tp.width));
    }
    final dx = switch (align) {
      TextAlign.left || TextAlign.start => box.x + 1,
      TextAlign.right || TextAlign.end => box.right - tp.width - 1,
      _ => box.cx - tp.width / 2,
    };
    tp.paint(canvas, Offset(dx, box.cy - tp.height / 2));
  }

  /// Gạch chờ điền (ô trống).
  static void _blank(Canvas canvas, Box b, double fs, AlgebraColors c) {
    final w = math.min(b.w * 0.5, fs * 2.2);
    final y = b.cy + fs * 0.45;
    canvas.drawLine(
        Offset(b.cx - w / 2, y), Offset(b.cx + w / 2, y), _stroke(c.muted, 1));
  }

  // -------------------------------------------------------- Sơ đồ cây

  static void _paintTree(
      Canvas canvas, ProbTree t, AlgebraColors c, int? hidden) {
    final l = TreeLayout(t);
    final fs = l.fontSize;
    final sw = strokeFor(fs);

    // Tô sáng đường đi (dưới cạnh).
    final hi = _stroke(c.highlight, math.max(sw * 4, fs * 0.7));
    for (final k in t.highlights) {
      final i = k ~/ 8, j = k % 8;
      if (i >= t.first.length || j >= t.childCount) continue;
      for (final (ax, ay, bx, by) in [l.edge(i), l.edge(i, j)]) {
        canvas.drawLine(Offset(ax, ay), Offset(bx, by), hi);
      }
      canvas.drawRect(_rect(l.nodeBox(i)), _fill(c.highlight));
      canvas.drawRect(_rect(l.nodeBox(i, j)), _fill(c.highlight));
      canvas.drawRect(_rect(l.productBox(i, j)), _fill(c.highlight));
    }

    final line = _stroke(c.ink, sw);
    canvas.drawCircle(Offset(l.rootX, l.rootY), sw * 1.8, _fill(c.ink));
    for (var i = 0; i < t.first.length; i++) {
      final (ax, ay, bx, by) = l.edge(i);
      canvas.drawLine(Offset(ax, ay), Offset(bx, by), line);
      for (var j = 0; j < t.childCount; j++) {
        final (cx, cy, dx, dy) = l.edge(i, j);
        canvas.drawLine(Offset(cx, cy), Offset(dx, dy), line);
      }
    }

    void node(int i, int? j) {
      final key = ProbTree.nodeKey(i, j);
      final n = j == null ? t.first[i] : t.second[i][j];
      final nb = l.nodeBox(i, j);
      if (hidden != ProbTree.labelSlot(key)) {
        if (n.label.isEmpty) {
          _blank(canvas, nb, fs, c);
        } else {
          text(canvas, n.label, nb, fs, c.ink, italic: true);
        }
      }
      if (hidden != ProbTree.probSlot(key)) {
        final pb = l.probBox(i, j);
        final p = n.prob.trim();
        if (p.isNotEmpty) {
          text(canvas, p.replaceAll('-', '−'), pb, fs * 0.9, c.ink);
        } else if (t.auto && t.isSuggested(i, j)) {
          final r = t.probOf(i, j);
          if (r != null) {
            text(canvas, t.format(r), pb, fs * 0.9, c.muted, italic: true);
          }
        } else {
          _blank(canvas, pb, fs * 0.9, c);
        }
      }
    }

    for (var i = 0; i < t.first.length; i++) {
      node(i, null);
      for (var j = 0; j < t.childCount; j++) {
        node(i, j);
        if (t.auto) {
          final p = t.product(i, j);
          if (p != null) {
            text(canvas, '= ${t.format(p)}', l.productBox(i, j), fs * 0.88,
                c.ink,
                align: TextAlign.left);
          }
        }
      }
    }

    // Xác suất toàn phần của các đường đang tô.
    final sum = t.auto ? t.highlightedSum : null;
    if (sum != null && l.footer > 0) {
      final terms = sum.terms.map(t.format).join(' + ');
      final s = sum.terms.length == 1
          ? 'Nhánh tô sáng: ${t.format(sum.sum)}'
          : 'Tổng nhánh tô sáng: $terms = ${t.format(sum.sum)}';
      text(canvas, s, l.footerBox, fs * 0.9, c.ink, align: TextAlign.right);
    }
  }

  // --------------------------------------------------------- Bảng chéo

  static void _paintTable(
      Canvas canvas, ContingencyTable t, AlgebraColors c, int? hidden) {
    final l = TableLayout(t);
    final fs = l.fontSize;
    final sw = strokeFor(fs);
    // Nền tiêu đề + ô tô.
    for (var r = 0; r < 4; r++) {
      for (var col = 0; col < 4; col++) {
        final mark = t.marks[ContingencyTable.cellId(r, col)];
        final Color? bg = switch (mark) {
          1 => c.highlight,
          2 => c.condition,
          _ => (r == 0 || col == 0) ? c.faint : null,
        };
        if (bg != null) canvas.drawRect(_rect(l.cell(r, col)), _fill(bg));
      }
    }
    // Lưới: viền ngoài + vạch trong; vạch tách tiêu đề / tổng đậm hơn.
    final thin = _stroke(c.ink, sw * 0.8);
    final bold = _stroke(c.ink, sw * 1.4);
    final left = l.colX(0), right = l.colX(3) + l.colW(3);
    final top = l.top, bottom = l.top + l.rowH * 4;
    for (var r = 0; r <= 4; r++) {
      final y = top + l.rowH * r;
      canvas.drawLine(
          Offset(left, y), Offset(right, y), r == 1 || r == 3 ? bold : thin);
    }
    for (var col = 0; col <= 4; col++) {
      final x = col == 4 ? right : l.colX(col);
      canvas.drawLine(Offset(x, top), Offset(x, bottom),
          col == 1 || col == 3 ? bold : thin);
    }
    canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), bold);
    // Chữ.
    for (var r = 0; r < 4; r++) {
      for (var col = 0; col < 4; col++) {
        final id = ContingencyTable.cellId(r, col);
        if (hidden == id) continue;
        final s = t.textAt(r, col);
        final b = l.cell(r, col).deflate(2);
        final header = r == 0 || col == 0;
        if (s.isEmpty) {
          if (!header && !t.isAutoTotal(r, col)) _blank(canvas, b, fs, c);
          continue;
        }
        text(canvas, s.replaceAll('-', '−'), b, fs, c.ink,
            italic: header && s != ContingencyTable.totalLabel,
            bold: header && s == ContingencyTable.totalLabel);
      }
    }
  }

  // -------------------------------------------------------------- Venn

  static void _paintVenn(
      Canvas canvas, VennDiagram v, AlgebraColors c, int? hidden) {
    final l = VennLayout(v);
    final sw = strokeFor(l.fontSize);
    final omega = _rect(l.omega);
    final circles = [
      for (final k in l.circles)
        Path()
          ..addOval(Rect.fromCircle(center: Offset(k.cx, k.cy), radius: k.r)),
    ];
    for (final m in v.regions) {
      if (!v.isShaded(m)) continue;
      var p = Path()..addRect(omega);
      for (var k = 0; k < v.sets; k++) {
        p = Path.combine(
          m & (1 << k) != 0
              ? PathOperation.intersect
              : PathOperation.difference,
          p,
          circles[k],
        );
      }
      canvas.drawPath(p, _fill(c.shade));
    }
    canvas.drawRect(omega, _stroke(c.ink, sw));
    for (final p in circles) {
      canvas.drawPath(p, _stroke(c.ink, sw));
    }
    if (hidden != VennDiagram.universeSlot) {
      text(canvas, v.universe, l.universeBox, l.fontSize, c.ink,
          align: TextAlign.left);
    }
    for (var k = 0; k < v.sets; k++) {
      if (hidden == k) continue;
      text(canvas, v.labels[k], l.labelBox(k), l.fontSize, c.ink, italic: true);
    }
  }

  // ------------------------------------------------------------ Dãy ô

  static void _paintSlotBox(
      Canvas canvas, SlotBox s, AlgebraColors c, int? hidden) {
    final l = SlotBoxLayout(s);
    final fs = l.fontSize;
    final sw = strokeFor(fs);
    for (var i = 0; i < s.length; i++) {
      if (hidden != SlotBox.labelSlot(i)) {
        text(canvas, s.labels[i], l.labelBox(i), fs * 0.75, c.muted,
            italic: true);
      }
      final vb = l.valueBox(i);
      canvas.drawRect(_rect(vb), _stroke(c.ink, sw));
      if (hidden != SlotBox.valueSlot(i)) {
        text(canvas, s.values[i], vb.deflate(3), fs, c.ink);
      }
      if (hidden != SlotBox.countSlot(i)) {
        final cb = l.countBox(i);
        if (s.counts[i].isEmpty) {
          _blank(canvas, cb, fs * 0.8, c);
        } else {
          text(canvas, s.counts[i], cb, fs * 0.8, c.ink);
        }
      }
    }
    final p = s.product;
    final line = p == null
        ? 'Số cách = tích các số dưới ô'
        : 'Số cách: ${s.counts.map((e) => e.trim()).join(' · ')} = '
            '${formatRational(p, styleOf(s.counts))}';
    text(canvas, line, l.footer, fs * 0.8, p == null ? c.muted : c.ink);
  }

  // ------------------------------------------------------------ Hộp bi

  static const List<Color> _ballColors = [
    Color(0xFFE57373), // đỏ
    Color(0xFF64B5F6), // xanh
    Color(0xFFFFD54F), // vàng
  ];
  static const Color _white = Color(0xFFFFFFFF);

  static void _paintUrn(
      Canvas canvas, UrnModel u, AlgebraColors c, int? hidden) {
    final l = UrnLayout(u);
    final fs = l.fontSize;
    final sw = strokeFor(fs);
    final colors = [
      _ballColors[0],
      _ballColors[1],
      u.white ? _white : _ballColors[2]
    ];
    final rim = _stroke(c.ink, sw * 0.6);

    // Bán kính chung cho mọi hộp (so sánh được bằng mắt).
    var most = 1;
    for (var k = 0; k < u.urnCount; k++) {
      var n = 0;
      for (var col = 0; col < 3; col++) {
        n += math.min(u.countOf(k, col) ?? 0, UrnModel.maxDots);
      }
      most = math.max(most, n);
    }
    final radius = l.ballRadius(most);

    for (var k = 0; k < u.urnCount; k++) {
      if (hidden != UrnModel.titleSlot(k)) {
        text(canvas, u.titles[k], l.titleBox(k), fs * 1.05, c.ink, bold: true);
      }
      final b = l.body(k);
      final r = math.min(b.w, b.h) * 0.12;
      canvas.drawPath(
        Path()
          ..moveTo(b.x, b.y)
          ..lineTo(b.x, b.bottom - r)
          ..quadraticBezierTo(b.x, b.bottom, b.x + r, b.bottom)
          ..lineTo(b.right - r, b.bottom)
          ..quadraticBezierTo(b.right, b.bottom, b.right, b.bottom - r)
          ..lineTo(b.right, b.y),
        _stroke(c.ink, sw * 1.3),
      );
      final balls = <Color>[
        for (var col = 0; col < 3; col++)
          for (var n = 0;
              n < math.min(u.countOf(k, col) ?? 0, UrnModel.maxDots);
              n++)
            colors[col],
      ];
      final centers = l.ballCenters(k, balls.length, radius: radius);
      for (var i = 0; i < centers.length; i++) {
        final (x, y) = centers[i];
        canvas.drawCircle(Offset(x, y), radius, _fill(balls[i]));
        canvas.drawCircle(Offset(x, y), radius, rim);
      }
      for (var col = 0; col < 3; col++) {
        final row = l.legendRow(k, col);
        final dot = Offset(row.x + row.w * 0.12, row.cy);
        canvas.drawCircle(dot, fs * 0.42, _fill(colors[col]));
        canvas.drawCircle(dot, fs * 0.42, rim);
        text(canvas, '${u.colorNames[col]}:',
            Box(row.x + row.w * 0.2, row.y, row.w * 0.35, row.h), fs, c.ink,
            align: TextAlign.left);
        if (hidden != UrnModel.countSlot(k, col)) {
          text(canvas, u.counts[k][col], l.countBox(k, col), fs, c.ink,
              bold: true, align: TextAlign.left);
        }
      }
    }
    if (u.two) {
      final (x1, x2, y) = l.arrow;
      final head = fs * 0.6;
      final p = _stroke(c.ink, sw * 1.2);
      canvas
        ..drawLine(Offset(x1, y), Offset(x2, y), p)
        ..drawLine(Offset(x2, y), Offset(x2 - head, y - head * 0.6), p)
        ..drawLine(Offset(x2, y), Offset(x2 - head, y + head * 0.6), p);
      if (hidden != UrnModel.transferSlot) {
        text(canvas, u.transfer, l.transferBox, fs * 0.9, c.ink, italic: true);
      }
    }
  }

  // --------------------------------------------------------- Xúc xắc

  static void _paintDice(Canvas canvas, DiceGrid d, AlgebraColors c) {
    final l = DiceLayout(d);
    final fs = l.fontSize;
    final sw = strokeFor(fs);
    for (var k = 0; k < 7; k++) {
      canvas
        ..drawRect(_rect(l.grid(0, k)), _fill(c.faint))
        ..drawRect(_rect(l.grid(k, 0)), _fill(c.faint));
    }
    for (var r = 0; r < 6; r++) {
      for (var col = 0; col < 6; col++) {
        if (d.isMarked(DiceGrid.cellId(r, col))) {
          canvas.drawRect(_rect(l.cell(r, col)), _fill(c.highlight));
        }
      }
    }
    final thin = _stroke(c.ink, sw * 0.6);
    final bold = _stroke(c.ink, sw * 1.3);
    final right = l.left + l.cw * 7, bottom = l.top + l.ch * 7;
    for (var k = 0; k <= 7; k++) {
      final x = l.left + l.cw * k, y = l.top + l.ch * k;
      canvas
        ..drawLine(Offset(x, l.top), Offset(x, bottom), k == 1 ? bold : thin)
        ..drawLine(Offset(l.left, y), Offset(right, y), k == 1 ? bold : thin);
    }
    canvas.drawRect(Rect.fromLTRB(l.left, l.top, right, bottom), bold);
    // Ô góc: chéo phân cách "I \ II".
    final g = l.grid(0, 0);
    canvas.drawLine(Offset(g.x, g.y), Offset(g.right, g.bottom), thin);
    text(canvas, 'II', Box(g.cx, g.y, g.w / 2, g.h / 2), fs * 0.8, c.muted);
    text(canvas, 'I', Box(g.x, g.cy, g.w / 2, g.h / 2), fs * 0.8, c.muted);
    for (var k = 1; k <= 6; k++) {
      text(canvas, '$k', l.grid(0, k), fs * 1.15, c.ink, bold: true);
      text(canvas, '$k', l.grid(k, 0), fs * 1.15, c.ink, bold: true);
    }
    final pairs = l.cw > fs * 3.4;
    for (var r = 0; r < 6; r++) {
      for (var col = 0; col < 6; col++) {
        final s = d.showSums
            ? '${r + col + 2}'
            : (pairs ? '(${r + 1},${col + 1})' : '');
        text(canvas, s, l.cell(r, col), fs, c.ink.withValues(alpha: 0.75));
      }
    }
    final k = d.count;
    final p = d.probability;
    final frac = k == 0 || p.denominator == BigInt.from(36) ? '' : ' = $p';
    text(
        canvas, 'Kết quả thuận lợi: $k / 36$frac', l.footerBox, fs * 1.1, c.ink,
        bold: true);
  }

  // --------------------------------------------------- Thẻ công thức

  static void _paintCard(Canvas canvas, FormulaCard f, AlgebraColors c) {
    final def = f.def;
    final frame = Rect.fromLTWH(f.x, f.y, f.width, f.height);
    final titleH = (f.height * 0.16).clamp(22.0, 44.0);
    canvas
      ..drawRect(Rect.fromLTWH(f.x, f.y, f.width, titleH), _fill(c.highlight))
      ..drawRect(frame, _stroke(c.ink, 1.4))
      ..drawLine(Offset(f.x, f.y + titleH), Offset(f.right, f.y + titleH),
          _stroke(c.ink, 1));
    text(canvas, def?.title ?? f.topic,
        Box(f.x + 10, f.y, f.width - 20, titleH), titleH * 0.5, c.ink,
        bold: true, align: TextAlign.left);
    if (def == null) return;
    // Đo ở cỡ gốc rồi co giãn đều cho vừa khung.
    const base = 18.0, gap = 0.45;
    final sizes = [for (final s in def.lines) MathText.measure(s, base)];
    final w0 = sizes.fold(0.0, (m, s) => math.max(m, s.width));
    final h0 = sizes.fold(0.0, (m, s) => m + s.height) +
        base * gap * (sizes.length - 1);
    final availW = f.width - 24, availH = f.height - titleH - 16;
    final k = math.min(1.8, math.min(availW / w0, availH / h0));
    if (k <= 0) return;
    final fs = base * k;
    var y = f.y + titleH + 8 + (availH - h0 * k) / 2;
    for (var i = 0; i < def.lines.length; i++) {
      MathText.paint(canvas, def.lines[i], Offset(f.x + 12, y), fs, c.ink);
      y += sizes[i].height * k + fs * gap;
    }
  }
}
