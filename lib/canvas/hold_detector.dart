import 'dart:async';
import 'dart:ui' show Offset;

/// Phát hiện "Draw & Hold": con trỏ đứng yên (trong [tolerance] px màn hình)
/// đủ [duration] thì gọi [onHold].
class HoldDetector {
  HoldDetector({
    required this.onHold,
    this.duration = const Duration(milliseconds: 250),
    this.tolerance = 5,
  });

  final void Function() onHold;
  final Duration duration;
  final double tolerance;

  Timer? _timer;
  Offset _anchor = Offset.zero;

  void start(Offset screenPosition) {
    _anchor = screenPosition;
    _arm();
  }

  /// Trả về true nếu con trỏ đã rời khỏi vùng đứng yên (bộ đếm được đặt lại).
  bool move(Offset screenPosition) {
    if ((screenPosition - _anchor).distance <= tolerance) return false;
    _anchor = screenPosition;
    _arm();
    return true;
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void _arm() {
    _timer?.cancel();
    _timer = Timer(duration, () {
      _timer = null;
      onHold();
    });
  }
}
