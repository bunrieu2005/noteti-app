import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

/// Bố cục cuốn vở: các trang cùng kích thước cố định xếp dọc, cách nhau [gap].
///
/// Tọa độ "tài liệu" (document) = tọa độ của cả dải trang. Mỗi phần tử lưu
/// theo tọa độ trong trang của nó: điểm trong trang i = điểm tài liệu − [origin].
abstract final class PageLayout {
  static const double pageWidth = 1280;

  /// Khung 16:9 (720) dài thêm 2 ô lưới (2 × 28).
  static const double pageHeight = 776;

  /// Khe mỏng giữa 2 trang (đơn vị trang ≈ 6–12px trên màn hình ở mức
  /// "vừa trang"): trang liền mạch như cuốn vở, viền + bóng vẫn tách bạch
  /// (trang dưới vẽ đè lên phần bóng tràn của trang trên).
  static const double gap = 8;
  static const double stride = pageHeight + gap;

  /// Góc trên-trái của trang [index] trong tọa độ tài liệu.
  static Offset origin(int index) => Offset(0, index * stride);

  static Rect pageRect(int index) =>
      Rect.fromLTWH(0, index * stride, pageWidth, pageHeight);

  /// Khung một trang trong tọa độ của chính nó.
  static const Rect localPageRect = Rect.fromLTWH(0, 0, pageWidth, pageHeight);

  /// Chiều cao toàn bộ dải [count] trang.
  static double contentHeight(int count) => math.max(1, count) * stride - gap;

  /// Trang chứa điểm [doc], hoặc null nếu điểm nằm ở khe giữa / ngoài trang.
  static int? pageAt(Offset doc, int count) {
    if (doc.dx < 0 || doc.dx > pageWidth || doc.dy < 0) return null;
    final i = (doc.dy / stride).floor();
    if (i >= count) return null;
    return doc.dy - i * stride <= pageHeight ? i : null;
  }

  /// Trang gần tung độ [docY] nhất (kể cả khi [docY] rơi vào khe).
  static int nearestPage(double docY, int count) =>
      ((docY + gap / 2) / stride).floor().clamp(0, math.max(0, count - 1));

  /// Các trang giao với vùng [visible] (tọa độ tài liệu).
  static Iterable<int> visiblePages(Rect visible, int count) sync* {
    if (count <= 0) return;
    final first = math.max(0, (visible.top / stride).floor());
    final last = math.min(count - 1, (visible.bottom / stride).floor());
    for (var i = first; i <= last; i++) {
      yield i;
    }
  }
}
