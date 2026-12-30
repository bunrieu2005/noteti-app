/// Mẫu có tên của nhân vật — hiện chỉ còn bản signature (có ảnh PNG vẽ tay).
/// Dáng nền và tủ đồ phối tự do: xem `wardrobe.dart`.
library;

import 'character_spec.dart';

class CharacterPreset {
  const CharacterPreset(this.id, this.name, this.spec, {this.asset});

  /// Id cố định — cũng là tên file PNG đè lên (`assets/characters/<id>.png`).
  final String id;
  final String name;
  final CharacterSpec spec;

  /// Ảnh vẽ tay thay cho bản vẽ code khi spec chưa bị chỉnh.
  final String? asset;
}

abstract final class CharacterPresets {
  static const String assetDir = 'assets/characters/';

  static const CharacterSpec signature =
      CharacterSpec(prop: Prop.pencilNotebook);

  static const List<CharacterPreset> all = [
    CharacterPreset('no-signature', 'Nò signature', signature,
        asset: '${assetDir}no-signature.png'),
  ];

  /// Mẫu có ảnh PNG đè lên mà [spec] trùng khớp hoàn toàn (chưa chỉnh gì).
  /// Lật ngang / tắt viền sticker vẫn dùng ảnh.
  static CharacterPreset? assetMatch(CharacterSpec spec) {
    final plain = spec.copyWith(flip: false, sticker: true);
    for (final p in all) {
      if (p.asset != null && p.spec == plain) return p;
    }
    return null;
  }
}
