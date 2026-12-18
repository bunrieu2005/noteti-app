import '../element.dart';

/// Màu trạng thái của một ô / node / đỉnh trong mô phỏng. Tên enum lưu vào
/// file (`"marks"`).
enum CellMark {
  /// Mặc định (nền trắng / nền theme).
  none('Bình thường'),

  /// Vàng pastel — đang xét.
  active('Đang xét'),

  /// Xanh lá pastel — đã chốt / thỏa mãn.
  done('Đã chốt'),

  /// Hồng pastel — loại / lỗi.
  error('Loại / lỗi'),

  /// Xanh dương pastel — đường đi / vết loang (BFS, DFS, QHĐ).
  path('Đường đi');

  const CellMark(this.label);

  final String label;

  /// Màu kế tiếp khi bấm chuột phải (xoay vòng).
  CellMark get next => values[(index + 1) % values.length];

  static CellMark byName(Object? name) =>
      values.where((m) => m.name == name).firstOrNull ?? none;
}

/// Gốc chung của mọi đối tượng mô phỏng cấu trúc dữ liệu. Bất biến.
///
/// [x], [y] là góc trên-trái của khung (gồm cả dải chỉ số / con trỏ);
/// [cell] là cạnh một ô (đơn vị trang) — mọi kích thước khác tính theo nó.
/// Màu nét / nền lấy theo theme (không lưu màu riêng).
abstract class SimElement extends CanvasElement {
  const SimElement();

  double get x;
  double get y;
  double get cell;

  /// Kích thước khung (đơn vị trang).
  double get width;
  double get height;

  /// Cạnh ô nhỏ nhất / lớn nhất khi đổi cỡ.
  static const double minCell = 24;
  static const double maxCell = 120;
  static const double defaultCell = 56;

  @override
  int get color => 0;

  /// Bản sao dời tới góc trên-trái ([x], [y]).
  SimElement moveTo(double x, double y);

  /// Bản sao với cạnh ô [cell] (đã kẹp [minCell]–[maxCell]), giữ góc
  /// trên-trái.
  SimElement withCell(double cell);

  bool contains(double px, double py) =>
      px >= x && px <= x + width && py >= y && py <= y + height;

  /// Kẹp cạnh ô vào khoảng cho phép.
  static double clampCell(double cell) =>
      cell.clamp(minCell, maxCell).toDouble();
}

/// Tách chuỗi nhập nhanh kiểu `"5, 2, 9, 1, 7"`, `"[5 2 9]"`, `"a; b; c"`
/// thành danh sách giá trị (bỏ ngoặc và phần tử rỗng).
List<String> parseSimValues(String text) {
  var s = text.trim();
  if (s.length >= 2 &&
      ((s.startsWith('[') && s.endsWith(']')) ||
          (s.startsWith('{') && s.endsWith('}')) ||
          (s.startsWith('(') && s.endsWith(')')))) {
    s = s.substring(1, s.length - 1);
  }
  final parts = s.contains(RegExp(r'[,;]'))
      ? s.split(RegExp(r'[,;]'))
      : s.split(RegExp(r'\s+'));
  return [
    for (final p in parts)
      if (p.trim().isNotEmpty) p.trim(),
  ];
}
