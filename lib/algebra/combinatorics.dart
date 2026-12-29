/// Tổ hợp: n!, C(n, k), A(n, k) chính xác bằng [BigInt].
library;

/// Giới hạn n để máy tính mini không treo (1000! có 2568 chữ số).
const int maxCombinatoricsN = 1000;

class CombinatoricsError implements Exception {
  const CombinatoricsError(this.message);
  final String message;
  @override
  String toString() => message;
}

void _check(int n, [int? k]) {
  if (n < 0) throw const CombinatoricsError('n phải ≥ 0');
  if (n > maxCombinatoricsN) {
    throw const CombinatoricsError('n tối đa $maxCombinatoricsN');
  }
  if (k != null && (k < 0 || k > n)) {
    throw const CombinatoricsError('Cần 0 ≤ k ≤ n');
  }
}

/// n! (n = 0..1000).
BigInt factorial(int n) {
  _check(n);
  var r = BigInt.one;
  for (var i = 2; i <= n; i++) {
    r *= BigInt.from(i);
  }
  return r;
}

/// Chỉnh hợp A(n, k) = n! / (n − k)!.
BigInt arrangements(int n, int k) {
  _check(n, k);
  var r = BigInt.one;
  for (var i = n - k + 1; i <= n; i++) {
    r *= BigInt.from(i);
  }
  return r;
}

/// Tổ hợp C(n, k) = n! / (k! (n − k)!).
BigInt combinations(int n, int k) {
  _check(n, k);
  final kk = k < n - k ? k : n - k;
  var r = BigInt.one;
  for (var i = 1; i <= kk; i++) {
    r = r * BigInt.from(n - kk + i) ~/ BigInt.from(i);
  }
  return r;
}

/// Nhóm chữ số theo hàng nghìn bằng dấu chấm (kiểu Việt Nam):
/// 3628800 → '3.628.800'. Số quá dài (> [maxDigits]) → dạng a,bcd·10^n.
String groupDigits(BigInt v, {int maxDigits = 40}) {
  final neg = v.isNegative;
  final s = v.abs().toString();
  if (s.length > maxDigits) {
    final mant = '${s[0]},${s.substring(1, 4)}';
    return '${neg ? '−' : ''}$mant·10^${s.length - 1}';
  }
  final b = StringBuffer(neg ? '−' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}
