import '../../geometry/bounds.dart';
import 'sim_element.dart';

/// Biến của thuật toán (vd: `sum`, `max`, `ans`) — đối tượng độc lập trên
/// bảng, kéo đặt ở đâu cũng được: vẽ `tên =` rồi ô vuông chứa giá trị.
///
/// Tên biến là [name]; giá trị sửa bằng bấm đúp ô (1 bước Undo mỗi lần),
/// chuột phải ô để tô màu như ô mảng.
class SimVar extends SimElement {
  SimVar({
    required this.x,
    required this.y,
    this.name = '',
    this.value = '',
    this.mark = CellMark.none,
    this.cell = defaultVarCell,
  });

  /// Cạnh ô mặc định (nhỏ hơn ô mảng một chút).
  static const double defaultVarCell = 48;

  @override
  final double x;
  @override
  final double y;
  @override
  final double cell;
  @override
  final String name;
  final String value;
  final CellMark mark;

  /// Tên vẽ cạnh ô, không chiếm dải phía trên.
  @override
  double get titleBand => 0;

  /// Bề ngang nhãn `tên =` bên trái ô (0 khi không tên; ước theo số ký tự).
  double get labelWidth =>
      name.isEmpty ? 0 : cell * (0.22 * (name.length + 2) + 0.12);

  /// Bề ngang ô giá trị: vuông, giá trị dài thì nới ra.
  double get boxWidth {
    final w = cell * (0.26 * value.length + 0.3);
    return w > cell ? w : cell;
  }

  /// Mép trái ô giá trị.
  double get boxLeft => x + labelWidth;

  @override
  double get width => labelWidth + boxWidth;

  @override
  double get height => cell;

  @override
  Bounds get bounds => Bounds(x, y, x + width, y + height);

  SimVar copyWith({
    double? x,
    double? y,
    double? cell,
    String? name,
    String? value,
    CellMark? mark,
  }) =>
      SimVar(
        x: x ?? this.x,
        y: y ?? this.y,
        cell: cell ?? this.cell,
        name: name ?? this.name,
        value: value ?? this.value,
        mark: mark ?? this.mark,
      );

  @override
  SimVar withName(String name) => copyWith(name: SimElement.cleanName(name));

  @override
  SimVar moveTo(double x, double y) => copyWith(x: x, y: y);

  @override
  SimVar withCell(double cell) => copyWith(cell: SimElement.clampCell(cell));

  @override
  List<String> get cellValues => [value];

  @override
  List<CellMark> get cellMarks => [mark];

  @override
  SimVar withCellValue(int i, String value) => copyWith(value: value);

  @override
  SimVar withCellMark(int i, CellMark mark) => copyWith(mark: mark);

  @override
  SimVar clearCellMarks() => copyWith(mark: CellMark.none);
}
