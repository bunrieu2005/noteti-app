/// Số hữu tỉ chính xác (tử / mẫu [BigInt], mẫu > 0, tối giản).
///
/// Dùng cho xác suất trên sơ đồ cây, bảng chéo, máy giải phương trình — để
/// 3/10 · 2/7 ra đúng 3/35 thay vì 0.08571428…
class Rational implements Comparable<Rational> {
  factory Rational(BigInt numerator, [BigInt? denominator]) {
    var n = numerator;
    var d = denominator ?? BigInt.one;
    if (d == BigInt.zero) throw ArgumentError('Mẫu số bằng 0');
    if (d.isNegative) {
      n = -n;
      d = -d;
    }
    final g = n.gcd(d);
    if (g > BigInt.one) {
      n ~/= g;
      d ~/= g;
    }
    return Rational._(n, d);
  }

  const Rational._(this.numerator, this.denominator);

  factory Rational.of(int numerator, [int denominator = 1]) =>
      Rational(BigInt.from(numerator), BigInt.from(denominator));

  static final Rational zero = Rational._(BigInt.zero, BigInt.one);
  static final Rational one = Rational._(BigInt.one, BigInt.one);

  final BigInt numerator;
  final BigInt denominator;

  /// Đọc '3/10', '0.3', '0,3' (dấu phẩy thập phân), '30%', '-1/2', '2',
  /// '1.5/3'. Sai cú pháp → null.
  static Rational? tryParse(String source) {
    var s = source
        .trim()
        .replaceAll(' ', '')
        .replaceAll('\u2212', '-') // dấu trừ unicode
        .replaceAll(',', '.');
    if (s.isEmpty) return null;
    var percent = false;
    if (s.endsWith('%')) {
      percent = true;
      s = s.substring(0, s.length - 1);
    }
    final Rational? value;
    final slash = s.indexOf('/');
    if (slash >= 0) {
      final a = _decimal(s.substring(0, slash));
      final b = _decimal(s.substring(slash + 1));
      value = a == null || b == null || b.isZero ? null : a / b;
    } else {
      value = _decimal(s);
    }
    if (value == null) return null;
    return percent ? value / Rational.of(100) : value;
  }

  static final RegExp _decimalPattern = RegExp(r'^([+-]?)(\d*)(?:\.(\d*))?$');

  static Rational? _decimal(String s) {
    final m = _decimalPattern.firstMatch(s);
    if (m == null) return null;
    final whole = m.group(2)!;
    final frac = m.group(3) ?? '';
    if (whole.isEmpty && frac.isEmpty) return null;
    final digits = BigInt.parse('${whole.isEmpty ? '0' : whole}$frac');
    final r = Rational(digits, BigInt.from(10).pow(frac.length));
    return m.group(1) == '-' ? -r : r;
  }

  /// Gần đúng [value] bằng phân số mẫu ≤ [maxDenominator] (liên phân số).
  factory Rational.fromDouble(double value, {int maxDenominator = 1000000}) {
    if (!value.isFinite) throw ArgumentError('Không hữu hạn: $value');
    final sign = value < 0 ? -1 : 1;
    var x = value.abs();
    var h0 = BigInt.zero, h1 = BigInt.one;
    var k0 = BigInt.one, k1 = BigInt.zero;
    final limit = BigInt.from(maxDenominator);
    for (var i = 0; i < 64; i++) {
      final a = BigInt.from(x.floor());
      final h2 = a * h1 + h0;
      final k2 = a * k1 + k0;
      if (k2 > limit) break;
      h0 = h1;
      h1 = h2;
      k0 = k1;
      k1 = k2;
      final f = x - x.floor();
      if (f < 1e-12) break;
      x = 1 / f;
    }
    if (k1 == BigInt.zero) return Rational.zero;
    return Rational(BigInt.from(sign) * h1, k1);
  }

  bool get isZero => numerator == BigInt.zero;
  bool get isInteger => denominator == BigInt.one;
  bool get isNegative => numerator.isNegative;

  /// Nằm trong [0; 1] (xác suất hợp lệ).
  bool get isProbability => !isNegative && numerator <= denominator;

  Rational operator +(Rational o) => Rational(
      numerator * o.denominator + o.numerator * denominator,
      denominator * o.denominator);
  Rational operator -(Rational o) => Rational(
      numerator * o.denominator - o.numerator * denominator,
      denominator * o.denominator);
  Rational operator *(Rational o) =>
      Rational(numerator * o.numerator, denominator * o.denominator);
  Rational operator /(Rational o) =>
      Rational(numerator * o.denominator, denominator * o.numerator);
  Rational operator -() => Rational._(-numerator, denominator);

  Rational abs() => isNegative ? -this : this;

  /// Lũy thừa số nguyên (âm được nếu khác 0).
  Rational pow(int n) {
    if (n >= 0) return Rational(numerator.pow(n), denominator.pow(n));
    return Rational(denominator.pow(-n), numerator.pow(-n));
  }

  double toDouble() {
    // Chia BigInt trực tiếp có thể tràn double → co tử/mẫu trước.
    final n = numerator.toDouble(), d = denominator.toDouble();
    if (n.isFinite && d.isFinite) return n / d;
    final shift = (denominator.bitLength - 900).clamp(0, 1 << 20);
    return (numerator >> shift).toDouble() / (denominator >> shift).toDouble();
  }

  /// 'a/b' hoặc 'a'.
  @override
  String toString() => isInteger ? '$numerator' : '$numerator/$denominator';

  /// Thập phân tối đa [digits] chữ số sau dấu phẩy, bỏ số 0 thừa; dùng dấu
  /// phẩy kiểu Việt Nam khi [comma].
  String toDecimalString({int digits = 4, bool comma = true}) {
    final s = _trimZeros(toDouble().toStringAsFixed(digits));
    return comma ? s.replaceAll('.', ',') : s;
  }

  /// Phần trăm, ví dụ 3/8 → '37,5%'.
  String toPercentString({int digits = 2}) =>
      '${(this * Rational.of(100)).toDecimalString(digits: digits)}%';

  @override
  int compareTo(Rational o) =>
      (numerator * o.denominator).compareTo(o.numerator * denominator);

  bool operator <(Rational o) => compareTo(o) < 0;
  bool operator >(Rational o) => compareTo(o) > 0;

  @override
  bool operator ==(Object other) =>
      other is Rational &&
      other.numerator == numerator &&
      other.denominator == denominator;

  @override
  int get hashCode => Object.hash(numerator, denominator);
}

String _trimZeros(String s) {
  if (!s.contains('.')) return s == '-0' ? '0' : s;
  var r = s.replaceFirst(RegExp(r'0+$'), '');
  if (r.endsWith('.')) r = r.substring(0, r.length - 1);
  return r == '-0' ? '0' : r;
}

/// Số thực gọn: bỏ số 0 thừa, tối đa [digits] chữ số thập phân, dấu phẩy
/// thập phân kiểu Việt Nam (khi [comma]).
String formatNumber(double v, {int digits = 4, bool comma = true}) {
  if (v.isNaN) return '?';
  if (v.isInfinite) return v > 0 ? '+∞' : '−∞';
  if (v.abs() >= 1e12 || (v != 0 && v.abs() < 1e-6)) {
    final s = v.toStringAsExponential(3);
    return comma ? s.replaceAll('.', ',') : s;
  }
  final s = _trimZeros(v.toStringAsFixed(digits));
  return comma ? s.replaceAll('.', ',') : s;
}

/// Cách hiển thị kết quả theo kiểu số người dùng đã gõ.
enum NumberStyle { fraction, decimal, percent }

/// Kiểu hiển thị suy ra từ các ô nhập: có '%' → phần trăm; có dấu thập
/// phân → thập phân; còn lại → phân số.
NumberStyle styleOf(Iterable<String> inputs) {
  var decimal = false;
  for (final s in inputs) {
    if (s.contains('%')) return NumberStyle.percent;
    if (s.contains('.') || s.contains(',')) decimal = true;
  }
  return decimal ? NumberStyle.decimal : NumberStyle.fraction;
}

/// [r] theo [style] (dấu trừ kiểu toán '−').
String formatRational(Rational r, NumberStyle style, {int digits = 4}) {
  final s = switch (style) {
    NumberStyle.fraction => r.toString(),
    NumberStyle.decimal => r.toDecimalString(digits: digits),
    NumberStyle.percent => r.toPercentString(),
  };
  return s.replaceAll('-', '−');
}
