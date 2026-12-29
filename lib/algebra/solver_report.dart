/// Lời giải ngắn (từng dòng chữ) cho bảng "Giải nhanh": phương trình bậc
/// 2 / bậc 3, hệ 2 ẩn, cấp số cộng / nhân. Dart thuần.
library;

import 'rational.dart';
import 'solvers.dart';

/// Kết quả: các dòng lời giải, hoặc [error] (ô nhập sai).
class SolverReport {
  const SolverReport(this.lines) : error = null;
  const SolverReport.error(String this.error) : lines = const [];

  final List<String> lines;
  final String? error;

  bool get ok => error == null;
  String get text => lines.join('\n');
}

enum SolverKind {
  quadratic('Bậc 2', ['a', 'b', 'c']),
  cubic('Bậc 3', ['a', 'b', 'c', 'd']),
  system('Hệ 2 ẩn', ['a₁', 'b₁', 'c₁', 'a₂', 'b₂', 'c₂']),
  arithmetic('Cấp số cộng', ['u₁', 'd', 'n']),
  geometric('Cấp số nhân', ['u₁', 'q', 'n']);

  const SolverKind(this.label, this.fields);
  final String label;
  final List<String> fields;
}

String _m(String s) => s.replaceAll('-', '−');

String _q(Rational r) => _m(r.toString());

const List<String> _subs = ['₁', '₂', '₃'];

/// Chỉ số dưới: 12 → ₁₂.
String _sub(int i) =>
    String.fromCharCodes(i.toString().codeUnits.map((c) => c - 0x30 + 0x2080));

/// Đa thức theo x: hệ số [coef] từ bậc cao xuống, vd 2x² − 3x + 1.
String polyText(List<Rational> coef, {String x = 'x'}) {
  const sup = ['', '', '²', '³'];
  final b = StringBuffer();
  final deg = coef.length - 1;
  for (var i = 0; i <= deg; i++) {
    final c = coef[i];
    if (c.isZero) continue;
    final p = deg - i;
    final abs = c.abs();
    final mono = p == 0 ? '' : '$x${sup[p]}';
    final k = abs == Rational.one && p > 0 ? '' : abs.toString();
    final term = abs.isInteger || p == 0 ? '$k$mono' : '($k)$mono';
    if (b.isEmpty) {
      b.write(c.isNegative ? '−$term' : term);
    } else {
      b.write(c.isNegative ? ' − $term' : ' + $term');
    }
  }
  return b.isEmpty ? '0' : b.toString();
}

/// Đọc các ô nhập thành số hữu tỉ ('3/10', '0,5', '-2'); lỗi → tên ô.
(List<Rational>?, String?) _parse(SolverKind k, List<String> inputs) {
  final out = <Rational>[];
  for (var i = 0; i < k.fields.length; i++) {
    final s = i < inputs.length ? inputs[i].trim() : '';
    final v = Rational.tryParse(s.replaceAll('−', '-'));
    if (v == null) {
      return (
        null,
        s.isEmpty ? 'Nhập ${k.fields[i]}' : '${k.fields[i]} không phải số'
      );
    }
    out.add(v);
  }
  return (out, null);
}

SolverReport solve(SolverKind kind, List<String> inputs) {
  final (v, err) = _parse(kind, inputs);
  if (v == null) return SolverReport.error(err!);
  return switch (kind) {
    SolverKind.quadratic => _equation(v, solveQuadratic(v[0], v[1], v[2])),
    SolverKind.cubic => _equation(v, solveCubic(v[0], v[1], v[2], v[3])),
    SolverKind.system => _system(v),
    SolverKind.arithmetic => _sequence(v, geometric: false),
    SolverKind.geometric => _sequence(v, geometric: true),
  };
}

SolverReport _equation(List<Rational> coef, EquationResult r) {
  final lines = ['${polyText(coef)} = 0'];
  final d = r.delta;
  if (d != null) {
    final sign = d.isZero ? ' = 0' : (d.isNegative ? ' < 0' : ' > 0');
    lines.add('Δ = ${_q(d)}${d.isZero ? '' : sign}');
  }
  if (r.allReal) {
    lines.add('Phương trình nghiệm đúng với mọi x ∈ ℝ');
  } else if (r.noSolution) {
    lines.add('Phương trình vô nghiệm');
  } else if (r.roots.length == 1) {
    final root = r.roots.single;
    final kind = switch (root.multiplicity) {
      2 => ' (nghiệm kép)',
      3 => ' (nghiệm bội ba)',
      _ => '',
    };
    lines.add('x = ${root.text}$kind');
  } else {
    lines.add([
      for (var i = 0; i < r.roots.length; i++)
        'x${_subs[i]} = ${r.roots[i].text}'
            '${r.roots[i].multiplicity == 2 ? ' (kép)' : ''}',
    ].join(';  '));
  }
  return SolverReport(lines);
}

SolverReport _system(List<Rational> v) {
  String eq(Rational a, Rational b, Rational c) {
    final left = polyText([a, Rational.zero], x: 'x');
    final right = polyText([b, Rational.zero], x: 'y');
    final lhs = a.isZero
        ? right
        : b.isZero
            ? left
            : '$left ${b.isNegative ? '−' : '+'} ${right.replaceFirst('−', '')}';
    return '$lhs = ${_q(c)}';
  }

  final r = solveLinearSystem(v[0], v[1], v[2], v[3], v[4], v[5]);
  final lines = [
    '{ ${eq(v[0], v[1], v[2])}',
    '{ ${eq(v[3], v[4], v[5])}',
    'D = ${_q(r.d!)};  Dx = ${_q(r.dx!)};  Dy = ${_q(r.dy!)}',
    switch (r.kind) {
      SystemKind.unique => '(x; y) = (${_q(r.x!)}; ${_q(r.y!)})',
      SystemKind.none => 'Hệ vô nghiệm',
      SystemKind.infinite => 'Hệ có vô số nghiệm',
    },
  ];
  return SolverReport(lines);
}

SolverReport _sequence(List<Rational> v, {required bool geometric}) {
  final n = v[2];
  if (!n.isInteger || n < Rational.one) {
    return const SolverReport.error('n phải là số nguyên dương');
  }
  final ni = n.numerator.toInt();
  if (ni > maxSequenceIndex) {
    return const SolverReport.error('n tối đa $maxSequenceIndex');
  }
  if (geometric) {
    final s = GeometricSequence(v[0], v[1]);
    final inf = s.infiniteSum;
    return SolverReport([
      'Cấp số nhân: u₁ = ${_q(v[0])}, q = ${_q(v[1])}',
      'u${_sub(ni)} = u₁·q^${ni - 1} = ${_big(s.term(ni))}',
      'S${_sub(ni)} = ${_big(s.sum(ni))}',
      if (inf != null) 'S = u₁/(1 − q) = ${_q(inf)}  (|q| < 1)',
    ]);
  }
  final s = ArithmeticSequence(v[0], v[1]);
  return SolverReport([
    'Cấp số cộng: u₁ = ${_q(v[0])}, d = ${_q(v[1])}',
    'u${_sub(ni)} = u₁ + ${ni - 1}d = ${_q(s.term(ni))}',
    'S${_sub(ni)} = n(u₁ + uₙ)/2 = ${_q(s.sum(ni))}',
  ]);
}

/// Số quá dài (lũy thừa lớn) → dạng thập phân khoa học.
String _big(Rational r) {
  final s = _q(r);
  if (s.length <= 40) return s;
  return '≈ ${_m(formatNumber(r.toDouble()))}';
}
