/// Cổng mở khóa đồ của Nhân vật — tách riêng để sau này gắn mã code / đăng
/// nhập / trả phí mà KHÔNG phải sửa giao diện.
///
/// Giao diện chỉ hỏi [CharacterGate.isUnlocked] / [CharacterGate.allows]
/// và nghe [CharacterGate] (ChangeNotifier) để vẽ lại ổ khóa.
library;

import 'package:flutter/foundation.dart';

import 'character_spec.dart';

/// Cấu hình chung.
abstract final class CharacterConfig {
  /// `false` (hiện tại): CHƯA bật cơ chế khóa → mọi món mở 100%.
  /// Đổi thành `true` khi có mã code / đăng nhập: món [ItemTier.premium]
  /// cần mở khóa.
  static const bool characterUnlockEnabled = false;
}

/// Id đầy đủ của món đồ trong gate: `nhóm:id` (vd `prop:meme-board`).
String itemKey(CharacterItem item) => '${item.group}:${item.id}';

class CharacterGate extends ChangeNotifier {
  CharacterGate({
    this.lockingEnabled = CharacterConfig.characterUnlockEnabled,
    Set<String>? unlocked,
  }) : _unlocked = unlocked ?? <String>{};

  /// Dùng chung toàn app.
  static final CharacterGate instance = CharacterGate();

  /// Cơ chế khóa có đang bật không (false → mở hết).
  final bool lockingEnabled;

  /// Các món premium đã mở (id đầy đủ, hoặc `*` = mở hết).
  final Set<String> _unlocked;

  bool isUnlocked(CharacterItem item) {
    if (!lockingEnabled || item.tier == ItemTier.free) return true;
    return _unlocked.contains('*') || _unlocked.contains(itemKey(item));
  }

  /// Mọi món của [spec] đều đã mở.
  bool allows(CharacterSpec spec) => spec.items.every(isUnlocked);

  /// Nhập mã mở khóa. Chưa có máy chủ / danh sách mã → luôn false. Sau này
  /// thay phần thân hàm (gọi API, kiểm tra chữ ký…) rồi [unlock].
  Future<bool> redeem(String code) async => false;

  /// Mở khóa các món [keys] (id đầy đủ hoặc `*`).
  void unlock(Iterable<String> keys) {
    final before = _unlocked.length;
    _unlocked.addAll(keys);
    if (_unlocked.length != before) notifyListeners();
  }
}
