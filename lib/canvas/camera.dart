import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Camera của bảng vô hạn: screen = world × [scale] + [offset].
class Camera extends ChangeNotifier {
  static const double minScale = 0.1;
  static const double maxScale = 8;

  Offset _offset = Offset.zero;
  double _scale = 1;

  /// Vị trí trên màn hình của gốc tọa độ bảng.
  Offset get offset => _offset;
  double get scale => _scale;

  Offset toWorld(Offset screen) => (screen - _offset) / _scale;
  Offset toScreen(Offset world) => world * _scale + _offset;

  void panBy(Offset screenDelta) {
    if (screenDelta == Offset.zero) return;
    _offset += screenDelta;
    notifyListeners();
  }

  /// Zoom quanh [focal] (tọa độ màn hình) — điểm dưới con trỏ đứng yên.
  void zoomAt(Offset focal, double factor) => _setScale(_scale * factor, focal);

  /// Đưa về 100%, giữ nguyên điểm tại [focal].
  void resetZoom(Offset focal) => _setScale(1, focal);

  void _setScale(double target, Offset focal) {
    final next = target.clamp(minScale, maxScale);
    if (next == _scale) return;
    final world = toWorld(focal);
    _scale = next;
    _offset = focal - world * _scale;
    notifyListeners();
  }
}
