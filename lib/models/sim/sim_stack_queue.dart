import '../../geometry/bounds.dart';
import 'sim_element.dart';

/// Phần chung của ngăn xếp / hàng đợi: danh sách phần tử + màu + giá trị
/// vừa lấy ra ([lastOut], vẽ mờ cạnh miệng ống — lưu trong model nên Undo
/// trả lại đúng).
abstract class SimContainer extends SimElement {
  SimContainer({
    required List<String> items,
    List<CellMark>? marks,
    this.lastOut,
  })  : items = List<String>.unmodifiable(items),
        marks = List<CellMark>.unmodifiable([
          for (var i = 0; i < items.length; i++)
            marks != null && i < marks.length ? marks[i] : CellMark.none,
        ]);

  /// Số phần tử tối đa (gọn trong một trang).
  static const int maxLength = 12;

  /// Số ô trống tối thiểu vẽ sẵn trong ống.
  static const int minSlots = 4;

  final List<String> items;
  final List<CellMark> marks;

  /// Giá trị vừa Pop / Dequeue (null = chưa lấy gì).
  final String? lastOut;

  int get length => items.length;
  bool get isEmpty => items.isEmpty;
  bool get isFull => items.length >= maxLength;

  @override
  List<String> get cellValues => items;

  @override
  List<CellMark> get cellMarks => marks;

  @override
  Bounds get bounds => Bounds(x, y, x + width, y + height);
}

/// Ngăn xếp: ống chữ U dọc (đáy đóng, miệng mở phía trên), phần tử 0 ở
/// đáy, mũi tên `top` chỉ phần tử trên cùng.
///
/// Bố cục ngang: dải nhãn `top` ([leftBand]) | ống ([slotWidth]) | dải chỉ
/// số ([rightBand]). Dọc: dải miệng ống ([topBand], hiện giá trị vừa Pop)
/// rồi các ngăn ([slots] × [slotHeight]).
class SimStack extends SimContainer {
  SimStack({
    required this.x,
    required this.y,
    required super.items,
    this.cell = SimElement.defaultCell,
    super.marks,
    super.lastOut,
    this.name = '',
  });

  @override
  final String name;
  @override
  final double x;
  @override
  final double y;
  @override
  final double cell;

  double get leftBand => cell * 1.4;
  double get rightBand => cell * 0.7;
  double get topBand => cell * 0.9;
  double get slotWidth => cell * 1.6;
  double get slotHeight => cell * 0.72;

  /// Số ngăn vẽ: luôn chừa ít nhất 1 ngăn trống phía trên đỉnh.
  int get slots =>
      length + 1 < SimContainer.minSlots ? SimContainer.minSlots : length + 1;

  double get tubeLeft => x + leftBand;
  double get tubeRight => tubeLeft + slotWidth;
  double get tubeTop => top + topBand;
  double get tubeBottom => tubeTop + slots * slotHeight;

  @override
  double get width => leftBand + slotWidth + rightBand;

  @override
  double get height => titleBand + topBand + slots * slotHeight + cell * 0.12;

  SimStack copyWith({
    double? x,
    double? y,
    double? cell,
    List<String>? items,
    List<CellMark>? marks,
    String? lastOut,
    bool clearLastOut = false,
    String? name,
  }) =>
      SimStack(
        x: x ?? this.x,
        y: y ?? this.y,
        cell: cell ?? this.cell,
        items: items ?? this.items,
        marks: marks ?? this.marks,
        lastOut: clearLastOut ? null : lastOut ?? this.lastOut,
        name: name ?? this.name,
      );

  /// Giữ nguyên đáy ống khi số ngăn đổi (ống mọc lên / thụt xuống).
  SimStack _keepBottom(SimStack next) =>
      next.copyWith(y: y + height - next.height);

  /// Push: thêm [value] lên đỉnh.
  SimStack push(String value) => isFull
      ? this
      : _keepBottom(copyWith(
          items: [...items, value],
          marks: [...marks, CellMark.none],
          clearLastOut: true,
        ));

  /// Pop: lấy phần tử đỉnh ra (hiện mờ ở miệng ống).
  SimStack pop() => isEmpty
      ? this
      : _keepBottom(copyWith(
          items: items.sublist(0, length - 1),
          marks: marks.sublist(0, length - 1),
          lastOut: items.last,
        ));

  @override
  SimStack withName(String name) => copyWith(name: SimElement.cleanName(name));

  @override
  SimStack moveTo(double x, double y) => copyWith(x: x, y: y);

  @override
  SimStack withCell(double cell) => copyWith(cell: SimElement.clampCell(cell));

  @override
  SimStack withCellValue(int i, String value) =>
      copyWith(items: List<String>.of(items)..[i] = value);

  @override
  SimStack withCellMark(int i, CellMark mark) =>
      copyWith(marks: List<CellMark>.of(marks)..[i] = mark);

  @override
  SimStack clearCellMarks() => copyWith(marks: const <CellMark>[]);
}

/// Hàng đợi: ống ngang hở 2 đầu, phần tử 0 là `front` (bên trái), phần tử
/// cuối là `rear`. Enqueue thêm vào sau rear, Dequeue lấy ra ở front.
///
/// Bố cục ngang: dải trái ([leftBand], hiện giá trị vừa Dequeue) | các ngăn
/// ([slots] × [slotWidth]) | dải phải. Dọc: dải nhãn front / rear
/// ([topBand]) | ống ([slotHeight]) | dải chỉ số ([bottomBand]).
class SimQueue extends SimContainer {
  SimQueue({
    required this.x,
    required this.y,
    required super.items,
    this.cell = SimElement.defaultCell,
    super.marks,
    super.lastOut,
    this.name = '',
  });

  @override
  final String name;
  @override
  final double x;
  @override
  final double y;
  @override
  final double cell;

  double get leftBand => cell * 1.4;
  double get rightBand => cell * 0.6;
  double get topBand => cell * 1.0;
  double get bottomBand => cell * 0.45;
  double get slotWidth => cell * 1.1;
  double get slotHeight => cell * 0.9;

  int get slots =>
      length < SimContainer.minSlots + 1 ? SimContainer.minSlots + 1 : length;

  double get tubeLeft => x + leftBand;
  double get tubeRight => tubeLeft + slots * slotWidth;
  double get tubeTop => top + topBand;
  double get tubeBottom => tubeTop + slotHeight;

  @override
  double get width => leftBand + slots * slotWidth + rightBand;

  @override
  double get height => titleBand + topBand + slotHeight + bottomBand;

  SimQueue copyWith({
    double? x,
    double? y,
    double? cell,
    List<String>? items,
    List<CellMark>? marks,
    String? lastOut,
    bool clearLastOut = false,
    String? name,
  }) =>
      SimQueue(
        x: x ?? this.x,
        y: y ?? this.y,
        cell: cell ?? this.cell,
        items: items ?? this.items,
        marks: marks ?? this.marks,
        lastOut: clearLastOut ? null : lastOut ?? this.lastOut,
        name: name ?? this.name,
      );

  /// Enqueue: thêm [value] vào cuối (rear).
  SimQueue enqueue(String value) => isFull
      ? this
      : copyWith(
          items: [...items, value],
          marks: [...marks, CellMark.none],
          clearLastOut: true,
        );

  /// Dequeue: lấy phần tử đầu (front) ra.
  SimQueue dequeue() => isEmpty
      ? this
      : copyWith(
          items: items.sublist(1),
          marks: marks.sublist(1),
          lastOut: items.first,
        );

  @override
  SimQueue withName(String name) => copyWith(name: SimElement.cleanName(name));

  @override
  SimQueue moveTo(double x, double y) => copyWith(x: x, y: y);

  @override
  SimQueue withCell(double cell) => copyWith(cell: SimElement.clampCell(cell));

  @override
  SimQueue withCellValue(int i, String value) =>
      copyWith(items: List<String>.of(items)..[i] = value);

  @override
  SimQueue withCellMark(int i, CellMark mark) =>
      copyWith(marks: List<CellMark>.of(marks)..[i] = mark);

  @override
  SimQueue clearCellMarks() => copyWith(marks: const <CellMark>[]);
}
