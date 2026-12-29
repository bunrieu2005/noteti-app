import 'algebra_element.dart';

/// Vị trí giá trị y trong hàng biến thiên.
enum YLevel { top, middle, bottom }

/// Bảng xét dấu (2 hàng: x | dấu) hoặc bảng biến thiên (3 hàng: x | y' | y)
/// tương tác.
///
/// - [xs]: các mốc x từ trái sang phải (gồm hai đầu, vd −∞ … +∞).
/// - [signs]: 2n − 1 ô dấu xen kẽ: chỉ số chẵn 2i = tại mốc i, lẻ 2i + 1 =
///   trên khoảng (xᵢ; xᵢ₊₁). Bấm ô → xoay vòng + → − → 0 → || → (trống).
/// - [yv]: giá trị y tại mốc i (bên phải nếu mốc là ||); [yl]: giới hạn bên
///   trái tại mốc || .
/// - Mũi tên trong hàng y tự theo dấu khoảng: + đi lên, − đi xuống, 0 ngang.
class VariationTable extends AlgebraElement {
  const VariationTable({
    required super.x,
    required super.y,
    required super.width,
    required super.height,
    super.color,
    this.rows = 3,
    required this.labels,
    required this.xs,
    required this.signs,
    required this.yv,
    required this.yl,
  });

  factory VariationTable.create(
      {double x = 0, double y = 0, int? color, int rows = 3}) {
    return VariationTable(
      x: x,
      y: y,
      width: 520,
      height: rows == 3 ? 220 : 100,
      color: color ?? AlgebraElement.defaultInk,
      rows: rows,
      labels: defaultLabels(rows),
      xs: const ['−∞', 'x₁', 'x₂', '+∞'],
      signs: const ['', '+', '0', '−', '0', '+', ''],
      yv: rows == 3 ? const ['−∞', '', '', '+∞'] : const ['', '', '', ''],
      yl: const ['', '', '', ''],
    );
  }

  static List<String> defaultLabels(int rows) =>
      rows == 3 ? const ['x', "y'", 'y'] : const ['x', 'f(x)', ''];

  static const int minPoints = 2, maxPoints = 9;

  /// Vòng xoay của ô dấu.
  static const List<String> signCycle = ['+', '−', '0', '||', ''];

  final int rows;
  final List<String> labels;
  final List<String> xs;
  final List<String> signs;
  final List<String> yv;
  final List<String> yl;

  int get points => xs.length;

  @override
  String get kind => 'variation';

  @override
  String get title => rows == 3 ? 'Bảng biến thiên' : 'Bảng xét dấu';

  @override
  double get minWidth => 120.0 + 40 * points;

  @override
  double get minHeight => rows == 3 ? 110 : 56;

  // ------------------------------------------------------------- Số hiệu

  /// Ô sửa: 0..2 tên hàng; 10 + i mốc x; 40 + i giá trị y; 70 + i giới hạn
  /// trái tại mốc ||.
  static int labelSlot(int r) => r;
  static int xSlot(int i) => 10 + i;
  static int ySlot(int i) => 40 + i;
  static int yLeftSlot(int i) => 70 + i;

  /// Vùng bấm: 100 + chỉ số ô dấu.
  static int signRegion(int k) => 100 + k;

  /// Mốc i là "||" (không xác định).
  bool isBreak(int i) => signs[2 * i] == '||';

  @override
  String? slotValue(int slot) {
    if (slot >= 0 && slot < rows) return labels[slot];
    if (slot >= 10 && slot < 10 + points) return xs[slot - 10];
    if (rows == 3 && slot >= 40 && slot < 40 + points) return yv[slot - 40];
    if (rows == 3 && slot >= 70 && slot < 70 + points && isBreak(slot - 70)) {
      return yl[slot - 70];
    }
    return null;
  }

  @override
  VariationTable withSlot(int slot, String value) {
    final v = _pretty(value.trim());
    if (slot >= 0 && slot < rows) {
      return _copy(labels: replaced(labels, slot, value.trim()));
    }
    if (slot >= 10 && slot < 10 + points) {
      return _copy(xs: replaced(xs, slot - 10, v));
    }
    if (slot >= 40 && slot < 40 + points) {
      return _copy(yv: replaced(yv, slot - 40, v));
    }
    if (slot >= 70 && slot < 70 + points) {
      return _copy(yl: replaced(yl, slot - 70, v));
    }
    return this;
  }

  /// Gõ nhanh: -inf / +inf / inf → ∞, dấu trừ ASCII → −.
  static String _pretty(String s) => s
      .replaceAllMapped(RegExp(r'([+\-−]?)\s*(?:inf|vc|oo)\b'),
          (m) => '${m[1]!.isEmpty ? '+' : m[1]}∞')
      .replaceAll('-', '−');

  @override
  VariationTable tap(int region) {
    final k = region - 100;
    if (k < 0 || k >= signs.length) return this;
    final i = signCycle.indexOf(signs[k]);
    final next = signCycle[(i + 1) % signCycle.length];
    return _copy(signs: replaced(signs, k, next));
  }

  // ------------------------------------------------------------ Thao tác

  /// Đổi 2 hàng (xét dấu) ↔ 3 hàng (biến thiên). Tên hàng mặc định đổi theo.
  VariationTable withRows(int n) {
    n = n.clamp(2, 3);
    if (n == rows) return this;
    final old = defaultLabels(rows);
    final fresh = defaultLabels(n);
    final l = [
      for (var r = 0; r < 3; r++) labels[r] == old[r] ? fresh[r] : labels[r],
    ];
    final h = n == 3 ? height * 2.2 : height / 2.2;
    final next = _copy(rows: n, labels: l);
    return next._copy(height: h < next.minHeight ? next.minHeight : h);
  }

  /// Thêm một mốc trước mốc cuối (khung rộng thêm một cột).
  VariationTable addPoint() {
    if (points >= maxPoints) return this;
    final n = points;
    final at = n - 1;
    final interior = n - 2;
    final label = 'x${_sub(interior + 1)}';
    final prevSign = signs[2 * at - 1];
    final newSign = prevSign == '+'
        ? '−'
        : prevSign == '−'
            ? '+'
            : '';
    final s = List<String>.of(signs)
      // ô dấu khoảng cũ giữ cho khoảng trái; chèn mốc mới + khoảng mới.
      ..insertAll(2 * at, ['0', newSign]);
    final col = (width - 60) / n;
    return _copy(
      width: width + col,
      xs: List<String>.of(xs)..insert(at, label),
      signs: s,
      yv: List<String>.of(yv)..insert(at, ''),
      yl: List<String>.of(yl)..insert(at, ''),
    );
  }

  /// Bỏ mốc trong cuối cùng (giữ hai đầu).
  VariationTable removePoint() {
    if (points <= minPoints) return this;
    final n = points;
    final at = n - 2;
    final s = List<String>.of(signs)..removeRange(2 * at, 2 * at + 2);
    final col = (width - 60) / n;
    final w = width - col;
    return _copy(
      width: w < minWidth ? minWidth : w,
      xs: List<String>.of(xs)..removeAt(at),
      signs: s,
      yv: List<String>.of(yv)..removeAt(at),
      yl: List<String>.of(yl)..removeAt(at),
    );
  }

  static String _sub(int i) => String.fromCharCodes(
      i.toString().codeUnits.map((c) => c - 0x30 + 0x2080));

  // ------------------------------------------------------ Hàng biến thiên

  /// Hướng mũi tên trên khoảng k: 1 lên, −1 xuống, 0 ngang, null không vẽ.
  int? arrowOf(int k) => switch (signs[2 * k + 1]) {
        '+' => 1,
        '−' => -1,
        '0' => 0,
        _ => null,
      };

  /// Vị trí giá trị (bên phải) tại mốc [i].
  YLevel levelRight(int i) {
    if (i < points - 1) {
      final after = arrowOf(i);
      if (after == 1) return YLevel.bottom;
      if (after == -1) return YLevel.top;
      if (after == 0) return _levelBefore(i) ?? YLevel.middle;
    }
    if (!isBreak(i)) return _levelBefore(i) ?? YLevel.middle;
    return YLevel.middle;
  }

  /// Vị trí giới hạn bên trái tại mốc || [i].
  YLevel levelLeft(int i) => _levelBefore(i) ?? YLevel.middle;

  YLevel? _levelBefore(int i) {
    if (i == 0) return null;
    return switch (arrowOf(i - 1)) {
      1 => YLevel.top,
      -1 => YLevel.bottom,
      0 => levelRight(i - 1),
      _ => null,
    };
  }

  // ------------------------------------------------------------- Bản sao

  VariationTable _copy({
    double? x,
    double? y,
    double? width,
    double? height,
    int? color,
    int? rows,
    List<String>? labels,
    List<String>? xs,
    List<String>? signs,
    List<String>? yv,
    List<String>? yl,
  }) =>
      VariationTable(
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        color: color ?? this.color,
        rows: rows ?? this.rows,
        labels: labels ?? this.labels,
        xs: xs ?? this.xs,
        signs: signs ?? this.signs,
        yv: yv ?? this.yv,
        yl: yl ?? this.yl,
      );

  @override
  VariationTable withFrame(double x, double y, double width, double height) =>
      _copy(x: x, y: y, width: width, height: height);

  @override
  VariationTable withColor(int color) => _copy(color: color);
}
