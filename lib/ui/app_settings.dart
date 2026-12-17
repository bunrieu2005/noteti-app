import 'package:flutter/foundation.dart';

enum BoardBackground { plain, dots, squares }

/// Cài đặt giao diện của phiên làm việc (chưa lưu ra file ở mốc này).
class AppSettings extends ChangeNotifier {
  bool _dark = false;
  BoardBackground _background = BoardBackground.dots;

  bool get dark => _dark;
  BoardBackground get background => _background;

  void toggleDark() {
    _dark = !_dark;
    notifyListeners();
  }

  /// Trơn → chấm → ô vuông → trơn...
  void cycleBackground() {
    const values = BoardBackground.values;
    _background = values[(_background.index + 1) % values.length];
    notifyListeners();
  }
}
