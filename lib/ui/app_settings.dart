import 'package:flutter/foundation.dart';

enum BoardBackground { plain, dots, squares }

/// Cài đặt giao diện của phiên làm việc (chưa lưu ra file ở mốc này).
class AppSettings extends ChangeNotifier {
  bool _dark = false;
  BoardBackground _background = BoardBackground.dots;
  bool _showIndices = true;

  bool get dark => _dark;
  BoardBackground get background => _background;

  /// Hiện chỉ số 0, 1, 2... dưới các ô Array.
  bool get showIndices => _showIndices;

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

  void toggleIndices() {
    _showIndices = !_showIndices;
    notifyListeners();
  }
}
