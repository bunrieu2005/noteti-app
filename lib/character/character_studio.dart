/// Trạng thái bảng "Nhân vật" (không modal): mở / đóng, bản nháp đang phối,
/// và đối tượng trên trang đang sửa (nếu mở từ "Sửa nhân vật…").
library;

import 'package:flutter/foundation.dart';

import 'character_spec.dart';
import 'wardrobe.dart';

class CharacterStudio extends ChangeNotifier {
  bool _open = false;
  CharacterSpec _draft = Wardrobe.male.base;

  /// Bộ đang phối dở của từng giới — đổi qua lại Nam / Nữ không mất.
  final Map<Gender, CharacterSpec> _mixes = {};
  int? _editIndex;

  bool get isOpen => _open;
  CharacterSpec get draft => _draft;

  /// Chỉ số phần tử trên trang đang sửa; null = phối mới để chèn.
  int? get editIndex => _editIndex;

  set draft(CharacterSpec value) {
    _mixes[value.gender] = value;
    if (value == _draft) return;
    _draft = value;
    notifyListeners();
  }

  /// Bộ sẽ mặc khi bấm dáng [g]: đang ở giới khác → bộ phối dở gần nhất;
  /// bấm lại dáng đang chọn → về dáng nền.
  CharacterSpec mixFor(Gender g) {
    final spec = g == _draft.gender ? null : _mixes[g];
    return (spec ?? Wardrobe.of(g).base)
        .copyWith(flip: _draft.flip, sticker: _draft.sticker);
  }

  /// Mở để phối nhân vật mới (giữ bản nháp lần trước).
  void openNew() {
    _open = true;
    _editIndex = null;
    notifyListeners();
  }

  /// Mở để sửa nhân vật [index] đang có trên trang.
  void openEdit(int index, CharacterSpec spec) {
    _open = true;
    _editIndex = index;
    _draft = spec;
    _mixes[spec.gender] = spec;
    notifyListeners();
  }

  void toggle() => _open ? close() : openNew();

  void close() {
    if (!_open) return;
    _open = false;
    _editIndex = null;
    notifyListeners();
  }
}
