import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../geometry/math_stamps/catalog.dart';
import '../geometry/math_stamps/figure.dart';
import '../models/math_stamp.dart';

/// Hình học của một mẫu đã ánh xạ vào khung cỡ cụ thể (gốc tại góc trên-trái
/// khung), gom theo lớp + kiểu nét.
class _StampGeometry {
  _StampGeometry(this.strokes, this.fills);

  final Map<(StampLayer, StrokeKind), Path> strokes;
  final Map<StampLayer, Path> fills;
}

/// Chỗ đặt nhãn của một mẫu theo tọa độ thiết kế (tính 1 lần cho mỗi mẫu).
class _LabelDesign {
  _LabelDesign(this.anchors, this.centers);

  final List<Vec> anchors;
  final List<Vec> centers;
}

/// Phép ánh xạ tọa độ thiết kế → khung thật: x × [sx], y × [sy] (gốc tại góc
/// trên-trái khung). [k] = min(sx, sy) là hệ số co ĐỀU cho những thứ không
/// được méo: cỡ chữ nhãn, đầu mũi tên, chấm tròn, gạch nét đứt.
class _Mapping {
  _Mapping(this.sx, this.sy) : k = math.min(sx, sy);

  final double sx;
  final double sy;
  final double k;

  Offset map(Vec v) => Offset(v.x * sx, v.y * sy);
}

/// Vẽ mẫu hình học ([MathStampElement]) và ảnh thu nhỏ trong thư viện.
///
/// Khung có thể kéo lệch tỉ lệ (rộng / dài độc lập) mà KHÔNG méo nét hay chữ:
/// không dùng `canvas.scale(sx, sy)`, mà ánh xạ từng tọa độ thiết kế sang
/// khung thật rồi vẽ với độ dày nét cố định; nhãn được layout bằng
/// [TextPainter] ở cỡ chữ thật và đặt theo đỉnh đã ánh xạ.
///
/// Hình học / nhãn đã dựng được cache theo (mẫu, cỡ khung) và (mẫu, cỡ chữ,
/// màu) — cuộn trang / vẽ lại không dựng lại.
abstract final class StampRenderer {
  /// Nét đứt: độ dài gạch / khe (đơn vị thiết kế, co theo hệ số đều).
  static const double dash = 6;
  static const double gap = 4.5;

  /// Độ dày đường phụ so với nét chính.
  static const double constructionWidth = 0.72;

  /// Giới hạn số bộ hình học / nhãn giữ trong cache (kéo đổi cỡ tạo nhiều
  /// cỡ trung gian; vượt thì bỏ hết, dựng lại khi cần).
  static const int _maxCached = 96;

  static final Map<(String, double, double, bool), _StampGeometry> _geometry =
      <(String, double, double, bool), _StampGeometry>{};
  static final Map<String, _LabelDesign> _labelDesigns =
      <String, _LabelDesign>{};
  static final Map<(String, double, int), List<TextPainter>> _labels =
      <(String, double, int), List<TextPainter>>{};

  static void paint(Canvas canvas, MathStampElement e, Color color) {
    final dst = Rect.fromLTWH(e.x, e.y, e.width, e.height);
    final def = StampCatalog.byId(e.stampId);
    if (def == null) {
      // Mẫu không có trong phiên bản này: khung chờ thay vì mất phần tử.
      canvas.drawRect(
        dst,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = e.strokeWidth
          ..color = color.withValues(alpha: color.a * 0.4),
      );
      return;
    }
    paintFigure(
      canvas,
      def,
      dst,
      color,
      strokeWidth: e.strokeWidth,
      labels: e.showLabels,
      construction: e.showConstruction,
      dashed: e.dashed,
    );
  }

  /// Vẽ mẫu [def] phủ đúng khung [dst] (rộng / cao độc lập).
  ///
  /// [keepAspect] = true (ảnh thu nhỏ trong thư viện): giữ tỉ lệ thiết kế,
  /// vừa khít và căn giữa trong [dst]. [strokeWidth] tính theo đơn vị của
  /// [canvas], không đổi theo cỡ khung.
  static void paintFigure(
    Canvas canvas,
    StampDef def,
    Rect dst,
    Color color, {
    required double strokeWidth,
    bool labels = true,
    bool construction = true,
    bool keepAspect = false,
    bool dashed = false,
  }) {
    final f = def.figure;
    var box = dst;
    if (keepAspect) {
      final s = math.min(dst.width / f.width, dst.height / f.height);
      box = Rect.fromCenter(
          center: dst.center, width: f.width * s, height: f.height * s);
    }
    final m = _Mapping(box.width / f.width, box.height / f.height);
    if (!(m.k > 0) || !m.sx.isFinite || !m.sy.isFinite) return;
    final g = _cached(_geometry, (def.id, _q(box.width), _q(box.height), dashed),
        () => _build(f, m, dashed: dashed));

    canvas
      ..save()
      ..translate(box.left, box.top); // chỉ dời gốc, KHÔNG co giãn

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    for (final MapEntry(key: (layer, kind), value: path) in g.strokes.entries) {
      if (layer == StampLayer.construction && !construction) continue;
      final lw = layer == StampLayer.construction ? constructionWidth : 1.0;
      stroke
        ..color = kind == StrokeKind.thin
            ? color.withValues(alpha: color.a * 0.35)
            : color
        ..strokeWidth = strokeWidth * lw * (kind == StrokeKind.thin ? 0.6 : 1)
        // Gạch đứt đầu bằng để khe hở không bị đầu tròn lấp mất.
        ..strokeCap =
            kind == StrokeKind.dashed ? StrokeCap.butt : StrokeCap.round;
      canvas.drawPath(path, stroke);
    }
    final fill = Paint()
      ..color = color
      ..isAntiAlias = true;
    for (final MapEntry(key: layer, value: path) in g.fills.entries) {
      if (layer == StampLayer.construction && !construction) continue;
      canvas.drawPath(path, fill);
    }

    if (labels && f.labels.isNotEmpty) {
      _paintLabels(canvas, def, m, color, construction: construction);
    }
    canvas.restore();
  }

  /// Làm tròn kích thước làm khóa cache (1/100 đơn vị là đủ mịn).
  static double _q(double v) => (v * 100).roundToDouble() / 100;

  static V _cached<K, V>(Map<K, V> cache, K key, V Function() build) {
    final hit = cache[key];
    if (hit != null) return hit;
    if (cache.length >= _maxCached) {
      for (final v in cache.values) {
        if (v is List<TextPainter>) {
          for (final p in v) {
            p.dispose();
          }
        }
      }
      cache.clear();
    }
    return cache[key] = build();
  }

  // ------------------------------------------------------------- Dựng

  /// [dashed]: nét chính liền của hình đổi thành nét đứt (cả hình vẽ
  /// "khuất").
  static _StampGeometry _build(StampFigure f, _Mapping m,
      {bool dashed = false}) {
    final strokes = <(StampLayer, StrokeKind), Path>{};
    for (final p in f.paths) {
      final path = _pathOf(p, m);
      final kind = dashed &&
              p.layer == StampLayer.main &&
              p.kind == StrokeKind.solid
          ? StrokeKind.dashed
          : p.kind;
      final target = strokes[(p.layer, kind)] ??= Path();
      // Nét đứt cắt gạch SAU khi ánh xạ → gạch dài đều theo mọi hướng.
      target.addPath(
          kind == StrokeKind.dashed ? _dashed(path, m.k) : path, Offset.zero);
    }
    final fills = <StampLayer, Path>{};
    for (final fl in f.fills) {
      final path = fills[fl.layer] ??= Path();
      path.addPolygon(_polygonOf(fl.polygon, m), true);
    }
    for (final d in f.dots) {
      final path = fills[d.layer] ??= Path();
      // Chấm luôn tròn (không thành elip khi kéo lệch).
      path.addOval(
          Rect.fromCircle(center: m.map(d.center), radius: d.radius * m.k));
    }
    return _StampGeometry(strokes, fills);
  }

  static Path _pathOf(FigPath p, _Mapping m) {
    switch (p) {
      case FigPolyline(:final points, :final closed):
        final first = m.map(points.first);
        final path = Path()..moveTo(first.dx, first.dy);
        for (final v in points.skip(1)) {
          final o = m.map(v);
          path.lineTo(o.dx, o.dy);
        }
        if (closed) path.close();
        return path;
      case FigArc():
        // Tròn / elip co giãn theo khung: bán trục nhân sx, sy (góc tham số
        // của cung giữ nguyên nên cung vẫn nối đúng các đỉnh đã ánh xạ).
        final oval = Rect.fromCenter(
          center: m.map(p.center),
          width: 2 * p.rx * m.sx,
          height: 2 * p.ry * m.sy,
        );
        if (p.isFull) return Path()..addOval(oval);
        return Path()..addArc(oval, p.start, p.sweep);
    }
  }

  /// Đa giác tô: đầu mũi tên (tam giác, đỉnh nhọn đứng đầu) giữ nguyên hình
  /// dạng & cỡ (co đều [k]) và quay theo hướng trục đã ánh xạ; đa giác khác
  /// ánh xạ từng đỉnh.
  static List<Offset> _polygonOf(List<Vec> poly, _Mapping m) {
    if (poly.length != 3) return [for (final v in poly) m.map(v)];
    final tip = poly[0];
    final baseMid = poly[1].mid(poly[2]);
    final axis = baseMid - tip; // từ mũi về đáy
    final halfWidth = (poly[1] - baseMid).length;
    final side = axis.cross(poly[1] - tip) >= 0 ? 1.0 : -1.0;
    final dir = Offset(axis.x * m.sx, axis.y * m.sy);
    final len = dir.distance;
    if (len == 0) return [for (final v in poly) m.map(v)];
    final u = dir / len;
    final n = Offset(-u.dy, u.dx) * side; // vuông góc, cùng phía với poly[1]
    final t = m.map(tip);
    final base = t + u * (axis.length * m.k);
    final w = halfWidth * m.k;
    return [t, base + n * w, base - n * w];
  }

  static Path _dashed(Path source, double k) {
    final d = dash * k;
    final gp = gap * k;
    final out = Path();
    for (final metric in source.computeMetrics()) {
      for (var s = 0.0; s < metric.length; s += d + gp) {
        out.addPath(
          metric.extractPath(s, math.min(s + d, metric.length)),
          Offset.zero,
        );
      }
    }
    return out;
  }

  // ------------------------------------------------------------- Nhãn

  /// Nhãn layout ở cỡ chữ thật (chữ sắc nét, không bị kéo bẹp); tâm nhãn =
  /// đỉnh đã ánh xạ + khoảng lệch thiết kế × [k] (giữ khoảng cách tới đỉnh).
  static void _paintLabels(Canvas canvas, StampDef def, _Mapping m, Color color,
      {required bool construction}) {
    final f = def.figure;
    final design = _labelDesigns[def.id] ??= _designLabels(f);
    final painters = _cached(
      _labels,
      (def.id, (m.k * 1000).roundToDouble() / 1000, color.toARGB32()),
      () => [
        for (final l in f.labels)
          TextPainter(
            text: TextSpan(
              text: l.text,
              style: labelStyle(l, color).copyWith(fontSize: l.fontSize * m.k),
            ),
            textDirection: TextDirection.ltr,
            textScaler: TextScaler.noScaling,
          )..layout(),
      ],
    );
    for (var i = 0; i < painters.length; i++) {
      if (f.labels[i].layer == StampLayer.construction && !construction) {
        continue;
      }
      final a = design.anchors[i];
      final c = design.centers[i];
      final center = m.map(a) + Offset(c.x - a.x, c.y - a.y) * m.k;
      final p = painters[i];
      p.paint(canvas, center - Offset(p.width / 2, p.height / 2));
    }
  }

  /// Chỗ đặt nhãn theo tọa độ thiết kế (đo chữ ở cỡ thiết kế, màu bất kỳ).
  static _LabelDesign _designLabels(StampFigure f) {
    final sizes = <LabelSize>[];
    for (final l in f.labels) {
      final tp = TextPainter(
        text: TextSpan(
            text: l.text, style: labelStyle(l, const Color(0xFF000000))),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout();
      sizes.add((width: tp.width, height: tp.height));
      tp.dispose();
    }
    final topLefts = placeLabels(f, sizes);
    return _LabelDesign(
      [for (final l in f.labels) l.anchor],
      [
        for (var i = 0; i < sizes.length; i++)
          topLefts[i] + Vec(sizes[i].width / 2, sizes[i].height / 2),
      ],
    );
  }

  /// Chữ kiểu sách toán: chân phương, biến số (x, h, r...) in nghiêng.
  static TextStyle labelStyle(FigLabel l, Color color) => TextStyle(
        fontSize: l.fontSize,
        height: 1.1,
        color: color,
        fontStyle: l.italic ? FontStyle.italic : FontStyle.normal,
        fontFamily: 'Cambria',
        fontFamilyFallback: const <String>[
          'Times New Roman',
          'Noto Serif',
          'Georgia',
          'Segoe UI Symbol',
          'serif',
        ],
      );
}
