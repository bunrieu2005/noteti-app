import 'dart:typed_data';

import '../geometry/bounds.dart';
import 'element.dart';

/// Ảnh dán / chèn vào trang (đề bài chụp màn hình...). Bất biến.
///
/// - [x], [y], [width], [height]: khung ảnh theo tọa độ trang; tỉ lệ
///   [width] / [height] luôn bằng tỉ lệ ảnh gốc (đổi cỡ giữ nguyên tỉ lệ).
/// - [bytes]: dữ liệu ảnh đã mã hóa (PNG / JPEG / WebP).
/// - [imageId]: khóa của dữ liệu ảnh — các bản sao khi di chuyển / đổi cỡ
///   (lịch sử Undo) dùng chung [imageId] và [bytes], nên không tốn thêm bộ
///   nhớ; cũng là khóa cache giải mã và khóa bảng ảnh trong file .noteti.
///
/// - [quarterTurns]: số lần xoay 90° theo chiều kim đồng hồ (0..3); khung
///   [width] × [height] là khung SAU khi xoay.
///
/// Ảnh luôn được vẽ dưới mọi loại phần tử khác (xem [ElementRenderer]).
class ImageElement extends CanvasElement {
  ImageElement({
    required this.imageId,
    required this.bytes,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.quarterTurns = 0,
  });

  /// Cạnh nhỏ nhất khi thu nhỏ (đơn vị trang).
  static const double minSide = 16;

  final String imageId;
  final Uint8List bytes;
  final double x;
  final double y;
  final double width;
  final double height;
  final int quarterTurns;

  /// Ảnh đang xoay ngang ↔ dọc so với ảnh gốc.
  bool get isSideways => quarterTurns.isOdd;

  double get right => x + width;
  double get bottom => y + height;
  double get aspect => width / height;

  @override
  Bounds get bounds => Bounds(x, y, right, bottom);

  /// Ảnh không có màu nét — giá trị này không được dùng khi vẽ.
  @override
  int get color => 0;

  bool contains(double px, double py) =>
      px >= x && px <= right && py >= y && py <= bottom;

  ImageElement copyWith({
    double? x,
    double? y,
    double? width,
    double? height,
    int? quarterTurns,
  }) =>
      ImageElement(
        imageId: imageId,
        bytes: bytes,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        quarterTurns: quarterTurns ?? this.quarterTurns,
      );

  static int _counter = 0;

  /// Id ngắn, đủ duy nhất trong máy (không cần package uuid).
  static String newImageId() =>
      'i${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${(_counter++).toRadixString(36)}';
}
