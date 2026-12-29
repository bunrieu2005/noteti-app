import 'algebra_element.dart';

/// Sơ đồ Venn 2 hoặc 3 tập trong khung không gian mẫu Ω; bấm từng miền rời
/// nhau để bật / tắt tô pastel.
///
/// Miền đánh số bằng mặt nạ bit: bit k = 1 ⇔ nằm trong tập thứ k (A = 1,
/// B = 2, C = 4); 0 = phần bù ngoài mọi tập (vẫn trong Ω). [shaded] giữ bit
/// `1 << miền` cho mỗi miền đang tô.
class VennDiagram extends AlgebraElement {
  const VennDiagram({
    required super.x,
    required super.y,
    required super.width,
    required super.height,
    super.color,
    this.sets = 2,
    this.labels = const ['A', 'B', 'C'],
    this.universe = 'Ω',
    this.shaded = 0,
  });

  factory VennDiagram.create(
          {double x = 0, double y = 0, int? color, int sets = 2}) =>
      VennDiagram(
        x: x,
        y: y,
        width: sets == 2 ? 380 : 360,
        height: sets == 2 ? 240 : 300,
        color: color ?? AlgebraElement.defaultInk,
        sets: sets,
      );

  /// Số tập: 2 hoặc 3.
  final int sets;
  final List<String> labels;
  final String universe;
  final int shaded;

  @override
  String get kind => 'venn';

  @override
  String get title => 'Sơ đồ Venn';

  @override
  double get minWidth => 160;

  @override
  double get minHeight => 110;

  /// Ô sửa: 0..2 = tên tập, 3 = tên không gian mẫu.
  static const int universeSlot = 3;

  /// Các miền có thể có với [sets] tập (0 .. 2^sets − 1).
  Iterable<int> get regions sync* {
    for (var m = 0; m < (1 << sets); m++) {
      yield m;
    }
  }

  bool isShaded(int region) => shaded & (1 << region) != 0;

  @override
  String? slotValue(int slot) {
    if (slot == universeSlot) return universe;
    return slot >= 0 && slot < sets ? labels[slot] : null;
  }

  @override
  VennDiagram withSlot(int slot, String value) {
    final v = value.trim();
    if (slot == universeSlot) return _copy(universe: v);
    if (slot < 0 || slot >= sets) return this;
    return _copy(labels: replaced(labels, slot, normalizeEventLabel(v)));
  }

  @override
  VennDiagram tap(int region) {
    if (region < 0 || region >= (1 << sets)) return this;
    return _copy(shaded: shaded ^ (1 << region));
  }

  /// Đổi 2 ↔ 3 tập (bỏ tô các miền có C khi về 2 tập).
  VennDiagram withSets(int n) {
    n = n.clamp(2, 3);
    if (n == sets) return this;
    final mask = n == 2 ? 0x0F : shaded;
    return _copy(sets: n, shaded: shaded & mask);
  }

  VennDiagram clearShading() => shaded == 0 ? this : _copy(shaded: 0);

  VennDiagram _copy({
    double? x,
    double? y,
    double? width,
    double? height,
    int? color,
    int? sets,
    List<String>? labels,
    String? universe,
    int? shaded,
  }) =>
      VennDiagram(
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        color: color ?? this.color,
        sets: sets ?? this.sets,
        labels: labels ?? this.labels,
        universe: universe ?? this.universe,
        shaded: shaded ?? this.shaded,
      );

  @override
  VennDiagram withFrame(double x, double y, double width, double height) =>
      _copy(x: x, y: y, width: width, height: height);

  @override
  VennDiagram withColor(int color) => _copy(color: color);
}
