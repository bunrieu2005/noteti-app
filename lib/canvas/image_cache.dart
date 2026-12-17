import 'dart:async';
import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../models/image_element.dart';

/// Cache ảnh đã giải mã ([ui.Image]) theo [ImageElement.imageId].
///
/// - Mỗi ảnh chỉ giải mã 1 lần; cuộn trang / vẽ nét đè lên chỉ dùng lại
///   [ui.Image] có sẵn, không giải mã lại theo frame.
/// - Painter gọi [get] (đồng bộ): có sẵn → trả về; chưa có → bắt đầu giải mã
///   nền và trả về null (vẽ ô chờ). Giải mã xong → [decoded] tăng 1 → các
///   painter đang nghe vẽ lại đúng 1 lần.
/// - Giới hạn [maxBytes] RAM: vượt thì bỏ ảnh lâu không dùng nhất (LRU). Bỏ
///   khỏi cache an toàn kể cả khi layer cũ còn giữ ảnh (engine tự đếm tham
///   chiếu); lần vẽ sau sẽ giải mã lại.
abstract final class ImageDecodeCache {
  /// ~256 MB RGBA ≈ 30 ảnh chụp màn hình Full HD.
  static int maxBytes = 256 << 20;

  static final LinkedHashMap<String, ui.Image> _images =
      LinkedHashMap<String, ui.Image>();
  static final Map<String, Future<ui.Image?>> _pending =
      <String, Future<ui.Image?>>{};
  static final Set<String> _failed = <String>{};
  static int _bytes = 0;

  /// Tăng mỗi khi có ảnh giải mã xong.
  static final ValueNotifier<int> decoded = ValueNotifier<int>(0);

  /// Ảnh đã giải mã, hoặc null (đang giải mã / lỗi) — không bao giờ chặn.
  static ui.Image? get(ImageElement e) {
    final image = _images.remove(e.imageId);
    if (image != null) {
      _images[e.imageId] = image; // đánh dấu vừa dùng (LRU)
      return image;
    }
    if (!_failed.contains(e.imageId)) unawaited(load(e));
    return null;
  }

  /// Chờ giải mã xong (dùng khi xuất PNG). Null nếu dữ liệu ảnh hỏng.
  static Future<ui.Image?> load(ImageElement e) {
    final cached = _images[e.imageId];
    if (cached != null) return SynchronousFuture<ui.Image?>(cached);
    return _pending[e.imageId] ??= _decode(e.imageId, e.bytes);
  }

  /// Đưa sẵn ảnh vừa giải mã lúc chèn vào cache (khỏi giải mã lần 2).
  /// Cache sở hữu [image] từ đây.
  static void put(String imageId, ui.Image image) {
    final old = _images.remove(imageId);
    if (old != null) {
      _bytes -= _sizeOf(old);
      old.dispose();
    }
    _insert(imageId, image);
    decoded.value++;
  }

  static Future<ui.Image?> _decode(String imageId, Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      _insert(imageId, frame.image);
      return frame.image;
    } catch (e) {
      debugPrint('noteti: không giải mã được ảnh $imageId: $e');
      _failed.add(imageId);
      return null;
    } finally {
      _pending.remove(imageId);
      decoded.value++;
    }
  }

  static void _insert(String imageId, ui.Image image) {
    _images[imageId] = image;
    _bytes += _sizeOf(image);
    // Bỏ ảnh cũ nhất cho tới khi vừa ngân sách (luôn giữ ảnh vừa thêm).
    while (_bytes > maxBytes && _images.length > 1) {
      final oldest = _images.keys.first;
      final evicted = _images.remove(oldest)!;
      _bytes -= _sizeOf(evicted);
      evicted.dispose();
    }
  }

  static int _sizeOf(ui.Image image) => image.width * image.height * 4;

  /// Xóa sạch cache (test).
  @visibleForTesting
  static void clear() {
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
    _pending.clear();
    _failed.clear();
    _bytes = 0;
  }
}
