import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import '../models/element.dart';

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

/// Chiều cao tự giãn của trang: nội dung (nét, đối tượng) vượt mép dưới
/// trang chuẩn → trang dài thêm theo bậc [growStep] (4 ô lưới), tối đa
/// [maxHeight]. Xóa / Undo nội dung → trang tự co lại. Không lưu vào file:
/// luôn tính lại từ nội dung.
abstract final class PageGrowth {
  /// Một bậc giãn = 4 ô lưới (4 × 28).
  static const double growStep = 112;

  /// Lề chừa dưới nội dung khi đã giãn.
  static const double margin = 28;

  /// Nội dung lố mép dưới ít hơn ngần này (nét bút chạm mép) → không giãn.
  static const double tolerance = 8;

  /// Trang dài nhất = 5 trang chuẩn.
  static const double maxHeight = PageLayout.pageHeight * 5;

  /// Chiều cao trang có nội dung xuống tới [contentBottom] (tọa độ trang).
  static double heightFor(double contentBottom) {
    const base = PageLayout.pageHeight;
    if (contentBottom <= base + tolerance) return base;
    final extra = contentBottom + margin - base;
    return math.min(maxHeight, base + (extra / growStep).ceil() * growStep);
  }

  /// Chiều cao trang chứa [elements].
  static double heightOf(Iterable<CanvasElement> elements) {
    var bottom = 0.0;
    for (final e in elements) {
      final b = e.bounds.bottom;
      if (b > bottom) bottom = b;
    }
    return heightFor(bottom);
  }
}

/// Dải trang với chiều cao riêng từng trang (xem [PageGrowth]), xếp dọc cách
/// nhau [PageLayout.gap]. Bất biến; mọi tọa độ "tài liệu" như [PageLayout].
class PageStack {
  PageStack(List<double> heights)
      : heights = List<double>.unmodifiable(
            heights.isEmpty ? const [PageLayout.pageHeight] : heights) {
    var y = 0.0;
    for (final h in this.heights) {
      _tops.add(y);
      y += h + PageLayout.gap;
    }
  }

  /// [count] trang chuẩn.
  factory PageStack.uniform(int count) =>
      PageStack(List<double>.filled(math.max(1, count), PageLayout.pageHeight));

  final List<double> heights;
  final List<double> _tops = <double>[];

  int get count => heights.length;

  double height(int index) => heights[index];
  double top(int index) => _tops[index];

  Offset origin(int index) => Offset(0, _tops[index]);

  Rect pageRect(int index) =>
      Rect.fromLTWH(0, _tops[index], PageLayout.pageWidth, heights[index]);

  /// Khung trang [index] trong tọa độ của chính nó.
  Rect localRect(int index) =>
      Rect.fromLTWH(0, 0, PageLayout.pageWidth, heights[index]);

  double get contentHeight => _tops.last + heights.last;

  /// Trang có đáy (kể cả nửa khe dưới) nằm dưới [docY] đầu tiên.
  int _firstEndingBelow(double docY, double slack) {
    var lo = 0, hi = count - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_tops[mid] + heights[mid] + slack < docY) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /// Trang chứa điểm [doc], hoặc null nếu ở khe giữa / ngoài trang.
  int? pageAt(Offset doc) {
    if (doc.dx < 0 || doc.dx > PageLayout.pageWidth || doc.dy < 0) {
      return null;
    }
    final i = _firstEndingBelow(doc.dy, 0);
    return doc.dy >= _tops[i] && doc.dy <= _tops[i] + heights[i] ? i : null;
  }

  /// Trang gần tung độ [docY] nhất (kể cả khi rơi vào khe).
  int nearestPage(double docY) => _firstEndingBelow(docY, PageLayout.gap / 2);

  /// Các trang giao với vùng [visible].
  Iterable<int> visiblePages(Rect visible) sync* {
    if (visible.bottom < 0) return;
    for (var i = _firstEndingBelow(visible.top, 0); i < count; i++) {
      if (_tops[i] > visible.bottom) return;
      yield i;
    }
  }

  bool sameHeights(List<double> other) {
    if (other.length != heights.length) return false;
    for (var i = 0; i < other.length; i++) {
      if (other[i] != heights[i]) return false;
    }
    return true;
  }
}
