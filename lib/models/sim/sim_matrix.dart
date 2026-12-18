import '../../geometry/bounds.dart';
import 'sim_element.dart';

/// Mảng 2 chiều / bảng Quy hoạch động: R hàng × C cột, chỉ số hàng ở bên
/// trái, chỉ số cột ở phía trên; mỗi ô có giá trị và màu nền.
///
/// Giá trị / màu lưu theo hàng (row-major): ô (r, c) ở vị trí r × cols + c.
class SimMatrix extends SimElement {
  SimMatrix({
    required this.x,
    required this.y,
    required this.rows,
    required this.cols,
    this.cell = SimElement.defaultCell,
    List<String>? values,
    List<CellMark>? marks,
    this.name = '',
  })  : assert(rows >= 1 && cols >= 1, 'Bảng cần ít nhất 1×1'),
        values = List<String>.unmodifiable([
          for (var i = 0; i < rows * cols; i++)
            values != null && i < values.length ? values[i] : '',
        ]),
        marks = List<CellMark>.unmodifiable([
          for (var i = 0; i < rows * cols; i++)
            marks != null && i < marks.length ? marks[i] : CellMark.none,
        ]);

  /// Kích thước tối đa (gọn trong một trang).
  static const int maxRows = 12;
  static const int maxCols = 12;

  @override
  final double x;
  @override
  final double y;
  @override
  final double cell;
  final int rows;
  final int cols;
  final List<String> values;
  final List<CellMark> marks;
  @override
  final String name;

  /// Bề rộng cột chỉ số hàng (bên trái).
  double get rowBand => cell * 0.6;

  /// Chiều cao hàng chỉ số cột (phía trên).
  double get colBand => cell * 0.45;

  double get gridLeft => x + rowBand;
  double get gridTop => top + colBand;

  @override
  double get width => rowBand + cols * cell;

  @override
  double get height => titleBand + colBand + rows * cell;

  @override
  Bounds get bounds => Bounds(x, y, x + width, y + height);

  int indexOf(int r, int c) => r * cols + c;
  String valueAt(int r, int c) => values[indexOf(r, c)];
  CellMark markAt(int r, int c) => marks[indexOf(r, c)];

  SimMatrix copyWith({
    double? x,
    double? y,
    double? cell,
    List<String>? values,
    List<CellMark>? marks,
    String? name,
  }) =>
      SimMatrix(
        x: x ?? this.x,
        y: y ?? this.y,
        rows: rows,
        cols: cols,
        cell: cell ?? this.cell,
        values: values ?? this.values,
        marks: marks ?? this.marks,
        name: name ?? this.name,
      );

  @override
  SimMatrix withName(String name) => copyWith(name: SimElement.cleanName(name));

  @override
  SimMatrix moveTo(double x, double y) => copyWith(x: x, y: y);

  @override
  SimMatrix withCell(double cell) => copyWith(cell: SimElement.clampCell(cell));

  SimMatrix withValue(int i, String value) =>
      copyWith(values: List<String>.of(values)..[i] = value);

  SimMatrix withMark(int i, CellMark mark) =>
      copyWith(marks: List<CellMark>.of(marks)..[i] = mark);

  SimMatrix clearMarks() => copyWith(marks: const <CellMark>[]);

  @override
  List<String> get cellValues => values;

  @override
  List<CellMark> get cellMarks => marks;

  @override
  SimMatrix withCellValue(int i, String value) => withValue(i, value);

  @override
  SimMatrix withCellMark(int i, CellMark mark) => withMark(i, mark);

  @override
  SimMatrix clearCellMarks() => clearMarks();

  /// Đổi số hàng / cột, giữ giá trị & màu các ô còn nằm trong bảng.
  SimMatrix resized(int rows, int cols) {
    final r = rows.clamp(1, maxRows);
    final c = cols.clamp(1, maxCols);
    if (r == this.rows && c == this.cols) return this;
    return SimMatrix(
      x: x,
      y: y,
      rows: r,
      cols: c,
      cell: cell,
      name: name,
      values: [
        for (var i = 0; i < r; i++)
          for (var j = 0; j < c; j++)
            i < this.rows && j < this.cols ? valueAt(i, j) : '',
      ],
      marks: [
        for (var i = 0; i < r; i++)
          for (var j = 0; j < c; j++)
            i < this.rows && j < this.cols ? markAt(i, j) : CellMark.none,
      ],
    );
  }
}
