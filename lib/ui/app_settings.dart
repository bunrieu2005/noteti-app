import 'package:flutter/foundation.dart';

import 'theme/noteti_theme.dart';
import 'theme/themes.dart';

enum BoardBackground { plain, dots, squares }

/// Cài đặt giao diện của phiên làm việc (chưa lưu ra file ở mốc này).
class AppSettings extends ChangeNotifier {
  AppSettings({NotetiThemeData? theme})
      : _theme = theme ?? NotetiThemes.defaultTheme;

  NotetiThemeData _theme;
  BoardBackground _background = BoardBackground.squares;
  bool _showIndices = true;

  NotetiThemeData get theme => _theme;
  bool get dark => _theme.isDark;
  BoardBackground get background => _background;

  /// Hiện chỉ số 0, 1, 2... dưới các ô Array.
  bool get showIndices => _showIndices;

  set theme(NotetiThemeData value) {
    if (identical(_theme, value)) return;
    _theme = value;
    notifyListeners();
  }

  set background(BoardBackground value) {
    if (_background == value) return;
    _background = value;
    notifyListeners();
  }

  /// Trơn → chấm → ô vuông → trơn...
  void cycleBackground() {
    const values = BoardBackground.values;
    background = values[(_background.index + 1) % values.length];
  }

  void toggleIndices() {
    _showIndices = !_showIndices;
    notifyListeners();
  }
}
