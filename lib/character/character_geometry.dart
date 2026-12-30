/// Không gian thiết kế của nhân vật: khung 100 × 115 (chibi đầu ~45%).
/// Dùng chung cho bộ vẽ và bố cục (ô sửa chữ trên bảng meme…).
library;

abstract final class CharacterGeometry {
  static const double width = 100;
  static const double height = 115;

  /// Tỉ lệ dáng: đầu thu nhỏ quanh cổ, thân nâng lên nhường chỗ cho chân dài.
  static const double headScale = 0.73;
  static const double bodyLift = 17;

  /// Thân trên (áo, tay, đạo cụ) co quanh điểm vai (50, [shoulderY]).
  static const double bodyScale = 0.9;
  static const double shoulderY = 70;

  /// Tung độ trên khung của điểm [y] thuộc hệ thân.
  static double bodyToFrameY(double y) =>
      shoulderY + (y - shoulderY) * bodyScale - bodyLift;

  /// Bảng meme cầm trước bụng (x, y, w, h) — hệ thân.
  static const (double, double, double, double) memeBoard = (16, 76, 68, 30);

  /// Vùng chữ trên bảng meme — hệ thân (bộ vẽ dùng).
  static const (double, double, double, double) memeTextBody = (20, 80, 60, 22);

  /// Vùng chữ trên bảng meme — hệ khung (ô sửa chữ dùng).
  static const (double, double, double, double) memeText = (
    50 + (20 - 50) * bodyScale,
    shoulderY + (80 - shoulderY) * bodyScale - bodyLift,
    60 * bodyScale,
    22 * bodyScale,
  );

  /// Bong bóng thoại (đơn vị thiết kế): thân nhỏ nhất, chỗ cho đuôi, cỡ chữ.
  static const double bubbleWidth = 92;
  static const double bubbleHeight = 37.674;
  static const double bubbleTail = 10.626;
  static const double bubbleFont = 11.3;
  static const double bubbleLineHeight = 1.1;
  static const double bubblePadX = 6;
  static const double bubblePadY = 4.5;

  /// Giới hạn giãn theo chữ: rộng tối đa, số dòng tối đa, số ký tự tối đa.
  static const double bubbleMaxWidth = 172;
  static const int bubbleMaxLines = 5;
  static const int bubbleMaxChars = 140;
  static const double bubbleMaxHeight =
      bubbleFont * bubbleLineHeight * bubbleMaxLines + 2 * bubblePadY;
}
