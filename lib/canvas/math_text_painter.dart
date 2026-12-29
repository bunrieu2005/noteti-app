import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../algebra/math_markup.dart';

/// Dàn & vẽ công thức dạng chữ (`math_markup.dart`): phân số, mũ / chỉ số,
/// căn, gạch trên. Kết quả dàn trang được cache theo (chuỗi, cỡ, màu).
abstract final class MathText {
  static final LinkedHashMap<(String, double, int), _MBox> _cache =
      LinkedHashMap();
  static const int _cacheLimit = 300;

  static _MBox _layout(String source, double fontSize, Color color) {
    final key = (source, fontSize, color.toARGB32());
    final hit = _cache.remove(key);
    if (hit != null) return _cache[key] = hit;
    final box = _build(parseMath(source), fontSize, color, 0);
    if (_cache.length >= _cacheLimit) _cache.remove(_cache.keys.first);
    return _cache[key] = box;
  }

  /// Kích thước công thức ở cỡ chữ [fontSize].
  static Size measure(String source, double fontSize) {
    final b = _layout(source, fontSize, const Color(0xFF000000));
    return Size(b.width, b.ascent + b.descent);
  }

  /// Vẽ công thức, góc trên-trái tại [topLeft].
  static void paint(Canvas canvas, String source, Offset topLeft,
      double fontSize, Color color) {
    final b = _layout(source, fontSize, color);
    b.paint(canvas, topLeft + Offset(0, b.ascent));
  }

  static _MBox _build(MathNode n, double fs, Color color, int depth) {
    switch (n) {
      case MText(:final text, :final italic):
        return _TextBox(text, fs, color, italic);
      case MRow(:final children):
        return _RowBox([for (final c in children) _build(c, fs, color, depth)]);
      case MFrac(:final num, :final den):
        final k = depth == 0 ? 0.88 : 0.75;
        return _FracBox(_build(num, fs * k, color, depth + 1),
            _build(den, fs * k, color, depth + 1), fs, color);
      case MSqrt(:final body):
        return _SqrtBox(_build(body, fs, color, depth), fs, color);
      case MOverline(:final body):
        return _OverBox(_build(body, fs, color, depth), fs, color);
      case MScript(:final base, :final sup, :final sub):
        final small = fs * 0.68;
        return _ScriptBox(
          _build(base, fs, color, depth),
          sup == null ? null : _build(sup, small, color, depth + 1),
          sub == null ? null : _build(sub, small, color, depth + 1),
          fs,
        );
    }
  }
}

/// Hộp dàn trang: [ascent] trên đường chân chữ, [descent] dưới.
abstract class _MBox {
  double get width;
  double get ascent;
  double get descent;

  /// Vẽ với đường chân chữ bắt đầu tại [baseline].
  void paint(Canvas canvas, Offset baseline);
}

class _TextBox extends _MBox {
  _TextBox(String text, double fs, Color color, bool italic) {
    _tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fs,
          color: color,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          height: 1.15,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _base = _tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    // Chữ nghiêng: chừa thêm chút bên phải cho khỏi dính.
    _extra = italic ? fs * 0.06 : 0;
  }

  late final TextPainter _tp;
  late final double _base;
  late final double _extra;

  @override
  double get width => _tp.width + _extra;
  @override
  double get ascent => _base;
  @override
  double get descent => _tp.height - _base;

  @override
  void paint(Canvas canvas, Offset baseline) =>
      _tp.paint(canvas, baseline - Offset(0, _base));
}

class _RowBox extends _MBox {
  _RowBox(this.children);
  final List<_MBox> children;

  @override
  double get width => children.fold(0.0, (s, c) => s + c.width);
  @override
  double get ascent => children.fold(0.0, (s, c) => math.max(s, c.ascent));
  @override
  double get descent => children.fold(0.0, (s, c) => math.max(s, c.descent));

  @override
  void paint(Canvas canvas, Offset baseline) {
    var x = baseline.dx;
    for (final c in children) {
      c.paint(canvas, Offset(x, baseline.dy));
      x += c.width;
    }
  }
}

class _FracBox extends _MBox {
  _FracBox(this.num, this.den, this.fs, this.color);
  final _MBox num;
  final _MBox den;
  final double fs;
  final Color color;

  double get _axis => fs * 0.3; // trục toán học trên chân chữ
  double get _gap => fs * 0.12;
  double get _pad => fs * 0.15;

  @override
  double get width => math.max(num.width, den.width) + 2 * _pad;
  @override
  double get ascent => _axis + _gap + num.ascent + num.descent;
  @override
  double get descent => den.ascent + den.descent + _gap - _axis;

  @override
  void paint(Canvas canvas, Offset baseline) {
    final w = width;
    final barY = baseline.dy - _axis;
    num.paint(canvas,
        Offset(baseline.dx + (w - num.width) / 2, barY - _gap - num.descent));
    den.paint(canvas,
        Offset(baseline.dx + (w - den.width) / 2, barY + _gap + den.ascent));
    canvas.drawLine(
      Offset(baseline.dx + _pad * 0.4, barY),
      Offset(baseline.dx + w - _pad * 0.4, barY),
      Paint()
        ..color = color
        ..strokeWidth = math.max(1, fs * 0.06),
    );
  }
}

class _SqrtBox extends _MBox {
  _SqrtBox(this.body, this.fs, this.color);
  final _MBox body;
  final double fs;
  final Color color;

  double get _sign => fs * 0.55;
  double get _gap => fs * 0.12;

  @override
  double get width => body.width + _sign + fs * 0.1;
  @override
  double get ascent => body.ascent + _gap + fs * 0.06;
  @override
  double get descent => body.descent;

  @override
  void paint(Canvas canvas, Offset baseline) {
    final top = baseline.dy - ascent + fs * 0.03;
    final bottom = baseline.dy + descent;
    final x = baseline.dx;
    final path = Path()
      ..moveTo(x, bottom - (bottom - top) * 0.45)
      ..lineTo(x + _sign * 0.3, bottom - (bottom - top) * 0.55)
      ..lineTo(x + _sign * 0.6, bottom)
      ..lineTo(x + _sign, top)
      ..lineTo(x + width, top);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, fs * 0.06)
        ..strokeJoin = StrokeJoin.round,
    );
    body.paint(canvas, Offset(x + _sign, baseline.dy));
  }
}

class _OverBox extends _MBox {
  _OverBox(this.body, this.fs, this.color);
  final _MBox body;
  final double fs;
  final Color color;

  @override
  double get width => body.width;
  @override
  double get ascent => body.ascent + fs * 0.12;
  @override
  double get descent => body.descent;

  @override
  void paint(Canvas canvas, Offset baseline) {
    body.paint(canvas, baseline);
    final y = baseline.dy - body.ascent + fs * 0.12;
    canvas.drawLine(
      Offset(baseline.dx + fs * 0.08, y),
      Offset(baseline.dx + width - fs * 0.02, y),
      Paint()
        ..color = color
        ..strokeWidth = math.max(1, fs * 0.06),
    );
  }
}

class _ScriptBox extends _MBox {
  _ScriptBox(this.base, this.sup, this.sub, this.fs);
  final _MBox base;
  final _MBox? sup;
  final _MBox? sub;
  final double fs;

  double get _supShift => fs * 0.42;
  double get _subShift => fs * 0.22;

  @override
  double get width =>
      base.width + math.max(sup?.width ?? 0, sub?.width ?? 0) + fs * 0.04;

  @override
  double get ascent =>
      math.max(base.ascent, sup == null ? 0 : _supShift + sup!.ascent);

  @override
  double get descent =>
      math.max(base.descent, sub == null ? 0 : _subShift + sub!.descent);

  @override
  void paint(Canvas canvas, Offset baseline) {
    base.paint(canvas, baseline);
    final x = baseline.dx + base.width + fs * 0.02;
    sup?.paint(canvas, Offset(x, baseline.dy - _supShift));
    sub?.paint(canvas, Offset(x, baseline.dy + _subShift));
  }
}
