/// Tủ đồ tách riêng theo giới: Nam và Nữ mỗi bên một danh sách dáng, tóc,
/// quần áo, phụ kiện, đạo cụ. File cũ mặc món ngoài tủ vẫn vẽ đúng — chỉ là
/// món đó không hiện trong bảng chọn.
library;

import 'dart:math';

import 'character_rig.dart';
import 'character_spec.dart';

/// Một cặp áo + quần/váy hợp nhau (cho "Gợi ý set").
typedef Outfit = (Top, int, Bottom, int);

class Wardrobe {
  const Wardrobe._({
    required this.base,
    required this.poses,
    required this.hairFronts,
    required this.hairBacks,
    required this.tops,
    required this.bottoms,
    required this.shoes,
    required this.socks,
    required this.accessories,
    required this.props,
    required this.outfits,
    required this.hasLashes,
  });

  /// Dáng nền — điểm bắt đầu để phối.
  final CharacterSpec base;
  final List<Pose> poses;
  final List<HairFront> hairFronts;

  /// Rỗng = giới này không có mục tóc sau.
  final List<HairBack> hairBacks;
  final List<Top> tops;
  final List<Bottom> bottoms;
  final List<Shoes> shoes;
  final List<Socks> socks;
  final List<Accessory> accessories;
  final List<Prop> props;
  final List<Outfit> outfits;
  final bool hasLashes;

  static Wardrobe of(Gender g) => g == Gender.male ? male : female;

  static const Wardrobe male = Wardrobe._(
    base: CharacterSpec(),
    poses: [Pose.stand, Pose.pocket, Pose.hold],
    hairFronts: [
      HairFront.buzz,
      HairFront.airy,
      HairFront.curtain,
      HairFront.drape,
      HairFront.wolfcut,
      HairFront.curly,
      HairFront.sidePart,
      HairFront.spiky,
      HairFront.layer,
    ],
    hairBacks: [],
    tops: [
      Top.tee,
      Top.trackJacket,
      Top.shirt,
      Top.hoodieBox,
      Top.hoodie,
      Top.varsity,
      Top.cardiganWide,
      Top.leather,
      Top.blazer,
      Top.vNeck,
    ],
    bottoms: [Bottom.pants, Bottom.khaki, Bottom.widePants, Bottom.shorts],
    shoes: [
      Shoes.basic,
      Shoes.sneakers,
      Shoes.highTop,
      Shoes.loafers,
      Shoes.boots,
      Shoes.slippers,
      Shoes.barefoot,
    ],
    socks: [
      Socks.none,
      Socks.ankle,
      Socks.crew,
      Socks.striped,
      Socks.knee,
    ],
    accessories: [
      Accessory.thinGlasses,
      Accessory.glasses,
      Accessory.sunglasses,
      Accessory.headphones,
      Accessory.scarf,
    ],
    props: [
      Prop.none,
      Prop.pencil,
      Prop.ruler,
      Prop.cup,
      Prop.pencilNotebook,
      Prop.memeBoard,
    ],
    outfits: [
      (Top.trackJacket, 0xFF5C6F94, Bottom.khaki, 0xFF5C6F94),
      (Top.trackJacket, 0xFF8DB4E8, Bottom.pants, 0xFF4A4A52),
      (Top.shirt, 0xFFFFFFFF, Bottom.khaki, 0xFFE8D6BE),
      (Top.shirt, 0xFF8DB4E8, Bottom.khaki, 0xFF4A4A52),
      (Top.hoodieBox, 0xFFBFE3C8, Bottom.widePants, 0xFF5C6F94),
      (Top.hoodieBox, 0xFF4A4A52, Bottom.widePants, 0xFF8A6E5A),
      (Top.varsity, 0xFFB8505A, Bottom.pants, 0xFF4A4A52),
      (Top.varsity, 0xFF5E8A70, Bottom.shorts, 0xFFE8D6BE),
      (Top.cardiganWide, 0xFFE8D6BE, Bottom.widePants, 0xFF8A6E5A),
      (Top.leather, 0xFF2E2D33, Bottom.widePants, 0xFF4A4A52),
      (Top.blazer, 0xFF5C6F94, Bottom.khaki, 0xFF4A4A52),
      (Top.vNeck, 0xFFFBE9A0, Bottom.khaki, 0xFF8A6E5A),
      (Top.vNeck, 0xFFB8505A, Bottom.khaki, 0xFF4A4A52),
      (Top.tee, 0xFFFFFFFF, Bottom.shorts, 0xFF8DB4E8),
    ],
    hasLashes: false,
  );

  static const Wardrobe female = Wardrobe._(
    base: CharacterSpec(
      gender: Gender.female,
      hairFront: HairFront.thin,
      hairBack: HairBack.long,
      hairColor: HairColor.brown,
      bottom: Bottom.skirt,
      lashes: true,
      prop: Prop.none,
    ),
    poses: [Pose.stand, Pose.wave, Pose.stroll],
    hairFronts: [
      HairFront.thin,
      HairFront.airy,
      HairFront.bob,
      HairFront.hime,
      HairFront.shag,
      HairFront.sideLocks,
    ],
    hairBacks: [
      HairBack.bob,
      HairBack.long,
      HairBack.longLayer,
      HairBack.ponytail,
      HairBack.twinTails,
      HairBack.bun,
      HairBack.halfTwin,
    ],
    tops: [
      Top.tee,
      Top.trackJacket,
      Top.shirt,
      Top.aoDai,
      Top.uniform,
      Top.cardigan,
      Top.knitVest,
      Top.shortCoat,
      Top.blouse,
      Top.sweater,
      Top.raglan,
      Top.graphicTee,
      Top.layerTop,
      Top.chunkyKnit,
      Top.puffer,
      Top.layeredVest,
    ],
    bottoms: [
      Bottom.skirt,
      Bottom.aLine,
      Bottom.tieredSkirt,
      Bottom.floralMidi,
      Bottom.flare,
      Bottom.widePants,
      Bottom.shorts,
      Bottom.denimShorts,
    ],
    shoes: [
      Shoes.basic,
      Shoes.sneakers,
      Shoes.highTop,
      Shoes.maryJane,
      Shoes.platform,
      Shoes.boots,
      Shoes.sandals,
      Shoes.slippers,
      Shoes.barefoot,
    ],
    socks: [
      Socks.none,
      Socks.ankle,
      Socks.crew,
      Socks.striped,
      Socks.frill,
      Socks.knee,
      Socks.tights,
    ],
    accessories: [
      Accessory.bow,
      Accessory.clip,
      Accessory.clawClip,
      Accessory.headband,
      Accessory.thinGlasses,
      Accessory.glasses,
      Accessory.hoops,
      Accessory.necklace,
      Accessory.earphones,
      Accessory.headphones,
      Accessory.scarf,
      Accessory.plaidScarf,
      Accessory.legWarmers,
      Accessory.backpack,
      Accessory.denimBag,
      Accessory.miniBag,
    ],
    props: [
      Prop.none,
      Prop.notebook,
      Prop.highlighter,
      Prop.tote,
      Prop.shoppingBag,
      Prop.plush,
      Prop.phone,
      Prop.memeBoard,
    ],
    outfits: [
      (Top.trackJacket, 0xFF5C6F94, Bottom.widePants, 0xFF5C6F94),
      (Top.trackJacket, 0xFFF6C6C0, Bottom.skirt, 0xFFFFFFFF),
      (Top.shirt, 0xFFFFFFFF, Bottom.skirt, 0xFF5C6F94),
      (Top.shirt, 0xFFF6C6C0, Bottom.skirt, 0xFF4A4A52),
      (Top.aoDai, 0xFFF6C6C0, Bottom.widePants, 0xFFFFFFFF),
      (Top.aoDai, 0xFFBFE3C8, Bottom.widePants, 0xFFFFFFFF),
      (Top.aoDai, 0xFFD8C7F0, Bottom.widePants, 0xFFFFFFFF),
      (Top.cardigan, 0xFFFBE9A0, Bottom.aLine, 0xFF8DB4E8),
      (Top.cardigan, 0xFFBFE3C8, Bottom.skirt, 0xFFE8D6BE),
      (Top.tee, 0xFFFFFFFF, Bottom.aLine, 0xFFF6C6C0),
      (Top.tee, 0xFFD8C7F0, Bottom.aLine, 0xFF5C6F94),
      (Top.shortCoat, 0xFFE8D6BE, Bottom.skirt, 0xFF8A6E5A),
      (Top.shortCoat, 0xFFB8505A, Bottom.aLine, 0xFF4A4A52),
      (Top.uniform, 0xFF5C6F94, Bottom.skirt, 0xFF5C6F94),
      (Top.knitVest, 0xFF8A6E5A, Bottom.skirt, 0xFFE8D6BE),
      (Top.knitVest, 0xFF5C6F94, Bottom.skirt, 0xFFB8505A),
      (Top.blouse, 0xFFF6C6C0, Bottom.aLine, 0xFFFFFFFF),
      // Y2K / dạo phố.
      (Top.tee, 0xFFFFFFFF, Bottom.flare, 0xFF5C6F94),
      (Top.raglan, 0xFF8DB4E8, Bottom.flare, 0xFF8DB4E8),
      (Top.raglan, 0xFFB8505A, Bottom.denimShorts, 0xFF5C6F94),
      (Top.graphicTee, 0xFFFFFFFF, Bottom.denimShorts, 0xFF4A4A52),
      (Top.graphicTee, 0xFFFFFFFF, Bottom.tieredSkirt, 0xFF2E2D33),
      (Top.layerTop, 0xFF8DB4E8, Bottom.flare, 0xFF2E2D33),
      (Top.layerTop, 0xFFF6C6C0, Bottom.tieredSkirt, 0xFF4A4A52),
      // Dạo phố mùa lạnh.
      (Top.chunkyKnit, 0xFF6E6B45, Bottom.floralMidi, 0xFFE8D6BE),
      (Top.chunkyKnit, 0xFFF6C6C0, Bottom.floralMidi, 0xFFFFFFFF),
      (Top.tee, 0xFFFFFFFF, Bottom.floralMidi, 0xFFBFE3C8),
      (Top.puffer, 0xFF9A9BA3, Bottom.shorts, 0xFF2E2D33),
      (Top.puffer, 0xFFF6C6C0, Bottom.skirt, 0xFF4A4A52),
      (Top.layeredVest, 0xFF2E2D33, Bottom.flare, 0xFF5C6F94),
      (Top.layeredVest, 0xFF8A6E5A, Bottom.skirt, 0xFFE8D6BE),
    ],
    hasLashes: true,
  );

  /// "Gợi ý set": phối ngẫu nhiên trong tủ đúng giới, đạo cụ hợp dáng đang
  /// đứng. Giữ dáng, tông da, chữ meme, hướng lật, viền sticker. Luôn khác
  /// bộ đang mặc; [allows] lọc theo gate.
  static CharacterSpec suggest(CharacterSpec current, Random random,
      {bool Function(CharacterSpec spec)? allows}) {
    final w = of(current.gender);
    T pick<T>(List<T> list) => list[random.nextInt(list.length)];
    final props = [
      for (final p in w.props)
        if (!CharacterRig.twoHanded(p) && fitsPose(p, current.pose)) p,
    ];
    // Chân trần để người dùng tự chọn, không bốc ngẫu nhiên.
    final shoes = w.shoes.where((x) => x != Shoes.barefoot).toList();
    for (var i = 0; i < 60; i++) {
      final (top, topColor, bottom, bottomColor) = pick(w.outfits);
      // Tối đa 1 kính + 1 món khác cho đỡ rối.
      final eyewear = w.accessories.where((a) => a.isEyewear).toList();
      final others = w.accessories.where((a) => !a.isEyewear).toList();
      final next = current.copyWith(
        hairFront: pick(w.hairFronts),
        hairBack: w.hairBacks.isEmpty ? HairBack.none : pick(w.hairBacks),
        hairColor: pick(HairColor.values),
        top: top,
        topColor: topColor,
        bottom: bottom,
        bottomColor: bottomColor,
        shoes: pick(shoes),
        shoeColor: pick(shoeColors),
        socks: pick(w.socks),
        sockColor: pick(sockColors),
        expression: pick(Expression.values),
        lashes: w.hasLashes,
        accessories: {
          if (random.nextInt(3) == 0) pick(eyewear),
          if (random.nextInt(2) == 0) pick(others),
        },
        accessoryColor: pick(accessoryColors),
        prop: pick(props),
      );
      if (next != current && (allows?.call(next) ?? true)) return next;
    }
    return current;
  }

  /// Đạo cụ cầm được mà không phá dáng [pose].
  static bool fitsPose(Prop p, Pose pose) => switch (pose) {
        Pose.stand || Pose.tilt => true,
        Pose.pocket ||
        Pose.wave ||
        Pose.stroll =>
          p != Prop.notebook && !CharacterRig.twoHanded(p),
        Pose.hold =>
          p != Prop.none && p != Prop.notebook && !CharacterRig.twoHanded(p),
        Pose.chin => !CharacterRig.twoHanded(p),
      };

  /// Đổi dáng; đạo cụ đang cầm không hợp dáng → thay bằng món hợp.
  static CharacterSpec withPose(CharacterSpec s, Pose pose) {
    if (fitsPose(s.prop, pose)) return s.copyWith(pose: pose);
    return s.copyWith(
      pose: pose,
      prop: switch (pose) {
        Pose.hold => Prop.pencil,
        Pose.chin => Prop.notebook,
        _ => Prop.none,
      },
    );
  }

  /// Đổi đạo cụ; dáng đang đứng không cầm được → về dáng đứng thẳng.
  static CharacterSpec withProp(CharacterSpec s, Prop prop) => s.copyWith(
      prop: prop, pose: fitsPose(prop, s.pose) ? s.pose : Pose.stand);
}
