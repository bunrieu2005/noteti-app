import '../../algebra/rational.dart';
import 'algebra_element.dart';

/// Bảng chéo 2×2 cho xác suất có điều kiện:
///
/// ```
///            | B     | B̅     | Tổng
///   A        | a     | b     | a+b
///   A̅        | c     | d     | c+d
///   Tổng     | a+c   | b+d   | n
/// ```
///
/// Lưới 4×4, ô (r, c) có số hiệu `r·4 + c` (dùng cho cả ô sửa và vùng tô).
/// [autoSum]: hàng / cột Tổng tự cộng (không sửa tay). Bấm ô số liệu / ô
/// tổng: tô pastel xoay vòng vàng (đang xét) → xanh (điều kiện) → bỏ.
class ContingencyTable extends AlgebraElement {
  const ContingencyTable({
    required super.x,
    required super.y,
    required super.width,
    required super.height,
    super.color,
    this.corner = '',
    this.rowLabels = const ['A', 'A\u0304'],
    this.colLabels = const ['B', 'B\u0304'],
    this.cells = const ['', '', '', ''],
    this.totals = const ['', '', '', '', ''],
    this.autoSum = true,
    this.marks = const <int, int>{},
  });

  factory ContingencyTable.create({double x = 0, double y = 0, int? color}) =>
      ContingencyTable(
        x: x,
        y: y,
        width: 460,
        height: 180,
        color: color ?? AlgebraElement.defaultInk,
      );

  /// Ô góc trên-trái (vd "Bệnh \ Xét nghiệm").
  final String corner;
  final List<String> rowLabels;
  final List<String> colLabels;

  /// Số liệu 2×2 theo hàng: [a, b, c, d].
  final List<String> cells;

  /// Tổng nhập tay (khi tắt [autoSum]): [hàng 1, hàng 2, cột 1, cột 2, n].
  final List<String> totals;
  final bool autoSum;

  /// Ô đang tô: số hiệu ô → 1 (vàng, đang xét) / 2 (xanh, điều kiện).
  final Map<int, int> marks;

  static const String totalLabel = 'Tổng';

  @override
  String get kind => 'contingency';

  @override
  String get title => 'Bảng chéo 2×2';

  @override
  double get minWidth => 240;

  @override
  double get minHeight => 100;

  static int cellId(int r, int c) => r * 4 + c;

  /// Ô (r, c) có phải ô Tổng tự tính?
  bool isAutoTotal(int r, int c) => autoSum && (r == 3 || c == 3);

  /// Chữ hiển thị ở ô (r, c) (kể cả tổng tự tính, '' nếu chưa đủ số).
  String textAt(int r, int c) {
    if (r == 0 && c == 0) return corner;
    if (r == 0) return c == 3 ? totalLabel : colLabels[c - 1];
    if (c == 0) return r == 3 ? totalLabel : rowLabels[r - 1];
    if (r < 3 && c < 3) return cells[(r - 1) * 2 + (c - 1)];
    if (!autoSum) return totals[_totalIndex(r, c)];
    final sum = _sum(r, c);
    return sum == null ? '' : formatRational(sum, styleOf(cells));
  }

  static int _totalIndex(int r, int c) =>
      c == 3 ? (r == 3 ? 4 : r - 1) : 2 + (c - 1);

  Rational? _sum(int r, int c) {
    final idx = <int>[
      if (r == 3 && c == 3) ...[
        0,
        1,
        2,
        3
      ] else if (c == 3) ...[
        (r - 1) * 2,
        (r - 1) * 2 + 1
      ] else ...[
        c - 1,
        2 + c - 1
      ],
    ];
    var s = Rational.zero;
    for (final i in idx) {
      final v = Rational.tryParse(cells[i]);
      if (v == null) return null;
      s += v;
    }
    return s;
  }

  @override
  String? slotValue(int slot) {
    final r = slot ~/ 4, c = slot % 4;
    if (r > 3) return null;
    if ((r == 0 && c == 3) || (c == 0 && r == 3)) return null; // "Tổng"
    if (isAutoTotal(r, c) && r > 0 && c > 0) return null;
    return textAt(r, c);
  }

  @override
  ContingencyTable withSlot(int slot, String value) {
    final r = slot ~/ 4, c = slot % 4;
    if (slotValue(slot) == null) return this;
    final v = value.trim();
    if (r == 0 && c == 0) return _copy(corner: v);
    if (r == 0) {
      return _copy(
          colLabels: replaced(colLabels, c - 1, normalizeEventLabel(v)));
    }
    if (c == 0) {
      return _copy(
          rowLabels: replaced(rowLabels, r - 1, normalizeEventLabel(v)));
    }
    if (r < 3 && c < 3) {
      return _copy(cells: replaced(cells, (r - 1) * 2 + (c - 1), v));
    }
    return _copy(totals: replaced(totals, _totalIndex(r, c), v));
  }

  @override
  ContingencyTable tap(int region) {
    final r = region ~/ 4, c = region % 4;
    if (r < 1 || r > 3 || c < 1 || c > 3) return this;
    final m = Map<int, int>.of(marks);
    final next = ((m[region] ?? 0) + 1) % 3;
    if (next == 0) {
      m.remove(region);
    } else {
      m[region] = next;
    }
    return _copy(marks: m);
  }

  ContingencyTable toggleAutoSum() {
    if (!autoSum) return _copy(autoSum: true);
    // Tắt tự cộng: giữ lại tổng đang hiện để sửa tiếp bằng tay.
    final t = [
      for (final (r, c) in const [(1, 3), (2, 3), (3, 1), (3, 2), (3, 3)])
        textAt(r, c),
    ];
    return _copy(autoSum: false, totals: t);
  }

  ContingencyTable clearMarks() =>
      marks.isEmpty ? this : _copy(marks: const <int, int>{});

  ContingencyTable _copy({
    double? x,
    double? y,
    double? width,
    double? height,
    int? color,
    String? corner,
    List<String>? rowLabels,
    List<String>? colLabels,
    List<String>? cells,
    List<String>? totals,
    bool? autoSum,
    Map<int, int>? marks,
  }) =>
      ContingencyTable(
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        color: color ?? this.color,
        corner: corner ?? this.corner,
        rowLabels: rowLabels ?? this.rowLabels,
        colLabels: colLabels ?? this.colLabels,
        cells: cells ?? this.cells,
        totals: totals ?? this.totals,
        autoSum: autoSum ?? this.autoSum,
        marks: marks ?? this.marks,
      );

  @override
  ContingencyTable withFrame(double x, double y, double width, double height) =>
      _copy(x: x, y: y, width: width, height: height);

  @override
  ContingencyTable withColor(int color) => _copy(color: color);
}
