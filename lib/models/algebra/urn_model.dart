import 'algebra_element.dart';

/// Mô hình hộp bi: 1 hộp, hoặc 2 hộp có mũi tên "chuyển bi" Hộp I → Hộp
/// II. Mỗi hộp có số bi 3 màu (Đỏ, Xanh, Vàng / Trắng) vẽ bằng chấm màu +
/// con số; bấm đúp con số để sửa.
class UrnModel extends AlgebraElement {
  const UrnModel({
    required super.x,
    required super.y,
    required super.width,
    required super.height,
    super.color,
    this.two = false,
    this.titles = const ['Hộp I', 'Hộp II'],
    this.counts = const [
      ['5', '3', '2'],
      ['2', '4', '0'],
    ],
    this.transfer = 'Chuyển 2 bi',
    this.white = false,
  });

  factory UrnModel.create(
          {double x = 0, double y = 0, int? color, bool two = false}) =>
      UrnModel(
        x: x,
        y: y,
        width: two ? 560 : 250,
        height: 270,
        color: color ?? AlgebraElement.defaultInk,
        two: two,
      );

  /// Tối đa số chấm vẽ cho mỗi màu (nhiều hơn → vẽ chừng đó + số).
  static const int maxDots = 24;

  final bool two;
  final List<String> titles;

  /// [hộp][màu] — màu 0 Đỏ, 1 Xanh, 2 Vàng / Trắng.
  final List<List<String>> counts;
  final String transfer;

  /// Màu thứ ba là Trắng (thay vì Vàng).
  final bool white;

  int get urnCount => two ? 2 : 1;

  List<String> get colorNames => ['Đỏ', 'Xanh', white ? 'Trắng' : 'Vàng'];

  @override
  String get kind => 'urn';

  @override
  String get title => 'Mô hình hộp bi';

  @override
  double get minWidth => two ? 320 : 150;

  @override
  double get minHeight => 170;

  /// Ô sửa: số bi hộp u màu c → 10u + c; tên hộp → 10u + 5; chú thích
  /// chuyển bi → 50.
  static int countSlot(int urn, int c) => urn * 10 + c;
  static int titleSlot(int urn) => urn * 10 + 5;
  static const int transferSlot = 50;

  /// Số bi (số nguyên ≥ 0) để vẽ chấm; không phải số → null.
  int? countOf(int urn, int c) {
    final v = int.tryParse(counts[urn][c].trim());
    return v == null || v < 0 ? null : v;
  }

  @override
  String? slotValue(int slot) {
    if (slot == transferSlot) return two ? transfer : null;
    final u = slot ~/ 10, k = slot % 10;
    if (u >= urnCount) return null;
    if (k == 5) return titles[u];
    return k < 3 ? counts[u][k] : null;
  }

  @override
  UrnModel withSlot(int slot, String value) {
    if (slotValue(slot) == null) return this;
    final v = value.trim();
    if (slot == transferSlot) return _copy(transfer: v);
    final u = slot ~/ 10, k = slot % 10;
    if (k == 5) return _copy(titles: replaced(titles, u, v));
    return _copy(counts: replaced(counts, u, replaced(counts[u], k, v)));
  }

  /// [1 Hộp] / [2 Hộp] — khung rộng / hẹp lại cho vừa.
  UrnModel withTwo(bool value) {
    if (value == two) return this;
    final w = value ? width * 2.2 : width / 2.2;
    return _copy(two: value, width: w < minWidth ? minWidth : w);
  }

  UrnModel toggleWhite() => _copy(white: !white);

  UrnModel _copy({
    double? x,
    double? y,
    double? width,
    double? height,
    int? color,
    bool? two,
    List<String>? titles,
    List<List<String>>? counts,
    String? transfer,
    bool? white,
  }) =>
      UrnModel(
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        color: color ?? this.color,
        two: two ?? this.two,
        titles: titles ?? this.titles,
        counts: counts ?? this.counts,
        transfer: transfer ?? this.transfer,
        white: white ?? this.white,
      );

  @override
  UrnModel withFrame(double x, double y, double width, double height) =>
      _copy(x: x, y: y, width: width, height: height);

  @override
  UrnModel withColor(int color) => _copy(color: color);
}
