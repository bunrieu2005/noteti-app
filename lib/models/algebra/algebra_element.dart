import '../../geometry/bounds.dart';
import '../element.dart';

/// Gốc chung của các đối tượng Đại số tương tác (sơ đồ cây, bảng chéo,
/// Venn, lưới xúc xắc, đồ thị, bảng biến thiên…). Bất biến.
///
/// - Khung [x], [y], [width], [height] (đơn vị trang). Kéo 8 tay nắm đổi
///   rộng / cao độc lập: bố cục tính lại theo khung, cỡ chữ & độ dày nét
///   tính riêng nên chữ không méo, nét không đổi.
/// - "Ô" (slot) sửa bằng bấm đúp: [slotValue] / [withSlot]. Số hiệu ô do
///   từng loại tự định nghĩa (bố cục ở `geometry/algebra_layout.dart`).
/// - "Vùng" bấm 1 lần để bật / tắt tô màu: [tap].
/// - Luôn vẽ dưới lớp bút (ghi chú tay đè lên được).
abstract class AlgebraElement extends CanvasElement {
  const AlgebraElement({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.color = defaultInk,
  });

  /// Mực mặc định (BoardPalette tự đổi sang trắng ở theme tối).
  static const int defaultInk = 0xFF1F1F1F;

  final double x;
  final double y;
  final double width;
  final double height;

  /// Màu chữ / nét (ARGB).
  @override
  final int color;

  /// Khóa `kind` trong file .noteti — KHÔNG đổi sau khi phát hành.
  String get kind;

  /// Tên hiển thị (thanh nổi, tooltip).
  String get title;

  /// Kéo tay nắm luôn giữ tỉ lệ khung (nhân vật…); cạnh cũng co giãn đều.
  bool get lockAspect => false;

  double get minWidth => 120;
  double get minHeight => 70;

  double get right => x + width;
  double get bottom => y + height;

  @override
  Bounds get bounds => Bounds(x, y, x + width, y + height);

  bool contains(double px, double py) =>
      px >= x && px <= x + width && py >= y && py <= y + height;

  /// Bản sao với khung mới (đã kẹp cỡ tối thiểu ở nơi gọi).
  AlgebraElement withFrame(double x, double y, double width, double height);

  AlgebraElement moveTo(double nx, double ny) =>
      withFrame(nx, ny, width, height);

  AlgebraElement withColor(int color);

  /// Giá trị ô [slot] để sửa; null = ô không sửa được (tự tính...).
  String? slotValue(int slot) => null;

  /// Bản sao đã ghi [value] vào ô [slot].
  AlgebraElement withSlot(int slot, String value) => this;

  /// Bấm 1 lần vào vùng [region] (bật / tắt tô, đổi dấu…).
  AlgebraElement tap(int region) => this;
}

/// Gõ nhanh gạch trên: `~A` hoặc `!A` → `A̅` (biến cố đối), áp cho mọi
/// chữ cái đứng sau dấu ~ / !.
String normalizeEventLabel(String s) => s.trim().replaceAllMapped(
      RegExp(r'[~!](\p{L})', unicode: true),
      (m) => '${m[1]}\u0304',
    );

/// Đổi phần tử thứ [i] của danh sách (bất biến).
List<T> replaced<T>(List<T> list, int i, T value) =>
    List<T>.of(list)..[i] = value;
