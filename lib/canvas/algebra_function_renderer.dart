import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../algebra/expr_parser.dart';
import '../algebra/graph_sampler.dart';
import '../algebra/rational.dart';
import '../geometry/algebra_layout.dart';
import '../models/algebra/function_graph.dart';
import '../models/algebra/number_line.dart';
import '../models/algebra/variation_table.dart';
import 'algebra_renderer.dart';

/// Vẽ đồ thị hàm số và bảng xét dấu / biến thiên (tách khỏi
/// [AlgebraRenderer] cho gọn).
abstract final class FunctionRenderer {
  /// Màu đường thứ hai g(x).
  static const Color secondCurve = Color(0xFF2F6FD6);

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  static void _dashedLine(
      Canvas canvas, Offset a, Offset b, Paint paint, double dash) {
    final d = b - a;
    final len = d.distance;
    if (len < 1e-6) return;
    final u = d / len;
    for (var s = 0.0; s < len; s += dash * 1.8) {
      canvas.drawLine(a + u * s, a + u * math.min(s + dash, len), paint);
    }
  }

  static void _arrowHead(
      Canvas canvas, Offset from, Offset tip, double size, Paint paint) {
    final d = tip - from;
    if (d.distance < 1e-6) return;
    final u = d / d.distance;
    final n = Offset(-u.dy, u.dx);
    final base = tip - u * size;
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(base.dx + n.dx * size * 0.45, base.dy + n.dy * size * 0.45)
        ..lineTo(base.dx - n.dx * size * 0.45, base.dy - n.dy * size * 0.45)
        ..close(),
      Paint()..color = paint.color,
    );
  }

  // ---------------------------------------------------------- Đồ thị

  /// Bộ đệm lấy mẫu (khóa: biểu thức + khung) — vẽ lại khi kéo không phải
  /// tính lại.
  static final LinkedHashMap<String, SampledCurve?> _curves =
      LinkedHashMap<String, SampledCurve?>();
  static final LinkedHashMap<String, List<SlantAsymptote>> _slants =
      LinkedHashMap<String, List<SlantAsymptote>>();

  static T _cached<T>(
      LinkedHashMap<String, T> cache, String key, T Function() compute) {
    if (cache.containsKey(key)) {
      final v = cache.remove(key) as T;
      cache[key] = v;
      return v;
    }
    final v = compute();
    cache[key] = v;
    if (cache.length > 48) cache.remove(cache.keys.first);
    return v;
  }

  static SampledCurve? _curve(String src, GraphWindow w) => _cached(
        _curves,
        '$src|${w.xMin}|${w.xMax}|${w.yMin}|${w.yMax}',
        () {
          final e = tryParseExpr(src).expr;
          return e == null ? null : sampleCurve(e, w, steps: 700);
        },
      );

  static List<SlantAsymptote> _slant(String src) => _cached(_slants, src, () {
        final e = tryParseExpr(src).expr;
        return e == null || !e.hasVariable
            ? const <SlantAsymptote>[]
            : slantAsymptotes(e);
      });

  static String _num(double v) => formatNumber(v);

  static void paintGraph(Canvas canvas, FunctionGraph g, AlgebraColors c) {
    final l = GraphLayout(g);
    final fs = l.fontSize;
    final sw = AlgebraRenderer.strokeFor(fs);
    final frame = Rect.fromLTWH(g.x, g.y, g.width, g.height);
    final plot = Rect.fromLTWH(l.plot.x, l.plot.y, l.plot.w, l.plot.h);
    final w = g.window;

    canvas.save();
    canvas.clipRect(frame);

    // Lưới.
    if (g.grid) {
      final p = _stroke(c.ink.withValues(alpha: 0.12), 1);
      for (final x in l.xTicks) {
        canvas.drawLine(
            Offset(l.px(x), plot.top), Offset(l.px(x), plot.bottom), p);
      }
      for (final y in l.yTicks) {
        canvas.drawLine(
            Offset(plot.left, l.py(y)), Offset(plot.right, l.py(y)), p);
      }
    }

    // Miền tô giữa f và g (hoặc trục hoành) trên [a, b].
    final range = g.areaRange;
    final fe = g.fExpr;
    double? area;
    if (range != null && fe != null) {
      final r = areaBetween(fe, g.gExpr, range.$1, range.$2);
      if (r != null) {
        area = r.area;
        final path = Path();
        for (var i = 0; i < r.polygon.length; i++) {
          final pt = r.polygon[i];
          final o = Offset(l.px(pt.x), l.py(pt.y));
          i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
        }
        path.close();
        canvas.save();
        canvas.clipRect(plot);
        canvas.drawPath(
            path, Paint()..color = c.condition.withValues(alpha: 0.55));
        canvas.clipPath(path);
        final hatch = _stroke(c.ink.withValues(alpha: 0.35), 1);
        final b = path.getBounds();
        final gap = math.max(6.0, fs * 0.6);
        for (var s = b.left - b.height; s < b.right; s += gap) {
          canvas.drawLine(
              Offset(s, b.bottom), Offset(s + b.height, b.top), hatch);
        }
        canvas.restore();
      }
    }

    // Trục.
    final axis = _stroke(c.ink, sw * 0.8);
    final head = fs * 0.6;
    final ox = l.hasYAxis ? l.px(0) : null;
    final oy = l.hasXAxis ? l.py(0) : null;
    if (oy != null) {
      canvas.drawLine(Offset(plot.left, oy), Offset(plot.right, oy), axis);
      _arrowHead(
          canvas, Offset(plot.left, oy), Offset(plot.right, oy), head, axis);
      AlgebraRenderer.text(
          canvas,
          'x',
          Box(plot.right - fs * 1.4, oy + fs * 0.2, fs * 1.2, fs * 1.3),
          fs,
          c.ink,
          italic: true);
    }
    if (ox != null) {
      canvas.drawLine(Offset(ox, plot.bottom), Offset(ox, plot.top), axis);
      _arrowHead(
          canvas, Offset(ox, plot.bottom), Offset(ox, plot.top), head, axis);
      AlgebraRenderer.text(
          canvas,
          'y',
          Box(ox - fs * 1.5, plot.top - fs * 0.1, fs * 1.2, fs * 1.3),
          fs,
          c.ink,
          italic: true);
    }
    if (ox != null && oy != null) {
      AlgebraRenderer.text(
          canvas,
          'O',
          Box(ox - fs * 1.3, oy + fs * 0.1, fs * 1.2, fs * 1.2),
          fs * 0.9,
          c.ink,
          italic: true);
    }

    // Vạch chia + số (dọc theo trục, hoặc mép khung nếu trục nằm ngoài).
    final tickFs = fs * 0.78;
    final tick = _stroke(c.ink, 1);
    final xLabelY = oy ?? plot.bottom - tickFs * 1.4;
    for (final x in l.xTicks) {
      if (x == 0 && ox != null) continue;
      final X = l.px(x);
      if (X > plot.right - fs * 1.5) continue;
      if (oy != null) {
        canvas.drawLine(Offset(X, oy - 3), Offset(X, oy + 3), tick);
      }
      AlgebraRenderer.text(canvas, _num(x).replaceAll('-', '−'),
          Box(X - fs * 2, xLabelY + 3, fs * 4, tickFs * 1.3), tickFs, c.muted);
    }
    final yLabelX = ox ?? plot.left + tickFs * 2.6;
    for (final y in l.yTicks) {
      if (y == 0 && oy != null) continue;
      final Y = l.py(y);
      if (Y < plot.top + fs * 1.5) continue;
      if (ox != null) {
        canvas.drawLine(Offset(ox - 3, Y), Offset(ox + 3, Y), tick);
      }
      AlgebraRenderer.text(
          canvas,
          _num(y).replaceAll('-', '−'),
          Box(yLabelX - fs * 4.2, Y - tickFs * 0.65, fs * 3.9, tickFs * 1.3),
          tickFs,
          c.muted,
          align: TextAlign.right);
    }

    // Đường cong + tiệm cận.
    canvas.save();
    canvas.clipRect(plot);
    final asym = _stroke(c.muted, 1.2);
    final dash = math.max(4.0, fs * 0.45);
    void curve(String src, Color color) {
      final s = _curve(src, w);
      if (s == null) return;
      if (g.asymptotes) {
        for (final a in s.verticalAsymptotes) {
          _dashedLine(canvas, Offset(l.px(a), plot.top),
              Offset(l.px(a), plot.bottom), asym, dash);
        }
        for (final a in _slant(src)) {
          double yAt(double x) => a.slope * x + a.intercept;
          final x1 = a.side > 0 ? (w.xMin + w.xMax) / 2 : w.xMin;
          final x2 = a.side > 0 ? w.xMax : (w.xMin + w.xMax) / 2;
          // Hai phía trùng nhau đã gộp → kẻ hết khung.
          final both = _slant(src).length == 1;
          _dashedLine(
              canvas,
              Offset(l.px(both ? w.xMin : x1), l.py(yAt(both ? w.xMin : x1))),
              Offset(l.px(both ? w.xMax : x2), l.py(yAt(both ? w.xMax : x2))),
              asym,
              dash);
        }
      }
      final p = _stroke(color, sw * 1.25);
      for (final seg in s.segments) {
        final path = Path()..moveTo(l.px(seg.first.x), l.py(seg.first.y));
        for (var i = 1; i < seg.length; i++) {
          path.lineTo(l.px(seg[i].x), l.py(seg[i].y));
        }
        canvas.drawPath(path, p);
      }
    }

    if (g.hasG) curve(g.g, secondCurve);
    curve(g.f, c.ink);
    canvas.restore();

    // Chú thích.
    var line = 0;
    void legend(String s, Color color) {
      final b = l.legend(line++);
      AlgebraRenderer.text(canvas, s, b, fs, color, align: TextAlign.left);
    }

    final fErr = tryParseExpr(g.f).error;
    if (fErr != null) {
      legend('f(x): ${fErr.message}', c.muted);
    } else {
      legend('y = ${prettyExpr(g.f)}', c.ink);
    }
    if (g.hasG) {
      final gErr = tryParseExpr(g.g).error;
      legend(gErr != null ? 'g(x): ${gErr.message}' : 'y = ${prettyExpr(g.g)}',
          gErr != null ? c.muted : secondCurve);
    }
    if (area != null) {
      legend('S ≈ ${_num(area)}', c.ink);
    }
    canvas.restore();
  }

  // ------------------------------------------------- Bảng biến thiên

  static void paintVariation(
      Canvas canvas, VariationTable t, AlgebraColors c, int? hiddenSlot) {
    final l = VariationLayout(t);
    final fs = l.fontSize;
    final sw = AlgebraRenderer.strokeFor(fs);
    final line = _stroke(c.ink, sw);
    final frame = Rect.fromLTWH(t.x, t.y, t.width, t.height);

    canvas.drawRect(frame, line);
    for (var r = 1; r < t.rows; r++) {
      final y = l.rowY(r);
      canvas.drawLine(Offset(t.x, y), Offset(t.right, y), line);
    }
    canvas.drawLine(
        Offset(t.x + l.labelW, t.y), Offset(t.x + l.labelW, t.bottom), line);

    void slotText(int slot, String s, Box b,
        {bool italic = false, TextAlign align = TextAlign.center}) {
      if (slot == hiddenSlot) return;
      if (s.isEmpty) {
        // Gạch chờ điền (bấm đúp để gõ).
        final w = math.min(b.w * 0.5, fs * 1.8);
        final y = b.cy + fs * 0.45;
        canvas.drawLine(Offset(b.cx - w / 2, y), Offset(b.cx + w / 2, y),
            _stroke(c.muted, 1));
        return;
      }
      AlgebraRenderer.text(canvas, s, b, fs, c.ink,
          italic: italic, align: align);
    }

    for (var r = 0; r < t.rows; r++) {
      slotText(
          VariationTable.labelSlot(r), t.labels[r], l.labelBox(r).deflate(2),
          italic: true);
    }
    for (var i = 0; i < t.points; i++) {
      slotText(VariationTable.xSlot(i), t.xs[i], l.xBox(i));
    }

    // Hàng dấu.
    final bottom = t.rows == 3 ? t.bottom : l.rowY(1) + l.unit;
    for (var k = 0; k < t.signs.length; k++) {
      final s = t.signs[k];
      final b = l.signBox(k);
      if (s == '||') {
        final x = b.cx;
        final gap = math.max(2.0, fs * 0.14);
        canvas.drawLine(
            Offset(x - gap, l.rowY(1)), Offset(x - gap, bottom), line);
        canvas.drawLine(
            Offset(x + gap, l.rowY(1)), Offset(x + gap, bottom), line);
      } else if (s.isNotEmpty) {
        AlgebraRenderer.text(canvas, s, b, fs * 1.1, c.ink);
      }
    }

    if (t.rows < 3) return;

    // Hàng biến thiên: giá trị + mũi tên.
    for (var i = 0; i < t.points; i++) {
      slotText(VariationTable.ySlot(i), t.yv[i], l.yBox(i));
      if (t.isBreak(i)) {
        slotText(VariationTable.yLeftSlot(i), t.yl[i], l.yLeftBox(i));
      }
    }
    final arrow = _stroke(c.ink, sw * 0.9);
    for (var k = 0; k < t.points - 1; k++) {
      final a = l.arrow(k);
      if (a == null) continue;
      final (x1, y1, x2, y2) = a;
      final from = Offset(x1, y1), to = Offset(x2, y2);
      canvas.drawLine(from, to, arrow);
      _arrowHead(canvas, from, to, fs * 0.55, arrow);
    }
  }

  // ----------------------------------------------------------- Trục số

  static void paintNumberLine(
      Canvas canvas, NumberLineElement n, AlgebraColors c, int? hiddenSlot) {
    final l = NumberLineLayout(n);
    final fs = l.fontSize;
    final sw = AlgebraRenderer.strokeFor(fs);
    final line = _stroke(c.ink, sw);
    final y = l.lineY;

    // Gạch bỏ (sọc chéo phía trên trục).
    final hatch =
        _stroke(c.ink.withValues(alpha: 0.75), math.max(1.0, sw * 0.7));
    final h = fs * 0.75;
    final gap = math.max(5.0, fs * 0.45);
    for (var k = 0; k <= n.points; k++) {
      if (!n.isHatched(k)) continue;
      final (a, b) = l.segment(k);
      // Chừa chỗ cho ngoặc ở hai đầu đoạn.
      double room(int i) => n.marks[i].isEmpty ? fs * 0.3 : fs * 0.6;
      final from = a + (k == 0 ? 0 : room(k - 1));
      final to = b - (k == n.points ? 0 : room(k));
      for (var s = from; s + h * 0.6 <= to; s += gap) {
        canvas.drawLine(Offset(s, y), Offset(s + h * 0.6, y - h), hatch);
      }
    }

    canvas.drawLine(Offset(l.x0, y), Offset(l.x1, y), line);
    _arrowHead(canvas, Offset(l.x0, y), Offset(l.x1, y), fs * 0.7, line);

    for (var i = 0; i < n.points; i++) {
      final x = l.px(i);
      final m = n.marks[i];
      if (m.isEmpty) {
        canvas.drawLine(Offset(x, y - fs * 0.3), Offset(x, y + fs * 0.3), line);
      } else {
        AlgebraRenderer.text(canvas, m,
            Box.centered(x, y - fs * 0.05, fs * 1.6, fs * 2), fs * 1.6, c.ink,
            bold: true);
      }
      if (i == hiddenSlot) continue;
      final b = l.labelBox(i);
      if (n.labels[i].isEmpty) {
        final w = math.min(b.w * 0.5, fs * 1.8);
        canvas.drawLine(Offset(b.cx - w / 2, b.cy + fs * 0.45),
            Offset(b.cx + w / 2, b.cy + fs * 0.45), _stroke(c.muted, 1));
      } else {
        AlgebraRenderer.text(canvas, n.labels[i], b, fs, c.ink);
      }
    }
  }
}
