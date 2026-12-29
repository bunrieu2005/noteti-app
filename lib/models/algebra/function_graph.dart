import '../../algebra/expr_parser.dart';
import '../../algebra/graph_sampler.dart';
import 'algebra_element.dart';

/// Đồ thị hàm số y = f(x) (và y = g(x) tùy chọn) trên khung nhìn
/// [xMin]..[xMax] × [yMin]..[yMax]; tùy chọn tô miền giữa f và g (hoặc
/// trục hoành) trên [a, b]. Bấm đúp → hộp thoại sửa (xem trước trực tiếp).
///
/// Biểu thức lưu đúng chuỗi người dùng gõ; [a], [b] là biểu thức hằng
/// ('pi/2', '-1').
class FunctionGraph extends AlgebraElement {
  const FunctionGraph({
    required super.x,
    required super.y,
    required super.width,
    required super.height,
    super.color,
    this.f = defaultF,
    this.g = '',
    this.xMin = -5,
    this.xMax = 5,
    this.yMin = -5,
    this.yMax = 5,
    this.grid = true,
    this.asymptotes = true,
    this.area = false,
    this.a = '-1',
    this.b = '1',
  });

  factory FunctionGraph.create({double x = 0, double y = 0, int? color}) =>
      FunctionGraph(
        x: x,
        y: y,
        width: 420,
        height: 420,
        color: color ?? AlgebraElement.defaultInk,
      );

  static const String defaultF = 'x^3 - 3x + 1';

  final String f;
  final String g;
  final double xMin;
  final double xMax;
  final double yMin;
  final double yMax;
  final bool grid;
  final bool asymptotes;
  final bool area;
  final String a;
  final String b;

  @override
  String get kind => 'graph';

  @override
  String get title => 'Đồ thị hàm số';

  @override
  double get minWidth => 160;

  @override
  double get minHeight => 140;

  bool get hasG => g.trim().isNotEmpty;

  /// Khung nhìn (đã sửa nếu min ≥ max).
  GraphWindow get window => GraphWindow(
        xMin,
        xMax > xMin ? xMax : xMin + 1,
        yMin,
        yMax > yMin ? yMax : yMin + 1,
      );

  Expr? get fExpr => tryParseExpr(f).expr;
  Expr? get gExpr => hasG ? tryParseExpr(g).expr : null;

  /// Đoạn tô [a, b] (null nếu không tô / cận lỗi).
  (double, double)? get areaRange {
    if (!area) return null;
    final lo = evalConstant(a), hi = evalConstant(b);
    if (lo == null || hi == null || lo == hi) return null;
    return lo < hi ? (lo, hi) : (hi, lo);
  }

  FunctionGraph copyWith({
    double? x,
    double? y,
    double? width,
    double? height,
    int? color,
    String? f,
    String? g,
    double? xMin,
    double? xMax,
    double? yMin,
    double? yMax,
    bool? grid,
    bool? asymptotes,
    bool? area,
    String? a,
    String? b,
  }) =>
      FunctionGraph(
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        color: color ?? this.color,
        f: f ?? this.f,
        g: g ?? this.g,
        xMin: xMin ?? this.xMin,
        xMax: xMax ?? this.xMax,
        yMin: yMin ?? this.yMin,
        yMax: yMax ?? this.yMax,
        grid: grid ?? this.grid,
        asymptotes: asymptotes ?? this.asymptotes,
        area: area ?? this.area,
        a: a ?? this.a,
        b: b ?? this.b,
      );

  @override
  FunctionGraph withFrame(double x, double y, double width, double height) =>
      copyWith(x: x, y: y, width: width, height: height);

  @override
  FunctionGraph withColor(int color) => copyWith(color: color);
}
