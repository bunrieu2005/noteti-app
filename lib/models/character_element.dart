import 'dart:math' as math;

import '../character/character_geometry.dart';
import '../character/character_spec.dart';
import 'algebra/algebra_element.dart';
import 'text_node.dart';

/// Nhân vật chibi đặt trên trang: chọn, kéo, đổi cỡ (giữ tỉ lệ), bong bóng
/// thoại ngắn. Dùng chung hạ tầng đối tượng Đại số (Undo, lưu file, xuất
/// PNG, vẽ dưới lớp bút).
///
/// Khung = (dải bong bóng nếu có) + vùng nhân vật tỉ lệ 100 : 115. Bong
/// bóng giãn theo chữ, có thể rộng hơn nhân vật → khung rộng ra theo.
class CharacterElement extends AlgebraElement {
  const CharacterElement({
    required super.x,
    required super.y,
    required super.width,
    required super.height,
    required this.spec,
    this.bubble,
    this.bubbleRight = true,
    this.bubbleWidth = CharacterGeometry.bubbleWidth,
    this.bubbleHeight = CharacterGeometry.bubbleHeight,
    this.bubbleFont = TextFont.hand,
  }) : super(color: AlgebraElement.defaultInk);

  /// Cỡ mặc định khi chèn (bề ngang vùng nhân vật).
  static const double defaultWidth = 100;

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

  /// Cỡ thân bong bóng (đơn vị thiết kế, nhân vật rộng 100) — đo theo chữ.
  final double bubbleWidth;
  final double bubbleHeight;

  /// Kiểu chữ trong bong bóng.
  final TextFont bubbleFont;

  /// Ô sửa: bong bóng, chữ trên bảng meme.
  static const int bubbleSlot = 0;
  static const int memeSlot = 1;

  bool get hasBubble => bubble != null;

  /// Chiều cao vùng nhân vật (không tính bong bóng).
  double get characterHeight =>
      height * CharacterGeometry.height / _frameUnits.$2;

  /// Bề ngang và mép trái vùng nhân vật trong khung.
  double get characterWidth => width * CharacterGeometry.width / _frameUnits.$1;
  double get characterX => x + _leftUnits * width / _frameUnits.$1;

  /// Mép trái thân bong bóng so với mép trái nhân vật (đơn vị thiết kế).
  /// Phần giãn thêm dồn về phía ngược với đuôi.
  double get bubbleLeft {
    final extra = bubbleWidth - CharacterGeometry.bubbleWidth;
    return bubbleRight
        ? -extra * _growBias
        : CharacterGeometry.width -
            CharacterGeometry.bubbleWidth -
            extra * (1 - _growBias);
  }

  static const double _growBias = 0.7;

  double get _leftUnits => hasBubble ? math.max(0, -bubbleLeft) : 0;

  /// Khung tính theo đơn vị thiết kế (rộng, cao).
  (double, double) get _frameUnits => hasBubble
      ? (
          _leftUnits +
              math.max(CharacterGeometry.width, bubbleLeft + bubbleWidth),
          CharacterGeometry.height + bubbleHeight + CharacterGeometry.bubbleTail
        )
      : (CharacterGeometry.width, CharacterGeometry.height);

  /// Bong bóng rộng nhất để khung không quá [frameWidth] (đơn vị trang).
  double maxBubbleWidth(double frameWidth) {
    const base = CharacterGeometry.bubbleWidth;
    final room = frameWidth / characterWidth * CharacterGeometry.width;
    final extra =
        math.min((room - CharacterGeometry.width) / _growBias, room - base);
    return (base + extra).clamp(base, CharacterGeometry.bubbleMaxWidth);
  }

  @override
  String get kind => 'character';

  @override
  String get title => 'Nhân vật';

  @override
  bool get lockAspect => true;

  @override
  double get minWidth => 50 * _frameUnits.$1 / CharacterGeometry.width;

  @override
  double get minHeight => 50 * _frameUnits.$2 / CharacterGeometry.width;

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
    if (text != null && hasBubble) return _copy(bubble: text);
    if (text == null && !hasBubble) return this;
    return _around(CharacterElement(
      x: x,
      y: y,
      width: width,
      height: height,
      spec: spec,
      bubble: text,
      bubbleRight: bubbleRight,
      bubbleFont: bubbleFont,
    ));
  }

  /// Đổi lời thoại + kiểu chữ + cỡ thân đã đo; nhân vật đứng yên.
  CharacterElement withBubbleLayout(
          String text, TextFont font, double width, double height) =>
      _around(_copy(
        bubble: text,
        bubbleFont: font,
        bubbleWidth: width,
        bubbleHeight: height,
      ));

  /// [next] với khung tính lại sao cho vùng nhân vật trùng vùng hiện tại.
  CharacterElement _around(CharacterElement next) {
    final ux = characterWidth / CharacterGeometry.width;
    final uy = characterHeight / CharacterGeometry.height;
    final (w, h) = next._frameUnits;
    return next.withFrame(
        characterX - next._leftUnits * ux, bottom - h * uy, w * ux, h * uy);
  }

  CharacterElement withSpec(CharacterSpec value) => _copy(spec: value);

  CharacterElement toggleBubbleSide() =>
      _around(_copy(bubbleRight: !bubbleRight));

  CharacterElement _copy({
    double? x,
    double? y,
    double? width,
    double? height,
    CharacterSpec? spec,
    String? bubble,
    bool? bubbleRight,
    double? bubbleWidth,
    double? bubbleHeight,
    TextFont? bubbleFont,
  }) =>
      CharacterElement(
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        spec: spec ?? this.spec,
        bubble: bubble ?? this.bubble,
        bubbleRight: bubbleRight ?? this.bubbleRight,
        bubbleWidth: bubbleWidth ?? this.bubbleWidth,
        bubbleHeight: bubbleHeight ?? this.bubbleHeight,
        bubbleFont: bubbleFont ?? this.bubbleFont,
      );

  @override
  CharacterElement withFrame(double x, double y, double width, double height) =>
      _copy(x: x, y: y, width: width, height: height);

  /// Nhân vật giữ màu riêng (không đổi theo màu bút).
  @override
  CharacterElement withColor(int color) => this;
}
