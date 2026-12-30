/// Mô tả một nhân vật chibi (Nò / Tí): giới tính, tông da, tóc, áo, quần /
/// váy, biểu cảm, phụ kiện, đạo cụ. Dart thuần, bất biến; lưu file bằng
/// [CharacterSpec.toJson] với id chuỗi cố định (KHÔNG đổi id sau khi phát
/// hành — file cũ vẫn mở được).
library;

/// Mức của một món đồ — để sau này gắn khóa (xem `character_gate.dart`).
enum ItemTier { free, premium }

/// Một lựa chọn trong tủ đồ (tóc, áo, đạo cụ…).
abstract interface class CharacterItem {
  /// Id cố định trong file.
  String get id;

  /// Tên hiển thị.
  String get label;

  ItemTier get tier;

  /// Nhóm (để ghép id đầy đủ `nhóm:id` cho gate).
  String get group;
}

T _byId<T extends CharacterItem>(List<T> values, Object? id, T fallback) {
  for (final v in values) {
    if (v.id == id) return v;
  }
  return fallback;
}

enum Gender implements CharacterItem {
  male('male', 'Nam'),
  female('female', 'Nữ');

  const Gender(this.id, this.label);
  @override
  final String id;
  @override
  final String label;
  @override
  ItemTier get tier => ItemTier.free;
  @override
  String get group => 'gender';
}

enum SkinTone implements CharacterItem {
  warm('warm', 'Kem ấm', 0xFFF3E2D5),
  light('light', 'Sáng', 0xFFF8ECE3),
  tan('tan', 'Ngăm', 0xFFE2C2A6);

  const SkinTone(this.id, this.label, this.argb);
  @override
  final String id;
  @override
  final String label;
  final int argb;
  @override
  ItemTier get tier => ItemTier.free;
  @override
  String get group => 'skin';
}

/// Dáng đứng. Mỗi giới dùng một nhóm riêng (xem `wardrobe.dart`); điểm neo
/// tay chân ở `character_rig.dart`.
enum Pose implements CharacterItem {
  stand('stand', 'Đứng thẳng'),
  pocket('pocket', 'Đút túi ngầu'),
  hold('hold', 'Giơ bút / thước'),
  wave('wave', 'Nghiêng người vẫy tay'),
  stroll('stroll', 'Đút túi bước nhẹ'),

  // Không còn trong bảng chọn — giữ để file cũ vẫn vẽ đúng.
  tilt('tilt', 'Nghiêng nhẹ'),
  chin('chin', 'Chống cằm');

  const Pose(this.id, this.label);
  @override
  final String id;
  @override
  final String label;
  @override
  ItemTier get tier => ItemTier.free;
  @override
  String get group => 'pose';
}

/// Tóc phía trước (chỏm + mái) — vẽ sau mặt. Kiểu theo trend / nghề.
enum HairFront implements CharacterItem {
  /// Chỏm tóc cắt sát ôm đỉnh đầu — signature của Nò.
  buzz('buzz', 'Đầu đinh (signature)'),
  curtain('curtain', 'Rẽ ngôi giữa (curtain)'),
  airy('airy', 'Mái bay / comma Hàn'),
  drape('drape', 'Layer rủ'),
  sidePart('side-part', 'Rẽ ngôi lệch (công sở)'),
  spiky('spiky', 'Vuốt dựng (thể thao)'),
  layer('layer', 'Mái ngố layer'),
  thin('thin', 'Mái thưa'),
  bob('bob', 'Mái bằng'),
  hime('hime', 'Mái hime'),
  wolfcut('wolfcut', 'Mullet / wolfcut'),
  curly('curly', 'Xoăn xù'),
  shag('shag', 'Bob mái lòa xòa'),
  sideLocks('side-locks', 'Mái thưa mai dài');

  const HairFront(this.id, this.label);
  @override
  final String id;
  @override
  final String label;
  @override
  ItemTier get tier => ItemTier.free;
  @override
  String get group => 'hair';
}

/// Tóc phía sau đầu — vẽ trước thân.
enum HairBack implements CharacterItem {
  none('none', 'Không'),
  bob('bob', 'Bob ngang cằm'),
  long('long', 'Dài thẳng'),
  ponytail('ponytail', 'Đuôi ngựa (thể thao)'),
  twinTails('twin-tails', 'Hai bím'),
  bun('bun', 'Búi củ tỏi'),
  longLayer('long-layer', 'Layer dài'),
  halfTwin('half-twin', 'Hai chùm nửa đầu');

  const HairBack(this.id, this.label);
  @override
  final String id;
  @override
  final String label;
  @override
  ItemTier get tier => ItemTier.free;
  @override
  String get group => 'hair-back';
}

enum HairColor implements CharacterItem {
  beige('beige', 'Be (signature)', 0xFFDCC3A8),
  brown('brown', 'Nâu', 0xFF9A6B4F),
  dark('dark', 'Nâu đen', 0xFF4E3A36),
  honey('honey', 'Mật ong', 0xFFE3B378),
  black('black', 'Đen tuyền', 0xFF2F2A2E),
  ash('ash', 'Xám khói', 0xFFA9A3A6),
  wine('wine', 'Đỏ rượu', 0xFF8E4652),
  pink('pink', 'Hồng khói', 0xFFE7AAB6),
  blue('blue', 'Xanh khói', 0xFF7189B4);

  const HairColor(this.id, this.label, this.argb);
  @override
  final String id;
  @override
  final String label;
  final int argb;
  @override
  ItemTier get tier => ItemTier.free;
  @override
  String get group => 'hair-color';
}

enum Top implements CharacterItem {
  tee('tee', 'Áo thun'),
  shirt('shirt', 'Sơ mi'),
  hoodie('hoodie', 'Hoodie'),
  uniform('uniform', 'Đồng phục thủy thủ'),
  cardigan('cardigan', 'Cardigan'),
  sweater('sweater', 'Áo len', ItemTier.premium),
  blazer('blazer', 'Blazer đồng phục'),
  varsity('varsity', 'Khoác varsity'),
  leather('leather', 'Áo da biker'),
  cardiganWide('cardigan-wide', 'Cardigan rộng'),
  hoodieBox('hoodie-box', 'Hoodie box'),
  blouse('blouse', 'Áo kiểu'),
  trackJacket('track-jacket', 'Áo khoác sọc đồng phục'),
  vNeck('v-neck', 'Len cổ tim'),
  aoDai('ao-dai', 'Áo dài cách tân'),
  shortCoat('short-coat', 'Khoác dạ ngắn'),
  knitVest('knit-vest', 'Gile len'),
  raglan('raglan', 'Raglan tay chấm bi'),
  graphicTee('graphic-tee', 'Áo thun in hình'),
  layerTop('layer-top', 'Áo layer Y2K'),
  chunkyKnit('chunky-knit', 'Cardigan len thô'),
  puffer('puffer', 'Áo phao'),
  layeredVest('layered-vest', 'Gile + sơ mi sọc');

  const Top(this.id, this.label, [this.tier = ItemTier.free]);
  @override
  final String id;
  @override
  final String label;
  @override
  final ItemTier tier;
  @override
  String get group => 'top';

  /// Áo dáng rộng (thân và vai áo xòe hơn người).
  bool get isBoxy =>
      this == cardiganWide ||
      this == hoodieBox ||
      this == shortCoat ||
      this == chunkyKnit ||
      this == puffer;
}

enum Bottom implements CharacterItem {
  pants('pants', 'Quần dài'),
  shorts('shorts', 'Quần short'),
  skirt('skirt', 'Chân váy xếp ly'),
  widePants('wide-pants', 'Quần ống rộng'),
  khaki('khaki', 'Quần tây / kaki'),
  aLine('a-line', 'Váy chữ A'),
  flare('flare', 'Jean ống loe'),
  denimShorts('denim-shorts', 'Short jean tua'),
  tieredSkirt('tiered-skirt', 'Váy tầng bèo'),
  floralMidi('floral-midi', 'Váy hoa dài');

  const Bottom(this.id, this.label);
  @override
  final String id;
  @override
  final String label;
  @override
  ItemTier get tier => ItemTier.free;
  @override
  String get group => 'bottom';

  /// Ống dài che bắp chân (tất, cổ giày).
  bool get coversLegs =>
      this == pants || this == khaki || this == widePants || this == flare;
}

/// Giày dép.
enum Shoes implements CharacterItem {
  basic('basic', 'Giày cơ bản'),
  sneakers('sneakers', 'Sneaker'),
  highTop('high-top', 'Canvas cổ cao'),
  loafers('loafers', 'Giày lười'),
  maryJane('mary-jane', 'Búp bê quai ngang'),
  platform('platform', 'Giày đế độn'),
  boots('boots', 'Boot cổ ngắn'),
  sandals('sandals', 'Sandal'),
  slippers('slippers', 'Dép lê'),
  barefoot('barefoot', 'Chân trần');

  const Shoes(this.id, this.label);
  @override
  final String id;
  @override
  final String label;
  @override
  ItemTier get tier => ItemTier.free;
  @override
  String get group => 'shoes';
}

/// Tất (vớ) — quần dài sẽ che mất.
enum Socks implements CharacterItem {
  none('none', 'Không tất'),
  ankle('ankle', 'Tất cổ ngắn'),
  crew('crew', 'Tất cổ cao'),
  striped('striped', 'Tất kẻ sọc'),
  frill('frill', 'Tất bèo ren'),
  knee('knee', 'Tất dài tới gối'),
  tights('tights', 'Quần tất');

  const Socks(this.id, this.label);
  @override
  final String id;
  @override
  final String label;
  @override
  ItemTier get tier => ItemTier.free;
  @override
  String get group => 'socks';
}

/// Biểu cảm.
enum Expression implements CharacterItem {
  cheeky('cheeky', 'Lém lỉnh'),
  happy('happy', 'Cười híp'),
  surprised('surprised', 'Ngạc nhiên'),
  smile('smile', 'Cười mỉm'),
  cool('cool', 'Lạnh lùng'),
  focus('focus', 'Tập trung'),
  meme('meme', 'Meme >ω<');

  const Expression(this.id, this.label);
  @override
  final String id;
  @override
  final String label;
  @override
  ItemTier get tier => ItemTier.free;
  @override
  String get group => 'expression';
}

enum Accessory implements CharacterItem {
  bow('bow', 'Nơ'),
  headband('headband', 'Băng đô'),
  clip('clip', 'Kẹp tóc'),
  glasses('glasses', 'Kính tròn'),
  thinGlasses('thin-glasses', 'Kính gọng mảnh'),
  sunglasses('sunglasses', 'Kính râm'),
  headphones('headphones', 'Tai nghe'),
  scarf('scarf', 'Khăn'),
  clawClip('claw-clip', 'Kẹp càng cua'),
  legWarmers('leg-warmers', 'Tất len ống'),
  earphones('earphones', 'Tai nghe dây'),
  necklace('necklace', 'Vòng cổ hạt'),
  hoops('hoops', 'Khuyên tròn'),
  backpack('backpack', 'Ba lô'),
  denimBag('denim-bag', 'Túi chéo gắn đuôi bông'),
  miniBag('mini-bag', 'Túi đeo chéo nhỏ'),
  plaidScarf('plaid-scarf', 'Khăn kẻ caro');

  const Accessory(this.id, this.label);
  @override
  final String id;
  @override
  final String label;
  @override
  ItemTier get tier => ItemTier.free;
  @override
  String get group => 'accessory';

  /// Đeo ở mắt — mỗi lúc chỉ đeo một.
  bool get isEyewear =>
      this == glasses || this == thinGlasses || this == sunglasses;

  /// Túi đeo — mỗi lúc chỉ đeo một.
  bool get isBag => this == backpack || this == denimBag || this == miniBag;

  /// Khăn quàng — mỗi lúc chỉ quàng một.
  bool get isScarf => this == scarf || this == plaidScarf;

  /// Đeo trên thân (thẻ hình phải chụp phần thân thay vì đầu).
  bool get isBodyWorn =>
      isBag || isScarf || this == necklace || this == earphones;

  /// Đổi màu theo [CharacterSpec.accessoryColor] (tất len theo màu tất).
  bool get isTintable => !isEyewear && this != legWarmers;
}

enum Prop implements CharacterItem {
  none('none', 'Không'),
  pencil('pencil', 'Bút chì vàng tẩy hồng'),
  pencilNotebook('pencil-notebook', 'Bút chì + vở (signature)'),
  ruler('ruler', 'Thước kẻ'),
  cup('cup', 'Cốc'),
  notebook('notebook', 'Sổ'),
  memeBoard('meme-board', 'Bảng meme', ItemTier.premium),
  highlighter('highlighter', 'Bút highlight'),
  tote('tote', 'Túi tote'),
  shoppingBag('shopping-bag', 'Túi giấy vàng'),
  plush('plush', 'Thú bông hồng'),
  phone('phone', 'Điện thoại');

  const Prop(this.id, this.label, [this.tier = ItemTier.free]);
  @override
  final String id;
  @override
  final String label;
  @override
  final ItemTier tier;
  @override
  String get group => 'prop';
}

/// Bảng màu áo / quần gợi ý (pastel hợp nét sáp).
const List<int> clothColors = [
  0xFFFFFFFF, // trắng
  0xFF8DB4E8, // xanh vở
  0xFFF6C6C0, // hồng
  0xFFFBE9A0, // vàng
  0xFFBFE3C8, // xanh lá
  0xFFD8C7F0, // tím
  0xFF5C6F94, // xanh than
  0xFF8A6E5A, // nâu
  0xFF4A4A52, // xám đậm
  0xFF2E2D33, // đen
  0xFFB8505A, // đỏ
  0xFFE8D6BE, // be
  0xFF5E8A70, // xanh rêu
  0xFF6E6B45, // ô liu
  0xFF9A9BA3, // ghi
];

/// Màu phụ kiện (nơ, băng đô, kẹp, tai nghe).
const int _pinkAccent = 0xFFF28CA0;
const int _yellowAccent = 0xFFF5D04A;
const List<int> accessoryColors = [
  _pinkAccent, // hồng dâu
  _yellowAccent, // vàng bút chì
  0xFFFFFFFF, // trắng
  0xFF8DB4E8, // xanh vở
  0xFFBFE3C8, // xanh lá
  0xFFD8C7F0, // tím
  0xFFB8505A, // đỏ
  0xFF2E2D33, // đen
];

/// Màu giày dép.
const int _shoeBrown = 0xFF6B5A5E;
const List<int> shoeColors = [
  _shoeBrown, // nâu tím (mặc định)
  0xFFFFFFFF, // trắng
  0xFF2E2D33, // đen
  0xFFB8505A, // đỏ
  0xFFF6C6C0, // hồng
  0xFF8DB4E8, // xanh vở
  0xFF5C6F94, // xanh than
  0xFFF5D04A, // vàng
  0xFFBFE3C8, // xanh lá
  0xFFB98A62, // nâu da bò
];

/// Màu tất.
const List<int> sockColors = [
  0xFFFFFFFF, // trắng
  0xFF2E2D33, // đen
  0xFFB9B2B6, // xám
  0xFFF6C6C0, // hồng
  0xFFB8505A, // đỏ
  0xFFFBE9A0, // vàng
  0xFFBFE3C8, // xanh lá
  0xFF8DB4E8, // xanh vở
  0xFF5C6F94, // xanh than
  0xFFD8C7F0, // tím
];

class CharacterSpec {
  const CharacterSpec({
    this.gender = Gender.male,
    this.pose = Pose.stand,
    this.skin = SkinTone.warm,
    this.hairFront = HairFront.buzz,
    this.hairBack = HairBack.none,
    this.hairColor = HairColor.beige,
    this.top = Top.tee,
    this.topColor = 0xFFFFFFFF,
    this.bottom = Bottom.pants,
    this.bottomColor = 0xFF8DB4E8,
    this.shoes = Shoes.basic,
    this.shoeColor = _shoeBrown,
    this.socks = Socks.none,
    this.sockColor = 0xFFFFFFFF,
    this.expression = Expression.cheeky,
    this.lashes = false,
    this.accessories = const <Accessory>{},
    this.accessoryColor = _pinkAccent,
    this.prop = Prop.pencil,
    this.memeText = 'Ez!',
    this.sticker = true,
    this.flip = false,
  });

  final Gender gender;
  final Pose pose;
  final SkinTone skin;
  final HairFront hairFront;
  final HairBack hairBack;
  final HairColor hairColor;
  final Top top;
  final int topColor;
  final Bottom bottom;
  final int bottomColor;
  final Shoes shoes;
  final int shoeColor;
  final Socks socks;
  final int sockColor;
  final Expression expression;

  /// Hàng mi cong mảnh (thường dùng cho bản Nữ, Nam vẫn bật được).
  final bool lashes;
  final Set<Accessory> accessories;
  final int accessoryColor;
  final Prop prop;

  /// Chữ trên bảng meme (đạo cụ [Prop.memeBoard]).
  final String memeText;

  /// Viền sticker trắng quanh dáng.
  final bool sticker;

  /// Lật ngang (quay sang trái).
  final bool flip;

  /// Mọi món đang mặc / cầm — để gate kiểm tra.
  List<CharacterItem> get items => [
        gender,
        pose,
        skin,
        hairFront,
        hairBack,
        hairColor,
        top,
        bottom,
        shoes,
        socks,
        expression,
        ...accessories,
        prop,
      ];

  CharacterSpec copyWith({
    Gender? gender,
    Pose? pose,
    SkinTone? skin,
    HairFront? hairFront,
    HairBack? hairBack,
    HairColor? hairColor,
    Top? top,
    int? topColor,
    Bottom? bottom,
    int? bottomColor,
    Shoes? shoes,
    int? shoeColor,
    Socks? socks,
    int? sockColor,
    Expression? expression,
    bool? lashes,
    Set<Accessory>? accessories,
    int? accessoryColor,
    Prop? prop,
    String? memeText,
    bool? sticker,
    bool? flip,
  }) =>
      CharacterSpec(
        gender: gender ?? this.gender,
        pose: pose ?? this.pose,
        skin: skin ?? this.skin,
        hairFront: hairFront ?? this.hairFront,
        hairBack: hairBack ?? this.hairBack,
        hairColor: hairColor ?? this.hairColor,
        top: top ?? this.top,
        topColor: topColor ?? this.topColor,
        bottom: bottom ?? this.bottom,
        bottomColor: bottomColor ?? this.bottomColor,
        shoes: shoes ?? this.shoes,
        shoeColor: shoeColor ?? this.shoeColor,
        socks: socks ?? this.socks,
        sockColor: sockColor ?? this.sockColor,
        expression: expression ?? this.expression,
        lashes: lashes ?? this.lashes,
        accessories: accessories ?? this.accessories,
        accessoryColor: accessoryColor ?? this.accessoryColor,
        prop: prop ?? this.prop,
        memeText: memeText ?? this.memeText,
        sticker: sticker ?? this.sticker,
        flip: flip ?? this.flip,
      );

  /// Bật / tắt một phụ kiện (đeo kính mới → bỏ kính đang đeo).
  CharacterSpec toggleAccessory(Accessory a) {
    final s = Set<Accessory>.of(accessories);
    if (!s.remove(a)) {
      if (a.isEyewear) s.removeWhere((x) => x.isEyewear);
      if (a.isBag) s.removeWhere((x) => x.isBag);
      if (a.isScarf) s.removeWhere((x) => x.isScarf);
      s.add(a);
    }
    return copyWith(accessories: s);
  }

  Map<String, Object?> toJson() => {
        'gender': gender.id,
        'pose': pose.id,
        'skin': skin.id,
        'hair': hairFront.id,
        'hairBack': hairBack.id,
        'hairColor': hairColor.id,
        'top': top.id,
        'topColor': topColor,
        'bottom': bottom.id,
        'bottomColor': bottomColor,
        'shoes': shoes.id,
        'shoeColor': shoeColor,
        'socks': socks.id,
        'sockColor': sockColor,
        'expression': expression.id,
        'lashes': lashes,
        'accessories': [
          for (final a in Accessory.values)
            if (accessories.contains(a)) a.id,
        ],
        'accessoryColor': accessoryColor,
        'prop': prop.id,
        'memeText': memeText,
        'sticker': sticker,
        'flip': flip,
      };

  /// Đọc lỏng tay: thiếu / sai → mặc định.
  factory CharacterSpec.fromJson(Object? json) {
    final m = json is Map ? json : const {};
    const d = CharacterSpec();
    int color(Object? v, int fallback) => v is int ? v : fallback;
    final acc = m['accessories'];
    // File cũ chưa có màu phụ kiện: kẹp tóc vốn vàng, nơ / băng đô hồng.
    final oldAccent = acc is List &&
            acc.contains(Accessory.clip.id) &&
            !acc.contains(Accessory.bow.id) &&
            !acc.contains(Accessory.headband.id)
        ? _yellowAccent
        : _pinkAccent;
    return CharacterSpec(
      gender: _byId(Gender.values, m['gender'], d.gender),
      pose: _byId(Pose.values, m['pose'], d.pose),
      skin: _byId(SkinTone.values, m['skin'], d.skin),
      hairFront: _byId(HairFront.values, m['hair'], d.hairFront),
      hairBack: _byId(HairBack.values, m['hairBack'], d.hairBack),
      hairColor: _byId(HairColor.values, m['hairColor'], d.hairColor),
      top: _byId(Top.values, m['top'], d.top),
      topColor: color(m['topColor'], d.topColor),
      bottom: _byId(Bottom.values, m['bottom'], d.bottom),
      bottomColor: color(m['bottomColor'], d.bottomColor),
      shoes: _byId(Shoes.values, m['shoes'], d.shoes),
      shoeColor: color(m['shoeColor'], d.shoeColor),
      socks: _byId(Socks.values, m['socks'], d.socks),
      sockColor: color(m['sockColor'], d.sockColor),
      expression: _byId(Expression.values, m['expression'], d.expression),
      lashes: m['lashes'] == true,
      accessories: {
        if (acc is List)
          for (final a in Accessory.values)
            if (acc.contains(a.id)) a,
      },
      accessoryColor: color(m['accessoryColor'], oldAccent),
      prop: _byId(Prop.values, m['prop'], d.prop),
      memeText: m['memeText'] is String ? m['memeText'] as String : d.memeText,
      sticker: m['sticker'] != false,
      flip: m['flip'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CharacterSpec &&
      other.gender == gender &&
      other.pose == pose &&
      other.skin == skin &&
      other.hairFront == hairFront &&
      other.hairBack == hairBack &&
      other.hairColor == hairColor &&
      other.top == top &&
      other.topColor == topColor &&
      other.bottom == bottom &&
      other.bottomColor == bottomColor &&
      other.shoes == shoes &&
      other.shoeColor == shoeColor &&
      other.socks == socks &&
      other.sockColor == sockColor &&
      other.expression == expression &&
      other.lashes == lashes &&
      other.accessories.length == accessories.length &&
      other.accessories.containsAll(accessories) &&
      other.accessoryColor == accessoryColor &&
      other.prop == prop &&
      other.memeText == memeText &&
      other.sticker == sticker &&
      other.flip == flip;

  @override
  int get hashCode => Object.hash(
        gender,
        pose,
        skin,
        hairFront,
        hairBack,
        hairColor,
        top,
        topColor,
        bottom,
        bottomColor,
        // Object.hash nhận tối đa 20 giá trị → gộp nhóm chân.
        Object.hash(shoes, shoeColor, socks, sockColor),
        expression,
        lashes,
        Object.hashAllUnordered(accessories),
        accessoryColor,
        prop,
        memeText,
        sticker,
        flip,
      );
}
