import '../../algebra/rational.dart';
import 'algebra_element.dart';

/// Dãy ô Quy tắc nhân / Lập số: `[ a₁ ][ a₂ ][ a₃ ][ a₄ ]`, mỗi ô có nhãn
/// vị trí phía trên, nội dung trong ô, "số cách chọn" phía dưới; dòng cuối
/// tự nhân các số cách chọn.
class SlotBox extends AlgebraElement {
  const SlotBox({
    required super.x,
    required super.y,
    required super.width,
    required super.height,
    super.color,
    required this.labels,
    required this.values,
    required this.counts,
  });

  factory SlotBox.create({double x = 0, double y = 0, int? color, int n = 4}) {
    return SlotBox(
      x: x,
      y: y,
      width: 40.0 + n * cellWidth,
      height: 200,
      color: color ?? AlgebraElement.defaultInk,
      labels: [for (var i = 1; i <= n; i++) defaultLabel(i)],
      values: List<String>.filled(n, ''),
      counts: List<String>.filled(n, ''),
    );
  }

  static const int minSlots = 1, maxSlots = 10;

  /// Bề ngang mặc định của 1 ô (đơn vị trang).
  static const double cellWidth = 84;

  static String defaultLabel(int i) =>
      'a${String.fromCharCodes(i.toString().codeUnits.map((c) => c - 0x30 + 0x2080))}';

  final List<String> labels;
  final List<String> values;
  final List<String> counts;

  int get length => labels.length;

  @override
  String get kind => 'slot-box';

  @override
  String get title => 'Dãy ô quy tắc nhân';

  @override
  double get minWidth => 60.0 + 36 * length;

  @override
  double get minHeight => 110;

  /// Ô sửa: nhãn i → 3i, nội dung → 3i + 1, số cách → 3i + 2.
  static int labelSlot(int i) => 3 * i;
  static int valueSlot(int i) => 3 * i + 1;
  static int countSlot(int i) => 3 * i + 2;

  @override
  String? slotValue(int slot) {
    final i = slot ~/ 3;
    if (i < 0 || i >= length) return null;
    return switch (slot % 3) {
      0 => labels[i],
      1 => values[i],
      _ => counts[i],
    };
  }

  @override
  SlotBox withSlot(int slot, String value) {
    final i = slot ~/ 3;
    if (i < 0 || i >= length) return this;
    final v = value.trim();
    return switch (slot % 3) {
      0 => _copy(labels: replaced(labels, i, v)),
      1 => _copy(values: replaced(values, i, v)),
      _ => _copy(counts: replaced(counts, i, v)),
    };
  }

  /// Tích các số cách chọn (đủ số mới tính).
  Rational? get product {
    var p = Rational.one;
    for (final c in counts) {
      final v = Rational.tryParse(c);
      if (v == null) return null;
      p *= v;
    }
    return p;
  }

  /// [+] / [−] ô cuối: khung rộng / hẹp thêm đúng 1 ô.
  SlotBox withLength(int n) {
    n = n.clamp(minSlots, maxSlots);
    if (n == length) return this;
    final cell = (width - 40) / length;
    List<String> fit(List<String> l, String Function(int) fill) => [
          for (var i = 0; i < n; i++) i < l.length ? l[i] : fill(i + 1),
        ];
    return _copy(
      width: width + (n - length) * cell,
      labels: fit(labels, defaultLabel),
      values: fit(values, (_) => ''),
      counts: fit(counts, (_) => ''),
    );
  }

  SlotBox _copy({
    double? x,
    double? y,
    double? width,
    double? height,
    int? color,
    List<String>? labels,
    List<String>? values,
    List<String>? counts,
  }) =>
      SlotBox(
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        color: color ?? this.color,
        labels: labels ?? this.labels,
        values: values ?? this.values,
        counts: counts ?? this.counts,
      );

  @override
  SlotBox withFrame(double x, double y, double width, double height) =>
      _copy(x: x, y: y, width: width, height: height);

  @override
  SlotBox withColor(int color) => _copy(color: color);
}
