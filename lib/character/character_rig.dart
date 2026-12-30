/// Khung xương của nhân vật: điểm neo cổ, vai, eo, gấu áo, tay, chân theo
/// giới + dáng + đạo cụ. Tọa độ trong không gian thiết kế 100 × 115 — bộ vẽ
/// ghép từng lớp đồ vào các điểm này. Dart thuần.
library;

import 'character_spec.dart';

typedef Anchor = (double x, double y);

/// Một cánh tay: vai → (khuỷu) → bàn tay.
class ArmRig {
  const ArmRig(this.shoulder, this.hand,
      {this.elbow, this.front = false, this.pocket = false});

  final Anchor shoulder;
  final Anchor hand;

  /// Khuỷu tay khi gập; null = tay thẳng.
  final Anchor? elbow;

  /// Vẽ đè lên thân áo (chống cằm, chống hông, đút túi).
  final bool front;

  /// Bàn tay nằm trong túi (không vẽ bàn tay).
  final bool pocket;
}

class CharacterRig {
  const CharacterRig._({
    required this.left,
    required this.right,
    required this.armRadius,
    required this.shoulderHalf,
    required this.waistHalf,
    required this.hemHalf,
    required this.feet,
    required this.headTilt,
    required this.bodyLean,
    required this.propShift,
  });

  static const Anchor neck = (50, 74);
  static const double waistY = 91;
  static const double hemY = 104;

  final ArmRig left;
  final ArmRig right;
  final double armRadius;

  /// Nửa bề ngang thân tại vai / eo / gấu áo.
  final double shoulderHalf;
  final double waistHalf;
  final double hemHalf;

  /// Hoành độ 2 bàn chân.
  final (double, double) feet;

  /// Nghiêng đầu quanh [neck] và nghiêng cả người quanh bàn chân (radian).
  final double headTilt;
  final double bodyLean;

  /// Đạo cụ một tay dời theo bàn tay phải so với dáng đứng.
  final Anchor propShift;

  /// Đạo cụ cần cả hai tay — tay theo đạo cụ, không theo dáng.
  static bool twoHanded(Prop p) =>
      p == Prop.memeBoard || p == Prop.pencilNotebook;

  factory CharacterRig.of(CharacterSpec s) {
    final female = s.gender == Gender.female;
    final Anchor shL = female ? (33.5, 78) : (29.5, 77);
    final Anchor shR = female ? (66.5, 78) : (70.5, 77);
    final (standL, standR) = _standHands(s.prop, female);
    final pose = twoHanded(s.prop) ? Pose.stand : s.pose;

    var left = ArmRig(shL, standL);
    var right = ArmRig(shR, standR);
    switch (pose) {
      case Pose.stand || Pose.tilt:
        break;
      case Pose.pocket:
        if (s.prop != Prop.notebook) {
          left =
              ArmRig(shL, (31, 98), elbow: (16, 89), front: true, pocket: true);
          if (s.prop == Prop.none) {
            right = ArmRig(shR, (69, 98),
                elbow: (84, 89), front: true, pocket: true);
          }
        }
      case Pose.hold:
        if (s.prop != Prop.notebook) {
          left = ArmRig(shL, (27, 95), elbow: (13, 88), front: true);
          right = ArmRig(shR, (standR.$1 + 2, 79));
        }
      case Pose.chin:
        left = ArmRig(shL, (36, 77), elbow: (22, 93), front: true);
        if (s.prop == Prop.none) {
          right = ArmRig(shR, (40, 94), elbow: (78, 93), front: true);
        }
    }
    final one = !twoHanded(s.prop) && s.prop != Prop.notebook;
    return CharacterRig._(
      left: left,
      right: right,
      armRadius: female ? 4.3 : 5.3,
      shoulderHalf: female ? 21.5 : 28,
      waistHalf: female ? 18 : 27.5,
      hemHalf: female ? 24 : 27.5,
      feet: switch (pose) {
        Pose.pocket => (38, 63),
        Pose.chin => (40.8, 59.2),
        _ => (40, 60),
      },
      headTilt: switch (pose) {
        Pose.pocket => 0.045,
        Pose.tilt => -0.05,
        Pose.chin => -0.06,
        _ => 0,
      },
      bodyLean: pose == Pose.tilt ? -0.05 : 0,
      propShift:
          one ? (right.hand.$1 - standR.$1, right.hand.$2 - standR.$2) : (0, 0),
    );
  }

  /// Hai bàn tay ở dáng đứng mặc định theo đạo cụ.
  static (Anchor, Anchor) _standHands(Prop p, bool female) {
    final Anchor free = female ? (22, 97) : (17, 97);
    return switch (p) {
      Prop.none => (free, (100 - free.$1, free.$2)),
      Prop.pencil || Prop.highlighter => (free, (84, 86)),
      Prop.pencilNotebook => ((24, 93), (83, 86)),
      Prop.ruler => (free, (83, 88)),
      Prop.cup => (free, (79, 88)),
      Prop.tote || Prop.shoppingBag => (free, (84, 89)),
      Prop.plush => (free, (77, 95)),
      Prop.notebook => ((33, 93), (67, 93)),
      Prop.memeBoard => ((18, 95), (82, 95)),
    };
  }
}
