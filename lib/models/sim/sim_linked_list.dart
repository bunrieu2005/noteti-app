import '../../geometry/bounds.dart';
import 'sim_element.dart';

/// Danh sách liên kết đơn: `head → [data | •] → [data | •] → … → NULL`.
///
/// Mỗi hàng tối đa [perRow] node; dài hơn thì xuống hàng, mũi tên vòng từ
/// cuối hàng trên về đầu hàng dưới. Bố cục: dải nhãn `head` ([topBand]) rồi
/// các hàng node ([nodeHeight], cách nhau [rowGap]).
class SimLinkedList extends SimElement {
  SimLinkedList({
    required this.x,
    required this.y,
    required List<String> values,
    this.cell = SimElement.defaultCell,
    List<CellMark>? marks,
    this.name = '',
  })  : values = List<String>.unmodifiable(values.take(maxLength)),
        marks = List<CellMark>.unmodifiable([
          for (var i = 0; i < values.length && i < maxLength; i++)
            marks != null && i < marks.length ? marks[i] : CellMark.none,
        ]);

  static const int perRow = 5;
  static const int maxLength = 15;

  @override
  final double x;
  @override
  final double y;
  @override
  final double cell;
  final List<String> values;
  final List<CellMark> marks;
  @override
  final String name;

  int get length => values.length;
  bool get isEmpty => values.isEmpty;
  bool get isFull => values.length >= maxLength;

  double get topBand => cell * 0.9;
  double get dataWidth => cell * 1.1;
  double get pointerWidth => cell * 0.55;
  double get nodeWidth => dataWidth + pointerWidth;
  double get nodeHeight => cell * 0.8;

  /// Khoảng giữa 2 node cạnh nhau (chỗ vẽ mũi tên).
  double get gap => cell * 0.85;
  double get rowGap => cell * 0.8;

  /// Chỗ chữ NULL sau node cuối.
  double get nullWidth => cell * 1.4;

  int get rows => length == 0 ? 1 : (length + perRow - 1) ~/ perRow;
  int get columns => length == 0 ? 1 : (length < perRow ? length : perRow);

  /// Góc trên-trái của "ô" thứ [i] (i = [length] → vị trí chữ NULL).
  ({double left, double top}) slot(int i) {
    final row = i == length && i > 0 ? (i - 1) ~/ perRow : i ~/ perRow;
    final col = i == length && i > 0 ? (i - 1) % perRow + 1 : i % perRow;
    return (
      left: x + col * (nodeWidth + gap),
      top: top + topBand + row * (nodeHeight + rowGap),
    );
  }

  @override
  double get width => columns * (nodeWidth + gap) + nullWidth;

  @override
  double get height =>
      titleBand +
      topBand +
      rows * nodeHeight +
      (rows - 1) * rowGap +
      cell * 0.1;

  @override
  Bounds get bounds => Bounds(x, y, x + width, y + height);

  @override
  List<String> get cellValues => values;

  @override
  List<CellMark> get cellMarks => marks;

  SimLinkedList copyWith({
    double? x,
    double? y,
    double? cell,
    List<String>? values,
    List<CellMark>? marks,
    String? name,
  }) =>
      SimLinkedList(
        x: x ?? this.x,
        y: y ?? this.y,
        cell: cell ?? this.cell,
        values: values ?? this.values,
        marks: marks ?? this.marks,
        name: name ?? this.name,
      );

  @override
  SimLinkedList withName(String name) =>
      copyWith(name: SimElement.cleanName(name));

  /// Chèn node [value] vào vị trí [index] (0 = đầu danh sách).
  SimLinkedList insertAt(int index, String value) {
    if (isFull) return this;
    final i = index.clamp(0, length);
    return copyWith(
      values: [...values]..insert(i, value),
      marks: [...marks]..insert(i, CellMark.none),
    );
  }

  /// Xóa node tại [index].
  SimLinkedList removeAt(int index) {
    if (index < 0 || index >= length) return this;
    return copyWith(
      values: [...values]..removeAt(index),
      marks: [...marks]..removeAt(index),
    );
  }

  @override
  SimLinkedList moveTo(double x, double y) => copyWith(x: x, y: y);

  @override
  SimLinkedList withCell(double cell) =>
      copyWith(cell: SimElement.clampCell(cell));

  @override
  SimLinkedList withCellValue(int i, String value) =>
      copyWith(values: List<String>.of(values)..[i] = value);

  @override
  SimLinkedList withCellMark(int i, CellMark mark) =>
      copyWith(marks: List<CellMark>.of(marks)..[i] = mark);

  @override
  SimLinkedList clearCellMarks() => copyWith(marks: const <CellMark>[]);
}
