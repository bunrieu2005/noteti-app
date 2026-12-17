/// Một điểm của nét vẽ, tọa độ theo hệ canvas (logical px).
///
/// [pressure] đã chuẩn hóa về [0, 1]. Thiết bị không có lực nhấn dùng 0.5.
class StrokePoint {
  const StrokePoint(this.x, this.y, [this.pressure = 0.5]);

  final double x;
  final double y;
  final double pressure;

  @override
  String toString() => 'StrokePoint($x, $y, p=$pressure)';
}
