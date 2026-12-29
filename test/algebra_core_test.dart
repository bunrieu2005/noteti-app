import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/algebra/combinatorics.dart';
import 'package:noteti/algebra/expr_parser.dart';
import 'package:noteti/algebra/graph_sampler.dart';
import 'package:noteti/algebra/math_markup.dart';
import 'package:noteti/algebra/rational.dart';
import 'package:noteti/algebra/solvers.dart';

Rational _q(String s) => Rational.tryParse(s)!;

double _f(String s, double x) => parseExpr(s).eval(x);

void main() {
  group('Rational', () {
    test('đọc phân số, thập phân, phần trăm, dấu phẩy', () {
      expect(_q('3/10'), Rational.of(3, 10));
      expect(_q('0.3'), Rational.of(3, 10));
      expect(_q('0,3'), Rational.of(3, 10));
      expect(_q('30%'), Rational.of(3, 10));
      expect(_q(' -1/2 '), Rational.of(-1, 2));
      expect(_q('6/4'), Rational.of(3, 2));
      for (final bad in ['', 'a', '1/0', '1//2', '.', '%']) {
        expect(Rational.tryParse(bad), isNull, reason: bad);
      }
    });

    test('phép tính chính xác, bù, hiển thị', () {
      expect(_q('3/10') * _q('2/7'), Rational.of(3, 35));
      expect(Rational.one - _q('0.35'), Rational.of(13, 20));
      expect(Rational.of(3, 8).toPercentString(), '37,5%');
      expect(Rational.of(1, 3).toDecimalString(), '0,3333');
      expect(Rational.fromDouble(0.375), Rational.of(3, 8));
      expect(_q('2/3').isProbability, isTrue);
      expect(_q('4/3').isProbability, isFalse);
    });
  });

  group('Tổ hợp', () {
    test('n!, C, A', () {
      expect(factorial(0), BigInt.one);
      expect(factorial(10), BigInt.from(3628800));
      expect(combinations(5, 2), BigInt.from(10));
      expect(combinations(52, 5), BigInt.from(2598960));
      expect(arrangements(5, 2), BigInt.from(20));
      expect(groupDigits(BigInt.from(3628800)), '3.628.800');
      expect(() => combinations(3, 5), throwsA(isA<CombinatoricsError>()));
    });
  });

  group('Parser biểu thức', () {
    test('ưu tiên phép toán, nhân ngầm, hàm, hằng', () {
      expect(_f('2x^2 - 3x + 1', 2), 3);
      expect(_f('-x^2', 3), -9);
      expect(_f('2^3^2', 0), 512);
      expect(_f('2(x+1)(x-1)', 3), 16);
      expect(_f('3sin(x)', math.pi / 2), closeTo(3, 1e-12));
      expect(_f('xsinx', math.pi / 2), closeTo(math.pi / 2, 1e-12));
      expect(_f('sin x^2', 2), closeTo(math.sin(4), 1e-12));
      expect(_f('|x - 1| + |x|', -2), 5);
      expect(_f('2|x|', -3), 6);
      expect(_f('e^x', 1), closeTo(math.e, 1e-12));
      expect(_f('ln(e) + log(100)', 0), closeTo(3, 1e-12));
      expect(_f('pi/2', 0), closeTo(math.pi / 2, 1e-12));
      expect(_f('x²+√x', 4), 18);
      expect(_f('1,5x', 2), 3);
      expect(_f('x^(1/3)', -8), closeTo(-2, 1e-12));
      expect(_f('cot(x)', math.pi / 4), closeTo(1, 1e-12));
    });

    test('ngoài miền xác định → NaN / ∞, không ném lỗi', () {
      expect(_f('sqrt(x)', -1).isNaN, isTrue);
      expect(_f('ln(x)', 0).isNaN, isTrue);
      expect(_f('1/(x-1)', 1).isInfinite, isTrue);
    });

    test('gõ dở → ExprError có vị trí', () {
      for (final bad in ['', '2x+', '(x+1', 'x)', 'y+1', '2*', 'sin', '|x']) {
        final r = tryParseExpr(bad);
        expect(r.expr, isNull, reason: bad);
        expect(r.error, isNotNull, reason: bad);
      }
      expect(evalConstant('1/3'), closeTo(1 / 3, 1e-12));
      expect(evalConstant('2x'), isNull);
    });
  });

  group('Giải phương trình', () {
    test('bậc 2: nghiệm hữu tỉ, kép, vô tỉ rút gọn, vô nghiệm', () {
      var r = solveQuadratic(_q('1'), _q('-3'), _q('2'));
      expect(r.roots.map((e) => e.text), ['1', '2']);
      r = solveQuadratic(_q('1'), _q('-2'), _q('1'));
      expect(r.roots.single.multiplicity, 2);
      r = solveQuadratic(_q('1'), _q('-1'), _q('-1'));
      expect(r.roots.map((e) => e.text), ['(1 − √5)/2', '(1 + √5)/2']);
      r = solveQuadratic(_q('2'), _q('0'), _q('-6'));
      expect(r.roots.map((e) => e.text), ['−√3', '√3']);
      r = solveQuadratic(_q('1'), _q('0'), _q('1'));
      expect(r.noSolution, isTrue);
      expect(r.delta, Rational.of(-4));
    });

    test('bậc 3: tách nghiệm hữu tỉ; giải số khi không có', () {
      var r = solveCubic(_q('1'), _q('-6'), _q('11'), _q('-6'));
      expect(r.roots.map((e) => e.text), ['1', '2', '3']);
      r = solveCubic(_q('1'), _q('-3'), _q('3'), _q('-1'));
      expect(r.roots.single.multiplicity, 3);
      r = solveCubic(_q('1'), _q('0'), _q('-1'), _q('-1'));
      expect(r.roots.single.value, closeTo(1.324718, 1e-6));
      r = solveCubic(_q('1'), _q('0'), _q('-2'), _q('0'));
      expect(r.roots.map((e) => e.text), ['−√2', '0', '√2']);
    });

    test('hệ 2 ẩn: duy nhất / vô nghiệm / vô số', () {
      var s = solveLinearSystem(
          _q('1'), _q('1'), _q('3'), _q('1'), _q('-1'), _q('1'));
      expect(s.kind, SystemKind.unique);
      expect([s.x, s.y], [Rational.of(2), Rational.of(1)]);
      s = solveLinearSystem(
          _q('1'), _q('1'), _q('1'), _q('2'), _q('2'), _q('3'));
      expect(s.kind, SystemKind.none);
      s = solveLinearSystem(
          _q('1'), _q('1'), _q('1'), _q('2'), _q('2'), _q('2'));
      expect(s.kind, SystemKind.infinite);
    });

    test('cấp số cộng / nhân', () {
      final csc = ArithmeticSequence(_q('2'), _q('3'));
      expect(csc.term(10), Rational.of(29));
      expect(csc.sum(10), Rational.of(155));
      final csn = GeometricSequence(_q('3'), _q('2'));
      expect(csn.term(5), Rational.of(48));
      expect(csn.sum(5), Rational.of(93));
      expect(GeometricSequence(_q('1'), _q('1/2')).infiniteSum, Rational.of(2));
      expect(csn.infiniteSum, isNull);
    });
  });

  group('Lấy mẫu đồ thị', () {
    test('(2x+1)/(x-1): ngắt tại x = 1, tiệm cận đứng & ngang', () {
      final f = parseExpr('(2x+1)/(x-1)');
      final c = sampleCurve(f, GraphWindow.standard);
      expect(c.segments, hasLength(2));
      expect(c.verticalAsymptotes.single, closeTo(1, 1e-6));
      // Không đoạn nào nối xuyên qua x = 1.
      for (final seg in c.segments) {
        final xs = seg.map((p) => p.x);
        expect(xs.every((x) => x < 1) || xs.every((x) => x > 1), isTrue);
      }
      final h = slantAsymptotes(f);
      expect(h.single.horizontal, isTrue);
      expect(h.single.intercept, closeTo(2, 1e-6));
    });

    test('tan x: 3 nhánh trên [−5; 5], tiệm cận ±π/2, ±3π/2', () {
      final c = sampleCurve(parseExpr('tan(x)'), GraphWindow.standard);
      expect(c.segments.length, 5);
      final xs = [...c.verticalAsymptotes]..sort();
      expect(xs, hasLength(4));
      expect(xs[1], closeTo(-math.pi / 2, 1e-6));
      expect(xs[2], closeTo(math.pi / 2, 1e-6));
    });

    test('hàm liên tục dốc không bị ngắt; √x bắt đầu sát 0', () {
      expect(sampleCurve(parseExpr('x^3'), GraphWindow.standard).segments,
          hasLength(1));
      final s = sampleCurve(parseExpr('sqrt(x)'), GraphWindow.standard);
      expect(s.segments.single.first.x, closeTo(0, 1e-6));
      expect(s.verticalAsymptotes, isEmpty);
    });

    test('tiệm cận xiên x + 1/x; diện tích giữa x² và x trên [0; 1]', () {
      final s = slantAsymptotes(parseExpr('x + 1/x')).single;
      expect(s.slope, closeTo(1, 1e-6));
      expect(s.intercept, closeTo(0, 1e-6));
      final a = areaBetween(parseExpr('x'), parseExpr('x^2'), 0, 1)!;
      expect(a.area, closeTo(1 / 6, 1e-6));
      expect(areaBetween(parseExpr('1/x'), null, -1, 1), isNull);
    });
  });

  group('Công thức dạng chữ', () {
    test('phân số, mũ, gạch trên, ký hiệu', () {
      final n = parseMath(r'P(A|B) = \frac{P(AB)}{P(B)}');
      expect(n, isA<MRow>());
      expect((n as MRow).children.whereType<MFrac>(), hasLength(1));
      final bar = parseMath(r'P(\overline{A})');
      expect((bar as MRow).children.whereType<MOverline>(), hasLength(1));
      final sup = parseMath('x^2');
      expect(sup, isA<MScript>());
      final sym = parseMath(r'\Omega');
      expect((sym as MText).text, 'Ω');
      // Ngoặc thiếu không ném lỗi.
      expect(() => parseMath(r'\frac{1}{'), returnsNormally);
    });
  });
}
