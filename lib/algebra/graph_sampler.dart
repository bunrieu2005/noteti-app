import 'dart:math' as math;

import 'expr_parser.dart';

/// Điểm trong hệ tọa độ toán (không phải pixel).
typedef GraphPoint = ({double x, double y});

/// Khung nhìn của đồ thị.
class GraphWindow {
  const GraphWindow(this.xMin, this.xMax, this.yMin, this.yMax)
      : assert(xMax > xMin && yMax > yMin);

  static const GraphWindow standard = GraphWindow(-5, 5, -5, 5);

  final double xMin;
  final double xMax;
  final double yMin;
  final double yMax;

  double get width => xMax - xMin;
  double get height => yMax - yMin;
}

/// Kết quả lấy mẫu một hàm: các đoạn nét liền (đã ngắt tại cực / gián đoạn)
/// và hoành độ các tiệm cận đứng tìm thấy trong khung.
class SampledCurve {
  const SampledCurve(this.segments, this.verticalAsymptotes);
  final List<List<GraphPoint>> segments;
  final List<double> verticalAsymptotes;
}

/// Lấy mẫu [f] trên khung [w] với khoảng [steps] bước đều (≈ 2 × số pixel
/// ngang là mượt).
///
/// - Giá trị không xác định (NaN / ∞) → ngắt nét.
/// - Hai mẫu liền nhau nhảy quá xa → chia đôi tìm chỗ nhảy: giá trị bùng
///   nổ → cực (tiệm cận đứng), ngắt nét, không nối dọc xuyên qua; còn nhảy
///   hữu hạn → điểm gián đoạn, cũng ngắt; dốc đứng liên tục → giữ nguyên.
/// - Giá trị quá xa khung bị kẹp (chỉ phần ngoài khung, vẽ sẽ bị cắt).
SampledCurve sampleCurve(Expr f, GraphWindow w, {int steps = 800}) {
  final segments = <List<GraphPoint>>[];
  final asymptotes = <double>[];
  final clampLo = w.yMin - 4 * w.height, clampHi = w.yMax + 4 * w.height;
  var current = <GraphPoint>[];

  void flush() {
    if (current.length >= 2) segments.add(current);
    current = <GraphPoint>[];
  }

  GraphPoint pt(double x, double y) => (x: x, y: y.clamp(clampLo, clampHi));

  final dx = w.width / steps;
  var px = w.xMin;
  var py = f.eval(px);
  if (py.isFinite) current.add(pt(px, py));
  for (var i = 1; i <= steps; i++) {
    final x = i == steps ? w.xMax : w.xMin + i * dx;
    final y = f.eval(x);
    if (!y.isFinite) {
      // Mẫu rơi trúng cực (1/0 = ∞) → tiệm cận đứng.
      if (y.isInfinite && !asymptotes.any((a) => (a - x).abs() < dx)) {
        asymptotes.add(x);
      }
      // Biên của miền xác định (√x tại 0, ln x…): tiến sát biên cho nét chạm.
      if (py.isFinite) {
        final edge = _edge(f, px, x);
        if (edge != null) current.add(pt(edge.x, edge.y));
      }
      flush();
    } else if (!py.isFinite) {
      final edge = _edge(f, x, px);
      if (edge != null) current.add(pt(edge.x, edge.y));
      current.add(pt(x, y));
    } else if (_jumps(py, y, w)) {
      final split = _locateBreak(f, px, x, w);
      if (split == null) {
        current.add(pt(x, y));
      } else {
        if (split.pole) {
          if (!asymptotes.any((a) => (a - split.x).abs() < dx)) {
            asymptotes.add(split.x);
          }
          // Kéo nét tới mép khung theo hướng đang đi.
          current.add(pt(split.x - 1e-9, split.left));
          flush();
          current.add(pt(split.x + 1e-9, split.right));
        } else {
          flush();
        }
        current.add(pt(x, y));
      }
    } else {
      current.add(pt(x, y));
    }
    px = x;
    py = y;
  }
  flush();
  return SampledCurve(segments, asymptotes);
}

bool _jumps(double a, double b, GraphWindow w) =>
    (a - b).abs() > w.height * 0.75 ||
    (a.sign != b.sign && math.max(a.abs(), b.abs()) > w.height * 2);

/// Điểm hữu hạn gần biên miền xác định nhất, đi từ [inside] (xác định) về
/// [outside].
GraphPoint? _edge(Expr f, double inside, double outside) {
  var a = inside, b = outside;
  GraphPoint? best;
  for (var i = 0; i < 40; i++) {
    final m = (a + b) / 2;
    final v = f.eval(m);
    if (v.isFinite) {
      best = (x: m, y: v);
      a = m;
    } else {
      b = m;
    }
  }
  return best;
}

/// Chia đôi đoạn [a, b] tìm chỗ nhảy. null = thực ra liên tục (dốc đứng).
({double x, bool pole, double left, double right})? _locateBreak(
    Expr f, double a, double b, GraphWindow w) {
  var fa = f.eval(a), fb = f.eval(b);
  for (var i = 0; i < 60; i++) {
    final m = (a + b) / 2;
    final fm = f.eval(m);
    if (!fm.isFinite) {
      return (
        x: m,
        pole: true,
        left: fa.sign * (w.height * 1e3),
        right: fb.sign * (w.height * 1e3)
      );
    }
    // Giữ nửa có bước nhảy lớn hơn.
    if ((fm - fa).abs() >= (fb - fm).abs()) {
      b = m;
      fb = fm;
    } else {
      a = m;
      fa = fm;
    }
    if (b - a < 1e-12 * math.max(1, a.abs())) break;
  }
  final jump = (fb - fa).abs();
  if (jump < w.height * 0.05) return null; // liên tục
  final big = math.max(fa.abs(), fb.abs());
  final pole = big > w.height * 1e3;
  return (x: (a + b) / 2, pole: pole, left: fa, right: fb);
}

/// Đường tiệm cận ngang / xiên y = slope·x + intercept khi x → [side]∞.
class SlantAsymptote {
  const SlantAsymptote(this.slope, this.intercept, this.side);
  final double slope;
  final double intercept;

  /// +1: x → +∞, −1: x → −∞.
  final int side;

  bool get horizontal => slope == 0;
}

/// Tìm tiệm cận ngang / xiên bằng cách xét x rất lớn (ổn định qua 3 mốc).
/// Hai phía trùng nhau → chỉ trả 1.
List<SlantAsymptote> slantAsymptotes(Expr f) {
  final out = <SlantAsymptote>[];
  for (final side in const [1, -1]) {
    final xs = [1e4, 1e5, 1e6].map((v) => v * side).toList();
    final ys = xs.map(f.eval).toList();
    if (ys.any((y) => !y.isFinite)) continue;
    // Hệ số góc = thương sai phân giữa các mốc xa (f(X)/X hội tụ quá chậm).
    final a1 = (ys[1] - ys[0]) / (xs[1] - xs[0]);
    final a = (ys[2] - ys[1]) / (xs[2] - xs[1]);
    if ((a1 - a).abs() > 1e-4 * math.max(1, a.abs())) continue;
    final bs = [for (var i = 0; i < 3; i++) ys[i] - a * xs[i]];
    if ((bs[1] - bs[2]).abs() > 1e-3 || (bs[0] - bs[2]).abs() > 1e-1) {
      continue;
    }
    if (a.abs() > 1e3) continue;
    final slope = _round(a), b = _round(bs.last);
    if (out.any((s) =>
        (s.slope - slope).abs() < 1e-9 && (s.intercept - b).abs() < 1e-9)) {
      continue;
    }
    out.add(SlantAsymptote(slope, b, side));
  }
  return out;
}

/// Làm tròn về số "đẹp" (sai số ở x = 10⁶ cỡ 10⁻⁵: 2.000033 → 2).
double _round(double v) {
  final r = (v * 1e4).roundToDouble() / 1e4;
  return r == 0 ? 0 : r;
}

/// Miền tô giữa f và g (g = null → trục hoành) trên [a, b]: đa giác (đi
/// theo f rồi quay về theo g) và diện tích ∫|f − g| (Simpson). Có điểm không
/// xác định trên đoạn → null.
({List<GraphPoint> polygon, double area})? areaBetween(
    Expr f, Expr? g, double a, double b,
    {int steps = 400}) {
  if (b < a) (a, b) = (b, a);
  if (b - a < 1e-12) return null;
  double gv(double x) => g == null ? 0 : g.eval(x);
  final top = <GraphPoint>[], bottom = <GraphPoint>[];
  final n = steps.isEven ? steps : steps + 1;
  final h = (b - a) / n;
  var simpson = 0.0;
  for (var i = 0; i <= n; i++) {
    final x = a + i * h;
    final y1 = f.eval(x), y2 = gv(x);
    if (!y1.isFinite || !y2.isFinite) return null;
    top.add((x: x, y: y1));
    bottom.add((x: x, y: y2));
    final wgt = i == 0 || i == n ? 1 : (i.isOdd ? 4 : 2);
    simpson += wgt * (y1 - y2).abs();
  }
  return (
    polygon: [...top, ...bottom.reversed],
    area: simpson * h / 3,
  );
}
