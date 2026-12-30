/// Nhân vật trang trí ở góc bảng (ngoài trang vở, không in khi xuất trang).
/// Dart thuần; lưu trong phần "settings" của file .noteti.
library;

import 'character_spec.dart';

enum CornerPosition {
  topLeft('top-left', 'Góc trên trái'),
  topRight('top-right', 'Góc trên phải'),
  bottomLeft('bottom-left', 'Góc dưới trái'),
  bottomRight('bottom-right', 'Góc dưới phải');

  const CornerPosition(this.id, this.label);
  final String id;
  final String label;

  bool get isLeft => this == topLeft || this == bottomLeft;
  bool get isTop => this == topLeft || this == topRight;
}

class CornerCharacter {
  const CornerCharacter({
    required this.spec,
    this.position = CornerPosition.bottomRight,
    this.collapsed = false,
    this.visible = true,
  });

  final CharacterSpec spec;
  final CornerPosition position;

  /// Thu gọn thành nút tròn nhỏ (bấm để mở lại).
  final bool collapsed;

  /// Ẩn hẳn (vẫn nhớ nhân vật để bật lại).
  final bool visible;

  CornerCharacter copyWith({
    CharacterSpec? spec,
    CornerPosition? position,
    bool? collapsed,
    bool? visible,
  }) =>
      CornerCharacter(
        spec: spec ?? this.spec,
        position: position ?? this.position,
        collapsed: collapsed ?? this.collapsed,
        visible: visible ?? this.visible,
      );

  Map<String, Object?> toJson() => {
        'spec': spec.toJson(),
        'position': position.id,
        'collapsed': collapsed,
        'visible': visible,
      };

  /// Đọc lỏng tay; không phải object → null.
  static CornerCharacter? fromJson(Object? json) {
    if (json is! Map) return null;
    final pos = json['position'];
    return CornerCharacter(
      spec: CharacterSpec.fromJson(json['spec']),
      position: CornerPosition.values.where((p) => p.id == pos).firstOrNull ??
          CornerPosition.bottomRight,
      collapsed: json['collapsed'] == true,
      visible: json['visible'] != false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CornerCharacter &&
      other.spec == spec &&
      other.position == position &&
      other.collapsed == collapsed &&
      other.visible == visible;

  @override
  int get hashCode => Object.hash(spec, position, collapsed, visible);
}
