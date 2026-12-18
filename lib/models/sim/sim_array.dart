import '../../geometry/bounds.dart';
import 'sim_element.dart';

/// Con trỏ chỉ số (mũi tên có nhãn 'i', 'j', 'mid'...) gắn vào một ô.
class SimPointer {
  const SimPointer(this.label, this.index, {this.above = false});

  final String label;
  final int index;

  /// Đặt phía trên mảng (mặc định: phía dưới).
  final bool above;

  SimPointer copyWith({int? index, bool? above}) =>
      SimPointer(label, index ?? this.index, above: above ?? this.above);

  @override
  bool operator ==(Object other) =>
      other is SimPointer &&
      other.label == label &&
      other.index == index &&
      other.above == above;

  @override
  int get hashCode => Object.hash(label, index, above);

  @override
  String toString() => 'SimPointer($label@$index${above ? '↑' : ''})';
}

/// Mảng 1 chiều tương tác: dãy ô vuông + chỉ số + màu trạng thái + con trỏ.
///
/// Bố cục dọc (từ trên xuống): dải con trỏ phía trên ([pointerBand]), dải
/// chỉ số ([indexBand]), hàng ô ([cell]), dải con trỏ phía dưới.
class SimArray extends SimElement {
  SimArray({
    required this.x,
    required this.y,
    required List<String> values,
    this.cell = SimElement.defaultCell,
    List<CellMark>? marks,
    List<SimPointer> pointers = const <SimPointer>[],
    this.name = '',
  })  : assert(values.isNotEmpty, 'Mảng cần ít nhất 1 ô'),
        values = List<String>.unmodifiable(values),
        marks = List<CellMark>.unmodifiable(_fit(marks, values.length)),
        pointers = List<SimPointer>.unmodifiable([
          for (final p in pointers)
            p.copyWith(index: p.index.clamp(0, values.length - 1)),
        ]);

  /// Số ô tối đa (vừa bề ngang trang).
  static const int maxLength = 30;

  /// Nhãn con trỏ có sẵn trên thanh nổi.
  static const List<String> pointerLabels = <String>[
    'i',
    'j',
    'k',
    'l',
    'r',
    'mid',
  ];

  static List<CellMark> _fit(List<CellMark>? marks, int n) => [
        for (var i = 0; i < n; i++)
          marks != null && i < marks.length ? marks[i] : CellMark.none,
      ];

  @override
  final double x;
  @override
  final double y;
  @override
  final double cell;
  final List<String> values;
  final List<CellMark> marks;
  final List<SimPointer> pointers;
  @override
  final String name;

  int get length => values.length;

  /// Mép phải hàng ô.
  double get cellRight => cellLeft + cell * length;

  /// Chiều cao dải con trỏ (mũi tên + nhãn), trên và dưới.
  double get pointerBand => cell * 0.9;

  /// Chiều cao dải chỉ số 0, 1, 2... phía trên hàng ô.
  double get indexBand => cell * 0.4;

  /// Dải tên bên trái hàng ô (0 khi không có tên).
  double get nameBand => name.isEmpty
      ? 0
      : cell * (0.4 + 0.25 * (name.length < 8 ? name.length : 8));

  /// Mép trái của hàng ô.
  double get cellLeft => x + nameBand;

  /// Mép trên của hàng ô.
  double get cellTop => y + pointerBand + indexBand;
  double get cellBottom => cellTop + cell;

  @override
  double get width => nameBand + cell * length;

  @override
  double get height => 2 * pointerBand + indexBand + cell;

  @override
  Bounds get bounds => Bounds(x, y, x + width, y + height);

  /// Tâm ngang của ô [i].
  double cellCenterX(int i) => cellLeft + (i + 0.5) * cell;

  SimPointer? pointer(String label) =>
      pointers.where((p) => p.label == label).firstOrNull;

  SimArray copyWith({
    double? x,
    double? y,
    double? cell,
    List<String>? values,
    List<CellMark>? marks,
    List<SimPointer>? pointers,
    String? name,
  }) =>
      SimArray(
        x: x ?? this.x,
        y: y ?? this.y,
        cell: cell ?? this.cell,
        values: values ?? this.values,
        marks: marks ?? this.marks,
        pointers: pointers ?? this.pointers,
        name: name ?? this.name,
      );

  @override
  SimArray withName(String name) => copyWith(name: SimElement.cleanName(name));

  @override
  SimArray moveTo(double x, double y) => copyWith(x: x, y: y);

  @override
  SimArray withCell(double cell) => copyWith(cell: SimElement.clampCell(cell));

  SimArray withValue(int i, String value) =>
      copyWith(values: List<String>.of(values)..[i] = value);

  SimArray withMark(int i, CellMark mark) =>
      copyWith(marks: List<CellMark>.of(marks)..[i] = mark);

  SimArray clearMarks() => copyWith(marks: const <CellMark>[]);

  @override
  List<String> get cellValues => values;

  @override
  List<CellMark> get cellMarks => marks;

  @override
  SimArray withCellValue(int i, String value) => withValue(i, value);

  @override
  SimArray withCellMark(int i, CellMark mark) => withMark(i, mark);

  @override
  SimArray clearCellMarks() => clearMarks();

  /// Thay toàn bộ giá trị (nhập nhanh); giữ màu các ô còn lại, con trỏ kẹp
  /// vào mảng mới.
  SimArray withValues(List<String> next) {
    final v = next.isEmpty ? const <String>[''] : next.take(maxLength).toList();
    return copyWith(values: v);
  }

  /// Thêm 1 ô cuối (giá trị [value]).
  SimArray append([String value = '']) =>
      length >= maxLength ? this : copyWith(values: [...values, value]);

  /// Bớt ô cuối (luôn giữ ít nhất 1 ô).
  SimArray removeLast() =>
      length <= 1 ? this : copyWith(values: values.sublist(0, length - 1));

  /// Bật / tắt con trỏ [label]: chưa có → thêm tại ô [at] (phía dưới);
  /// có rồi → bỏ.
  SimArray togglePointer(String label, {int at = 0}) => pointer(label) == null
      ? copyWith(pointers: [
          ...pointers,
          SimPointer(label, at.clamp(0, length - 1)),
        ])
      : copyWith(pointers: [
          for (final p in pointers)
            if (p.label != label) p,
        ]);

  /// Dời con trỏ [label] tới ô [index].
  SimArray movePointer(String label, int index) => copyWith(pointers: [
        for (final p in pointers)
          p.label == label ? p.copyWith(index: index.clamp(0, length - 1)) : p,
      ]);

  /// Lật con trỏ [label] lên trên / xuống dưới mảng.
  SimArray flipPointer(String label) => copyWith(pointers: [
        for (final p in pointers)
          p.label == label ? p.copyWith(above: !p.above) : p,
      ]);
}
