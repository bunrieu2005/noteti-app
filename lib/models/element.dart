import '../geometry/bounds.dart';

/// Gốc chung của mọi đối tượng trên bảng (nét, hình, chữ). Bất biến.
abstract class CanvasElement {
  const CanvasElement();

  /// Khung bao trong tọa độ bảng (world), đã tính cả độ dày nét.
  Bounds get bounds;

  /// Màu ARGB 32-bit.
  int get color;
}
