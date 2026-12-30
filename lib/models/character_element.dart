import '../character/character_geometry.dart';
import '../character/character_spec.dart';
import 'algebra/algebra_element.dart';

/// Nhân vật chibi đặt trên trang: chọn, kéo, đổi cỡ (giữ tỉ lệ), bong bóng
/// thoại ngắn. Dùng chung hạ tầng đối tượng Đại số (Undo, lưu file, xuất
/// PNG, vẽ dưới lớp bút).
///
/// Khung = (dải bong bóng nếu có) + vùng nhân vật tỉ lệ 100 : 115.
class CharacterElement extends AlgebraElement {
  const CharacterElement({
    required super.x,
    required super.y,
    required super.width,
    required super.height,
    required this.spec,
    this.bubble,
    this.bubbleRight = true,
  }) : super(color: AlgebraElement.defaultInk);

  /// Cỡ mặc định khi chèn (bề ngang vùng nhân vật).
  static const double defaultWidth = 180;

  factory CharacterElement.create(CharacterSpec spec,
      {double x = 0, double y = 0, double width = defaultWidth}) {
    return CharacterElement(
      x: x,
      y: y,
      width: width,
      height: width * CharacterGeometry.height / CharacterGeometry.width,
      spec: spec,
    );
  }

  final CharacterSpec spec;

  /// Lời thoại; null = không có bong bóng, '' = bong bóng trống chờ gõ.
  final String? bubble;

  /// Đuôi bong bóng chỉ sang phải (bong bóng lệch trái) hay ngược lại.
  final bool bubbleRight;

  /// Ô sửa: bong bóng, chữ trên bảng meme.
  static const int bubbleSlot = 0;
  static const int memeSlot = 1;

  bool get hasBubble => bubble != null;

  /// Chiều cao vùng nhân vật (không tính bong bóng).
  double get characterHeight =>
      hasBubble ? height / (1 + CharacterGeometry.bubbleRatio) : height;

  @override
  String get kind => 'character';

  @override
  String get title => 'Nhân vật';

  @override
  bool get lockAspect => true;

  @override
  double get minWidth => 50;

  @override
  double get minHeight =>
      50 *
      CharacterGeometry.height /
      CharacterGeometry.width *
      (hasBubble ? 1 + CharacterGeometry.bubbleRatio : 1);

  @override
  String? slotValue(int slot) => switch (slot) {
        bubbleSlot => bubble,
        memeSlot => spec.prop == Prop.memeBoard ? spec.memeText : null,
        _ => null,
      };

  @override
  CharacterElement withSlot(int slot, String value) => switch (slot) {
        bubbleSlot when hasBubble => _copy(bubble: value.trim()),
        memeSlot => _copy(spec: spec.copyWith(memeText: value.trim())),
        _ => this,
      };

  /// Bật / tắt bong bóng: vùng nhân vật giữ nguyên, khung dài lên phía trên.
  CharacterElement withBubble(String? text) {
    if ((text == null) == !hasBubble) {
      return text == null ? this : _copy(bubble: text);
    }
    final band = characterHeight * CharacterGeometry.bubbleRatio;
    if (text == null) {
      return CharacterElement(
        x: x,
        y: y + band,
        width: width,
        height: height - band,
        spec: spec,
        bubbleRight: bubbleRight,
      );
    }
    return CharacterElement(
      x: x,
      y: y - band,
      width: width,
      height: height + band,
      spec: spec,
      bubble: text,
      bubbleRight: bubbleRight,
    );
  }

  CharacterElement withSpec(CharacterSpec value) => _copy(spec: value);

  CharacterElement toggleBubbleSide() => _copy(bubbleRight: !bubbleRight);

  CharacterElement _copy({
    double? x,
    double? y,
    double? width,
    double? height,
    CharacterSpec? spec,
    String? bubble,
    bool? bubbleRight,
  }) =>
      CharacterElement(
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        spec: spec ?? this.spec,
        bubble: bubble ?? this.bubble,
        bubbleRight: bubbleRight ?? this.bubbleRight,
      );

  @override
  CharacterElement withFrame(double x, double y, double width, double height) =>
      _copy(x: x, y: y, width: width, height: height);

  /// Nhân vật giữ màu riêng (không đổi theo màu bút).
  @override
  CharacterElement withColor(int color) => this;
}
