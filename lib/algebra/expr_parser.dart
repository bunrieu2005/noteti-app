import 'dart:math' as math;

/// Biểu thức một biến x: `2x^2 - 3x + 1`, `(2x+1)/(x-1)`, `3sin(x)`,
/// `sqrt(x)`, `|x - 1|`, `e^x`, `ln x`, `pi/2`…
///
/// - Phép toán: + − × ÷ ^ (lũy thừa kết hợp phải), ngoặc (), giá trị tuyệt
///   đối |…|. Nhận cả ký hiệu unicode − × · ÷ π √ ² ³.
/// - Nhân ngầm: `2x`, `2(x+1)`, `(x+1)(x-1)`, `x sin(x)`, `3sin(x)`.
/// - Hàm: sin cos tan (tg) cot (cotg) sqrt abs ln log (cơ số 10) exp; hàm
///   không ngoặc áp dụng cho thừa số ngay sau: `sin x`, `ln x^2` = ln(x²).
/// - Hằng: pi (π), e.
///
/// Ngoài tập xác định (√ số âm, ln số ≤ 0, chia 0) → NaN / ±∞, không ném lỗi.
sealed class Expr {
  const Expr();

  double eval(double x);

  /// Có chứa biến x không (biểu thức hằng → máy tính dùng như số).
  bool get hasVariable;
}

final class _Num extends Expr {
  const _Num(this.value);
  final double value;
  @override
  double eval(double x) => value;
  @override
  bool get hasVariable => false;
}

final class _Var extends Expr {
  const _Var();
  @override
  double eval(double x) => x;
  @override
  bool get hasVariable => true;
}

final class _Neg extends Expr {
  const _Neg(this.a);
  final Expr a;
  @override
  double eval(double x) => -a.eval(x);
  @override
  bool get hasVariable => a.hasVariable;
}

enum _Op { add, sub, mul, div, pow }

final class _Bin extends Expr {
  const _Bin(this.op, this.a, this.b);
  final _Op op;
  final Expr a;
  final Expr b;

  @override
  double eval(double x) {
    final u = a.eval(x), v = b.eval(x);
    return switch (op) {
      _Op.add => u + v,
      _Op.sub => u - v,
      _Op.mul => u * v,
      _Op.div => u / v,
      _Op.pow => _pow(u, v),
    };
  }

  @override
  bool get hasVariable => a.hasVariable || b.hasVariable;
}

/// Lũy thừa như sách giáo khoa: cơ số âm với số mũ là phân số mẫu lẻ
/// (x^(1/3)) vẫn có nghĩa.
double _pow(double u, double v) {
  if (u >= 0 || v == v.roundToDouble()) return math.pow(u, v).toDouble();
  for (final q in const [3, 5, 7, 9]) {
    final p = v * q;
    if ((p - p.roundToDouble()).abs() < 1e-9) {
      final r = math.pow(-u, v).toDouble();
      return p.round().isOdd ? -r : r;
    }
  }
  return double.nan;
}

enum MathFunction {
  sin,
  cos,
  tan,
  cot,
  sqrt,
  abs,
  ln,
  log,
  exp;

  double apply(double v) => switch (this) {
        MathFunction.sin => math.sin(v),
        MathFunction.cos => math.cos(v),
        MathFunction.tan => math.tan(v),
        MathFunction.cot => math.cos(v) / math.sin(v),
        MathFunction.sqrt => v < 0 ? double.nan : math.sqrt(v),
        MathFunction.abs => v.abs(),
        MathFunction.ln => v <= 0 ? double.nan : math.log(v),
        MathFunction.log => v <= 0 ? double.nan : math.log(v) / math.ln10,
        MathFunction.exp => math.exp(v),
      };
}

final class _Call extends Expr {
  const _Call(this.fn, this.a);
  final MathFunction fn;
  final Expr a;
  @override
  double eval(double x) => fn.apply(a.eval(x));
  @override
  bool get hasVariable => a.hasVariable;
}

/// Lỗi cú pháp, [position] = vị trí ký tự (0-based) trong chuỗi gốc.
class ExprError implements Exception {
  const ExprError(this.message, this.position);
  final String message;
  final int position;
  @override
  String toString() => '$message (vị trí ${position + 1})';
}

/// Phân tích [source]; lỗi cú pháp → [ExprError].
Expr parseExpr(String source) => _Parser(_tokenize(source), source).parse();

/// Như [parseExpr] nhưng trả lỗi thay vì ném (ô nhập đang gõ dở).
({Expr? expr, ExprError? error}) tryParseExpr(String source) {
  try {
    return (expr: parseExpr(source), error: null);
  } on ExprError catch (e) {
    return (expr: null, error: e);
  }
}

/// Giá trị của biểu thức hằng ('1/3', '2sqrt(2)', 'pi/6'); có x hoặc lỗi →
/// null.
double? evalConstant(String source) {
  final r = tryParseExpr(source);
  final e = r.expr;
  if (e == null || e.hasVariable) return null;
  final v = e.eval(0);
  return v.isFinite ? v : null;
}

// ------------------------------------------------------------ Tách token

enum _T { num, x, constant, fn, plus, minus, times, divide, power, lp, rp, bar }

class _Tok {
  const _Tok(this.type, this.pos, {this.value = 0, this.fn});
  final _T type;
  final int pos;
  final double value;
  final MathFunction? fn;
}

const Map<String, MathFunction> _fnNames = {
  'sqrt': MathFunction.sqrt,
  'cotg': MathFunction.cot,
  'sin': MathFunction.sin,
  'cos': MathFunction.cos,
  'tan': MathFunction.tan,
  'cot': MathFunction.cot,
  'abs': MathFunction.abs,
  'exp': MathFunction.exp,
  'log': MathFunction.log,
  'tg': MathFunction.tan,
  'ln': MathFunction.ln,
};

List<_Tok> _tokenize(String s) {
  final out = <_Tok>[];
  var i = 0;
  bool isDigit(int c) => c >= 0x30 && c <= 0x39;
  bool isLetter(int c) => (c >= 0x61 && c <= 0x7A) || (c >= 0x41 && c <= 0x5A);
  while (i < s.length) {
    final ch = s[i];
    final c = s.codeUnitAt(i);
    if (ch == ' ' || ch == '\t') {
      i++;
    } else if (isDigit(c) || ch == '.' || (ch == ',' && _commaDecimal(s, i))) {
      final start = i;
      var seenDot = false;
      while (i < s.length) {
        final d = s[i];
        if (isDigit(s.codeUnitAt(i))) {
          i++;
        } else if ((d == '.' || (d == ',' && _commaDecimal(s, i))) &&
            !seenDot) {
          seenDot = true;
          i++;
        } else {
          break;
        }
      }
      final text = s.substring(start, i).replaceAll(',', '.');
      final v = double.tryParse(text == '.' ? 'x' : text);
      if (v == null) throw ExprError('Số không hợp lệ', start);
      out.add(_Tok(_T.num, start, value: v));
    } else if (isLetter(c)) {
      // Dãy chữ: tách tham lam thành tên đã biết (xsinx → x sin x).
      final start = i;
      while (i < s.length && isLetter(s.codeUnitAt(i))) {
        i++;
      }
      final word = s.substring(start, i).toLowerCase();
      var j = 0;
      while (j < word.length) {
        final rest = word.substring(j);
        final fn = _fnNames.keys.where(rest.startsWith).firstOrNull;
        if (fn != null) {
          out.add(_Tok(_T.fn, start + j, fn: _fnNames[fn]));
          j += fn.length;
        } else if (rest.startsWith('pi')) {
          out.add(_Tok(_T.constant, start + j, value: math.pi));
          j += 2;
        } else if (rest[0] == 'x') {
          out.add(_Tok(_T.x, start + j));
          j++;
        } else if (rest[0] == 'e') {
          out.add(_Tok(_T.constant, start + j, value: math.e));
          j++;
        } else {
          throw ExprError(
              'Không hiểu "${rest[0]}" — chỉ dùng biến x', start + j);
        }
      }
    } else {
      final t = switch (ch) {
        '+' => _T.plus,
        '-' || '\u2212' => _T.minus,
        '*' || '×' || '·' || '\u22C5' => _T.times,
        '/' || '÷' || ':' => _T.divide,
        '^' => _T.power,
        '(' || '[' => _T.lp,
        ')' || ']' => _T.rp,
        '|' => _T.bar,
        _ => null,
      };
      if (t != null) {
        out.add(_Tok(t, i));
      } else if (ch == 'π') {
        out.add(_Tok(_T.constant, i, value: math.pi));
      } else if (ch == '√') {
        out.add(_Tok(_T.fn, i, fn: MathFunction.sqrt));
      } else if (ch == '²' || ch == '³') {
        out
          ..add(_Tok(_T.power, i))
          ..add(_Tok(_T.num, i, value: ch == '²' ? 2 : 3));
      } else {
        throw ExprError('Ký tự lạ "$ch"', i);
      }
      i++;
    }
  }
  return out;
}

/// Dấu phẩy là dấu thập phân khi kẹp giữa hai chữ số (1,5) — các trường hợp
/// khác (không dùng) báo lỗi.
bool _commaDecimal(String s, int i) =>
    i > 0 &&
    i + 1 < s.length &&
    RegExp(r'\d').hasMatch(s[i - 1]) &&
    RegExp(r'\d').hasMatch(s[i + 1]);

// --------------------------------------------------------------- Parser

class _Parser {
  _Parser(this.toks, this.source);

  final List<_Tok> toks;
  final String source;
  var _i = 0;

  /// Số dấu | đang mở (để | trong |…| là dấu đóng, không phải mở mới).
  var _bars = 0;

  _Tok? get _peek => _i < toks.length ? toks[_i] : null;
  int get _pos => _peek?.pos ?? source.length;

  Expr parse() {
    if (toks.isEmpty) throw const ExprError('Chưa nhập biểu thức', 0);
    final e = _expr();
    if (_peek != null) {
      throw ExprError(
          _peek!.type == _T.rp ? 'Thừa dấu ")"' : 'Không hiểu phần này', _pos);
    }
    return e;
  }

  Expr _expr() {
    var e = _term();
    while (true) {
      final t = _peek?.type;
      if (t == _T.plus) {
        _i++;
        e = _Bin(_Op.add, e, _term());
      } else if (t == _T.minus) {
        _i++;
        e = _Bin(_Op.sub, e, _term());
      } else {
        return e;
      }
    }
  }

  bool get _startsFactor {
    final t = _peek?.type;
    return t == _T.num ||
        t == _T.x ||
        t == _T.constant ||
        t == _T.fn ||
        t == _T.lp ||
        (t == _T.bar && _bars == 0);
  }

  Expr _term() {
    var e = _unary();
    while (true) {
      final t = _peek?.type;
      if (t == _T.times) {
        _i++;
        e = _Bin(_Op.mul, e, _unary());
      } else if (t == _T.divide) {
        _i++;
        e = _Bin(_Op.div, e, _unary());
      } else if (_startsFactor) {
        e = _Bin(_Op.mul, e, _power()); // nhân ngầm
      } else {
        return e;
      }
    }
  }

  Expr _unary() {
    final t = _peek?.type;
    if (t == _T.minus) {
      _i++;
      return _Neg(_unary());
    }
    if (t == _T.plus) {
      _i++;
      return _unary();
    }
    return _power();
  }

  Expr _power() {
    final base = _primary();
    if (_peek?.type == _T.power) {
      _i++;
      if (_peek == null) throw ExprError('Thiếu số mũ sau "^"', _pos);
      return _Bin(_Op.pow, base, _unary());
    }
    return base;
  }

  Expr _primary() {
    final t = _peek;
    if (t == null) throw ExprError('Biểu thức chưa hết', source.length);
    switch (t.type) {
      case _T.num:
      case _T.constant:
        _i++;
        return _Num(t.value);
      case _T.x:
        _i++;
        return const _Var();
      case _T.fn:
        _i++;
        if (_peek == null) {
          throw ExprError('Thiếu đối số cho hàm', source.length);
        }
        // sin(x) / sin x / sin x^2 (= sin(x²)) / sin^2 x không hỗ trợ.
        return _Call(t.fn!, _power());
      case _T.lp:
        _i++;
        final e = _expr();
        if (_peek?.type != _T.rp) throw ExprError('Thiếu dấu ")"', _pos);
        _i++;
        return e;
      case _T.bar:
        _i++;
        _bars++;
        final e = _expr();
        if (_peek?.type != _T.bar) throw ExprError('Thiếu dấu "|"', _pos);
        _i++;
        _bars--;
        return _Call(MathFunction.abs, e);
      case _T.rp:
        throw ExprError('Thừa dấu ")"', t.pos);
      default:
        throw ExprError('Thiếu số hoặc biến trước dấu này', t.pos);
    }
  }
}

/// Viết đẹp biểu thức để hiển thị: x^2 → x², * → ·, - → −, sqrt → √,
/// pi → π. Chỉ đổi cách hiển thị, không phân tích.
String prettyExpr(String source) {
  const sup = {
    '0': '⁰', '1': '¹', '2': '²', '3': '³', '4': '⁴', //
    '5': '⁵', '6': '⁶', '7': '⁷', '8': '⁸', '9': '⁹',
  };
  return source
      .trim()
      .replaceAllMapped(RegExp(r'\^\s*(\d+)(?![.,]\d)'),
          (m) => m[1]!.split('').map((d) => sup[d]!).join())
      .replaceAll(RegExp(r'\s*\*\s*'), '·')
      .replaceAll('-', '−')
      .replaceAll('sqrt', '√')
      .replaceAll(RegExp(r'\bpi\b'), 'π');
}
