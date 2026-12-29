import 'algebra_element.dart';

/// Trục số tương tác để biểu diễn tập hợp / nghiệm bất phương trình.
///
/// - [labels]: các mốc từ trái sang phải (đặt cách đều, không theo tỉ lệ).
/// - [marks]: ký hiệu tại mỗi mốc — '' (chỉ vạch), '(' , '[' , ')' , ']'.
///   Bấm gần mốc → xoay vòng.
/// - [hatched]: bit k = đoạn thứ k bị gạch bỏ (đoạn 0 = tia bên trái mốc
///   đầu, đoạn n = tia bên phải mốc cuối). Bấm đoạn → bật / tắt.
class NumberLineElement extends AlgebraElement {
  const NumberLineElement({
    required super.x,
    required super.y,
    required super.width,
    required super.height,
    super.color,
    required this.labels,
    required this.marks,
    this.hatched = 0,
  });

  /// Mặc định: (−2; 3] — gạch bỏ hai tia ngoài.
  factory NumberLineElement.create({double x = 0, double y = 0, int? color}) =>
      NumberLineElement(
        x: x,
        y: y,
        width: 520,
        height: 110,
        color: color ?? AlgebraElement.defaultInk,
        labels: const ['−2', '3'],
        marks: const ['(', ']'],
        hatched: 1 | 4,
      );

  static const int minPoints = 1, maxPoints = 6;
  static const List<String> markCycle = ['', '(', '[', ')', ']'];

  final List<String> labels;
  final List<String> marks;
  final int hatched;

  int get points => labels.length;

  @override
  String get kind => 'number-line';

  @override
  String get title => 'Trục số';

  @override
  double get minWidth => 120.0 + 50 * points;

  @override
  double get minHeight => 60;

  /// Vùng bấm: mốc i → 100 + i; đoạn k → 200 + k.
  static int pointRegion(int i) => 100 + i;
  static int segmentRegion(int k) => 200 + k;

  bool isHatched(int k) => hatched & (1 << k) != 0;

  @override
  String? slotValue(int slot) =>
      slot >= 0 && slot < points ? labels[slot] : null;

  @override
  NumberLineElement withSlot(int slot, String value) {
    if (slot < 0 || slot >= points) return this;
    return _copy(
        labels: replaced(labels, slot, value.trim().replaceAll('-', '−')));
  }

  @override
  NumberLineElement tap(int region) {
    if (region >= 200) {
      final k = region - 200;
      if (k > points) return this;
      return _copy(hatched: hatched ^ (1 << k));
    }
    final i = region - 100;
    if (i < 0 || i >= points) return this;
    final next =
        markCycle[(markCycle.indexOf(marks[i]) + 1) % markCycle.length];
    return _copy(marks: replaced(marks, i, next));
  }

  /// Thêm mốc cuối (bên phải); tia phải cũ thành đoạn giữa, giữ gạch.
  NumberLineElement addPoint() {
    if (points >= maxPoints) return this;
    final rightRay = isHatched(points);
    final h = rightRay ? hatched | (1 << (points + 1)) : hatched;
    return _copy(
      labels: [...labels, 'a${_sub(points + 1)}'],
      marks: [...marks, ''],
      hatched: h,
      width: width + 60,
    );
  }

  /// Bỏ mốc cuối; đoạn cuối gộp vào tia phải.
  NumberLineElement removePoint() {
    if (points <= minPoints) return this;
    final rightRay = isHatched(points);
    var h = hatched & ((1 << (points - 1)) - 1);
    if (rightRay) h |= 1 << (points - 1);
    final w = width - 60;
    final next = _copy(
      labels: labels.sublist(0, points - 1),
      marks: marks.sublist(0, points - 1),
      hatched: h,
    );
    return next._copy(width: w < next.minWidth ? next.minWidth : w);
  }

  NumberLineElement clearHatching() => hatched == 0 ? this : _copy(hatched: 0);

  static String _sub(int i) => String.fromCharCodes(
      i.toString().codeUnits.map((c) => c - 0x30 + 0x2080));

  NumberLineElement _copy({
    double? x,
    double? y,
    double? width,
    double? height,
    int? color,
    List<String>? labels,
    List<String>? marks,
    int? hatched,
  }) =>
      NumberLineElement(
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        color: color ?? this.color,
        labels: labels ?? this.labels,
        marks: marks ?? this.marks,
        hatched: hatched ?? this.hatched,
      );

  @override
  NumberLineElement withFrame(
          double x, double y, double width, double height) =>
      _copy(x: x, y: y, width: width, height: height);

  @override
  NumberLineElement withColor(int color) => _copy(color: color);
}
