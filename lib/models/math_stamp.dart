import '../geometry/bounds.dart';
import 'element.dart';

/// Mẫu hình học chèn từ "Thư viện hình học" (Math Stamps). Bất biến.
///
/// Chỉ lưu id mẫu + khung + kiểu nét; hình vẽ (vector) dựng lại từ
/// [StampCatalog] khi hiển thị, nên file .noteti rất nhỏ.
///
/// - [x], [y], [width], [height]: khung theo tọa độ trang. Rộng / cao đổi
///   được độc lập (kéo cạnh / góc); hình vẽ phủ đúng khung, nét và chữ nhãn
///   không bị méo (xem [StampRenderer]).
/// - [strokeWidth]: độ dày nét chính (đơn vị trang), không đổi khi co giãn.
/// - [showLabels]: hiện tên đỉnh / độ dài / chữ trong bảng.
/// - [showConstruction]: hiện đường phụ (đường cao, đường chéo, ký hiệu góc
///   vuông, vạch bằng nhau, lưới...).
class MathStampElement extends CanvasElement {
  const MathStampElement({
    required this.stampId,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.color,
    required this.strokeWidth,
    this.showLabels = true,
    this.showConstruction = true,
    this.dashed = false,
  });

  /// Cạnh nhỏ nhất khi thu nhỏ / kéo hẹp (đơn vị trang) — hình không bị
  /// bẹp mất hay lật ngược.
  static const double minSide = 40;

  final String stampId;
  final double x;
  final double y;
  final double width;
  final double height;
  @override
  final int color;
  final double strokeWidth;
  final bool showLabels;
  final bool showConstruction;

  /// Vẽ nét chính bằng nét đứt (cạnh khuất, hình phụ...).
  final bool dashed;

  double get right => x + width;
  double get bottom => y + height;

  /// Khung + biên nhỏ cho nhãn đặt sát mép (xuất PNG, cuộn tới nội dung).
  @override
  Bounds get bounds {
    final m = strokeWidth + 0.04 * (width > height ? width : height);
    return Bounds(x - m, y - m, right + m, bottom + m);
  }

  bool contains(double px, double py) =>
      px >= x && px <= right && py >= y && py <= bottom;

  MathStampElement copyWith({
    double? x,
    double? y,
    double? width,
    double? height,
    int? color,
    double? strokeWidth,
    bool? showLabels,
    bool? showConstruction,
    bool? dashed,
  }) =>
      MathStampElement(
        stampId: stampId,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        color: color ?? this.color,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        showLabels: showLabels ?? this.showLabels,
        showConstruction: showConstruction ?? this.showConstruction,
        dashed: dashed ?? this.dashed,
      );
}
