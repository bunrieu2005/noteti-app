import 'dart:math' as math;

import 'rational.dart';

/// Một nghiệm thực: giá trị gần đúng, dạng hiển thị (chính xác nếu được) và
/// bội (2 = nghiệm kép).
class Root {
  const Root(this.value, this.text, {this.exact, this.multiplicity = 1});

  final double value;

  /// '3/2', '(1 + √5)/2', '≈ 1,3247'.
  final String text;

  /// Nghiệm hữu tỉ chính xác (nếu có).
  final Rational? exact;
  final int multiplicity;

  Root withMultiplicity(int m) =>
      Root(value, text, exact: exact, multiplicity: m);
}

/// Kết quả phương trình: [roots] tăng dần; [allReal] = vô số nghiệm (0 = 0).
class EquationResult {
  const EquationResult(this.roots, {this.delta, this.allReal = false});

  final List<Root> roots;

  /// Biệt thức Δ (phương trình bậc 2).
  final Rational? delta;
  final bool allReal;

  bool get noSolution => roots.isEmpty && !allReal;
}

String _r(Rational r) => r.toString().replaceAll('-', '−');

// ----------------------------------------------------------- Bậc nhất / 2

/// ax + b = 0.
EquationResult solveLinear(Rational a, Rational b) {
  if (a.isZero) {
    return EquationResult(const [], allReal: b.isZero);
  }
  final x = -b / a;
  return EquationResult([Root(x.toDouble(), _r(x), exact: x)]);
}

/// ax² + bx + c = 0 (a = 0 → bậc nhất). Nghiệm vô tỉ viết dạng
/// (−b ± k√m)/d đã rút gọn.
EquationResult solveQuadratic(Rational a, Rational b, Rational c) {
  if (a.isZero) return solveLinear(b, c);
  final delta = b * b - Rational.of(4) * a * c;
  // Quy về hệ số nguyên A, B, C để rút gọn căn.
  final l = _lcm(_lcm(a.denominator, b.denominator), c.denominator);
  final lr = Rational(l);
  final ai = (a * lr).numerator,
      bi = (b * lr).numerator,
      ci = (c * lr).numerator;
  final d = bi * bi - BigInt.from(4) * ai * ci;
  if (d.isNegative) return EquationResult(const [], delta: delta);
  if (d == BigInt.zero) {
    final x = Rational(-bi, BigInt.two * ai);
    return EquationResult(
        [Root(x.toDouble(), _r(x), exact: x, multiplicity: 2)],
        delta: delta);
  }
  final (k, m) = _splitSquare(d);
  final roots = <Root>[];
  if (m == BigInt.one) {
    for (final s in [-1, 1]) {
      final x = Rational(-bi + BigInt.from(s) * k, BigInt.two * ai);
      roots.add(Root(x.toDouble(), _r(x), exact: x));
    }
  } else {
    final sq = math.sqrt(m.toDouble()) * k.toDouble();
    for (final s in [-1, 1]) {
      final v = (-bi.toDouble() + s * sq) / (2 * ai.toDouble());
      roots.add(Root(v, _surd(-bi, BigInt.from(s) * k, m, BigInt.two * ai)));
    }
  }
  roots.sort((p, q) => p.value.compareTo(q.value));
  return EquationResult(roots, delta: delta);
}

/// (p + k√m) / q rút gọn → chuỗi, ví dụ '(1 + √5)/2', '−2√3', '√2/2'.
String _surd(BigInt p, BigInt k, BigInt m, BigInt q) {
  if (q.isNegative) {
    p = -p;
    k = -k;
    q = -q;
  }
  var g = k.abs().gcd(q);
  if (p != BigInt.zero) g = g.gcd(p.abs());
  p ~/= g;
  k ~/= g;
  q ~/= g;
  final kAbs = k.abs();
  final root = '${kAbs == BigInt.one ? '' : kAbs}√$m';
  final String num;
  if (p == BigInt.zero) {
    num = '${k.isNegative ? '−' : ''}$root';
  } else {
    num = '${_r(Rational(p))} ${k.isNegative ? '−' : '+'} $root';
  }
  if (q == BigInt.one) return num;
  return p == BigInt.zero ? '$num/$q' : '($num)/$q';
}

/// n = k²·m với m không chứa thừa số chính phương.
(BigInt, BigInt) _splitSquare(BigInt n) {
  var k = BigInt.one, m = n;
  // Đủ cho hệ số đề thi; số rất lớn bỏ qua rút gọn.
  if (n.bitLength > 60) return (k, m);
  for (var i = BigInt.two; i * i <= m; i += BigInt.one) {
    final sq = i * i;
    while (m % sq == BigInt.zero) {
      m ~/= sq;
      k *= i;
    }
  }
  return (k, m);
}

BigInt _lcm(BigInt a, BigInt b) => a ~/ a.gcd(b) * b;

// -------------------------------------------------------------- Bậc 3

/// ax³ + bx² + cx + d = 0 (a = 0 → bậc 2). Có nghiệm hữu tỉ → tách ra và
/// giải chính xác phần bậc 2 còn lại; không thì giải số (Cardano /
/// lượng giác).
EquationResult solveCubic(Rational a, Rational b, Rational c, Rational d) {
  if (a.isZero) return solveQuadratic(b, c, d);
  final r = _rationalRoot([a, b, c, d]);
  if (r != null) {
    // Chia Horner: ax³+bx²+cx+d = (x − r)(a x² + b' x + c').
    final b2 = b + a * r;
    final c2 = c + b2 * r;
    final rest = solveQuadratic(a, b2, c2);
    final roots = <Root>[];
    var mult = 1;
    for (final q in rest.roots) {
      if (q.exact != null && q.exact == r) {
        mult += q.multiplicity;
      } else {
        roots.add(q);
      }
    }
    roots.add(Root(r.toDouble(), _r(r), exact: r, multiplicity: mult));
    roots.sort((p, q) => p.value.compareTo(q.value));
    return EquationResult(roots);
  }
  final values =
      _cubicNumeric(a.toDouble(), b.toDouble(), c.toDouble(), d.toDouble());
  return EquationResult([
    for (final v in values) Root(v, '≈ ${formatNumber(v)}'),
  ]);
}

/// Nghiệm hữu tỉ p/q (p | hệ số tự do, q | hệ số cao nhất) nếu có.
Rational? _rationalRoot(List<Rational> coef) {
  var l = BigInt.one;
  for (final c in coef) {
    l = _lcm(l, c.denominator);
  }
  final ints = [for (final c in coef) (c * Rational(l)).numerator];
  if (ints.last == BigInt.zero) return Rational.zero;
  final ps = _divisors(ints.last.abs());
  final qs = _divisors(ints.first.abs());
  if (ps == null || qs == null) return null;
  Rational eval(Rational x) {
    var acc = Rational.zero;
    for (final c in coef) {
      acc = acc * x + c;
    }
    return acc;
  }

  for (final p in ps) {
    for (final q in qs) {
      for (final s in [BigInt.one, -BigInt.one]) {
        final x = Rational(s * p, q);
        if (eval(x).isZero) return x;
      }
    }
  }
  return null;
}

/// Ước dương của n (n ≤ 10¹²; lớn hơn → null).
List<BigInt>? _divisors(BigInt n) {
  if (n.bitLength > 40) return null;
  final v = n.toInt();
  final out = <BigInt>[];
  for (var i = 1; i * i <= v; i++) {
    if (v % i == 0) {
      out.add(BigInt.from(i));
      if (i != v ~/ i) out.add(BigInt.from(v ~/ i));
    }
  }
  return out;
}

List<double> _cubicNumeric(double a, double b, double c, double d) {
  final p = (3 * a * c - b * b) / (3 * a * a);
  final q = (2 * b * b * b - 9 * a * b * c + 27 * a * a * d) / (27 * a * a * a);
  final shift = -b / (3 * a);
  final disc = q * q / 4 + p * p * p / 27;
  double cbrt(double v) =>
      v < 0 ? -math.pow(-v, 1 / 3).toDouble() : math.pow(v, 1 / 3).toDouble();
  final List<double> ts;
  if (disc > 1e-12) {
    final s = math.sqrt(disc);
    ts = [cbrt(-q / 2 + s) + cbrt(-q / 2 - s)];
  } else if (disc.abs() <= 1e-12) {
    ts = p.abs() < 1e-12 ? [0.0] : [3 * q / p, -3 * q / (2 * p)];
  } else {
    final r = 2 * math.sqrt(-p / 3);
    final phi = math.acos((3 * q / (2 * p) * math.sqrt(-3 / p)).clamp(-1, 1));
    ts = [
      for (var k = 0; k < 3; k++) r * math.cos(phi / 3 - 2 * math.pi * k / 3)
    ];
  }
  // Đánh bóng bằng Newton.
  final xs = <double>[];
  for (final t in ts) {
    var x = t + shift;
    for (var i = 0; i < 6; i++) {
      final f = ((a * x + b) * x + c) * x + d;
      final df = (3 * a * x + 2 * b) * x + c;
      if (df.abs() < 1e-14) break;
      x -= f / df;
    }
    if (!xs.any((y) => (y - x).abs() < 1e-9)) xs.add(x);
  }
  xs.sort();
  return xs;
}

// ------------------------------------------------------- Hệ 2 ẩn bậc nhất

enum SystemKind { unique, none, infinite }

class LinearSystemResult {
  const LinearSystemResult(this.kind,
      {this.x, this.y, this.d, this.dx, this.dy});
  final SystemKind kind;
  final Rational? x;
  final Rational? y;

  /// Định thức D, Dx, Dy (quy tắc Crame).
  final Rational? d;
  final Rational? dx;
  final Rational? dy;
}

/// a1·x + b1·y = c1; a2·x + b2·y = c2.
LinearSystemResult solveLinearSystem(Rational a1, Rational b1, Rational c1,
    Rational a2, Rational b2, Rational c2) {
  final d = a1 * b2 - a2 * b1;
  final dx = c1 * b2 - c2 * b1;
  final dy = a1 * c2 - a2 * c1;
  if (!d.isZero) {
    return LinearSystemResult(SystemKind.unique,
        x: dx / d, y: dy / d, d: d, dx: dx, dy: dy);
  }
  bool contradictory(Rational a, Rational b, Rational c) =>
      a.isZero && b.isZero && !c.isZero;
  final none = !dx.isZero ||
      !dy.isZero ||
      contradictory(a1, b1, c1) ||
      contradictory(a2, b2, c2);
  return LinearSystemResult(none ? SystemKind.none : SystemKind.infinite,
      d: d, dx: dx, dy: dy);
}

// -------------------------------------------------------------- Cấp số

/// Giới hạn chỉ số n để lũy thừa không quá lớn.
const int maxSequenceIndex = 10000;

/// Cấp số cộng u₁, công sai d.
class ArithmeticSequence {
  const ArithmeticSequence(this.u1, this.d);
  final Rational u1;
  final Rational d;

  Rational term(int n) => u1 + Rational.of(n - 1) * d;

  /// S_n = n(2u₁ + (n − 1)d)/2.
  Rational sum(int n) =>
      Rational.of(n) *
      (Rational.of(2) * u1 + Rational.of(n - 1) * d) /
      Rational.of(2);
}

/// Cấp số nhân u₁, công bội q.
class GeometricSequence {
  const GeometricSequence(this.u1, this.q);
  final Rational u1;
  final Rational q;

  Rational term(int n) => u1 * q.pow(n - 1);

  /// S_n = u₁(1 − qⁿ)/(1 − q); q = 1 → n·u₁.
  Rational sum(int n) => q == Rational.one
      ? Rational.of(n) * u1
      : u1 * (Rational.one - q.pow(n)) / (Rational.one - q);

  /// Tổng vô hạn khi |q| < 1, ngược lại null.
  Rational? get infiniteSum =>
      q.abs() < Rational.one ? u1 / (Rational.one - q) : null;
}
