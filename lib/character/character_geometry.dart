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

  /// Dải bong bóng thoại phía trên nhân vật, tính theo chiều cao nhân vật.
  static const double bubbleRatio = 0.42;
}
