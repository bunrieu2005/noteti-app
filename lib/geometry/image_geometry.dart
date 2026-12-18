import 'dart:math' as math;

/// Khung chữ nhật (x, y, rộng, cao) — tọa độ trang.
typedef BoxRect = ({double x, double y, double width, double height});

/// Khung đặt ảnh mới [pixelWidth] × [pixelHeight] vào trang
/// [pageWidth] × [pageHeight]:
/// - 1 pixel ảnh = 1 đơn vị trang; ảnh to hơn [maxFraction] khung trang thì
///   thu nhỏ đều cho vừa (không bao giờ phóng to);
/// - tâm ảnh đặt tại [centerX], [centerY] (giữa vùng đang nhìn), rồi dịch
///   cho ảnh nằm trọn trong trang.
BoxRect placeImage({
  required double pixelWidth,
  required double pixelHeight,
  required double pageWidth,
  required double pageHeight,
  required double centerX,
  required double centerY,
  double maxFraction = 0.9,
}) {
  final scale = math.min(
    1.0,
    math.min(pageWidth * maxFraction / pixelWidth,
        pageHeight * maxFraction / pixelHeight),
  );
  final w = pixelWidth * scale;
  final h = pixelHeight * scale;
  final double x =
      (centerX - w / 2).clamp(0.0, math.max(0.0, pageWidth - w)).toDouble();
  final double y =
      (centerY - h / 2).clamp(0.0, math.max(0.0, pageHeight - h)).toDouble();
  return (x: x, y: y, width: w, height: h);
}

/// Đổi cỡ khung [box] bằng cách kéo góc [corner] tới ([px], [py]), giữ góc
/// đối diện đứng yên và giữ nguyên tỉ lệ.
///
/// Góc đánh số: 0 = trên trái, 1 = trên phải, 2 = dưới phải, 3 = dưới trái.
/// Cạnh ngắn hơn không nhỏ hơn [minSide].
BoxRect resizeKeepingAspect(
  BoxRect box,
  int corner,
  double px,
  double py, {
  double minSide = 16,
}) {
  final right = corner == 1 || corner == 2;
  final down = corner == 2 || corner == 3;
  // Góc đối diện (cố định).
  final ax = right ? box.x : box.x + box.width;
  final ay = down ? box.y : box.y + box.height;
  // Khoảng kéo theo hướng "ra xa" góc cố định.
  final dx = right ? px - ax : ax - px;
  final dy = down ? py - ay : ay - py;
  final minScale = minSide / math.min(box.width, box.height);
  final scale = math.max(minScale, math.max(dx / box.width, dy / box.height));
  final w = box.width * scale;
  final h = box.height * scale;
  return (
    x: right ? ax : ax - w,
    y: down ? ay : ay - h,
    width: w,
    height: h,
  );
}

/// Góc (0..3, xem [resizeKeepingAspect]) của [box] nằm trong [tolerance]
/// quanh ([px], [py]), hoặc null.
int? cornerAt(BoxRect box, double px, double py, double tolerance) {
  final corners = <(double, double)>[
    (box.x, box.y),
    (box.x + box.width, box.y),
    (box.x + box.width, box.y + box.height),
    (box.x, box.y + box.height),
  ];
  for (var i = 0; i < 4; i++) {
    final (cx, cy) = corners[i];
    if ((px - cx).abs() <= tolerance && (py - cy).abs() <= tolerance) {
      return i;
    }
  }
  return null;
}

/// Đổi cỡ [box] bằng cách dời các cạnh được chọn tới ([px], [py]) — kéo
/// tự do, KHÔNG giữ tỉ lệ (tay nắm cạnh: 1 cạnh; tay nắm góc: 2 cạnh).
///
/// Cạnh đối diện đứng yên; khung không nhỏ hơn [minWidth] × [minHeight] và
/// không bao giờ lật ngược (kéo quá cạnh đối diện thì dừng ở cỡ tối thiểu).
BoxRect resizeEdges(
  BoxRect box,
  double px,
  double py, {
  bool left = false,
  bool right = false,
  bool top = false,
  bool bottom = false,
  double minWidth = 40,
  double minHeight = 40,
}) {
  var l = box.x;
  var t = box.y;
  var r = box.x + box.width;
  var b = box.y + box.height;
  if (left) l = math.min(px, r - minWidth);
  if (right) r = math.max(px, l + minWidth);
  if (top) t = math.min(py, b - minHeight);
  if (bottom) b = math.max(py, t + minHeight);
  return (x: l, y: t, width: r - l, height: b - t);
}
