/// Khung xương của nhân vật: điểm neo cổ, vai, eo, gấu áo, tay, chân theo
/// giới + dáng + đạo cụ. Tọa độ trong không gian thiết kế 100 × 115 — bộ vẽ
/// ghép từng lớp đồ vào các điểm này. Dart thuần.
library;

import 'character_spec.dart';

typedef Anchor = (double x, double y);

/// Một cánh tay: vai → (khuỷu) → bàn tay.
class ArmRig {
  const ArmRig(this.shoulder, this.hand,
      {this.elbow, this.front = false, this.pocket = false, this.open = false});

  final Anchor shoulder;
  final Anchor hand;

  /// Khuỷu tay khi gập; null = tay thẳng.
  final Anchor? elbow;

  /// Vẽ đè lên thân áo (chống cằm, chống hông, đút túi).
  final bool front;

  /// Bàn tay bị che: trong túi hoặc sau lưng (không vẽ bàn tay).
  final bool pocket;

  /// Bàn tay xòe ngón (vẫy chào).
  final bool open;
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
    required this.backFootLift,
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

  /// Chân trái lùi ra sau: vẽ cao hơn và nằm dưới chân phải.
  final double backFootLift;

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
    // Áo dáng rộng: vai áo lùi ra theo thân áo để tay không bị áo nuốt mất.
    final out = s.top.isBoxy ? (female ? 3.5 : 4.0) : 0.0;
    // Vai áo rộng dốc hơn: hạ điểm neo để ống tay không nhô khỏi vai.
    final shY = !s.top.isBoxy ? 78.0 : (female ? 79.5 : 81.0);
    final Anchor shL = female ? (33.5 - out, shY) : (28 - out, shY);
    final Anchor shR = (100 - shL.$1, shL.$2);
    final (standL, standR) = _standHands(s.prop, female, out);
    final pose = twoHanded(s.prop) ? Pose.stand : s.pose;

    var left = ArmRig(shL, standL);
    var right = ArmRig(shR, standR);
    switch (pose) {
      case Pose.stand || Pose.tilt:
        break;
      case Pose.pocket:
        if (s.prop != Prop.notebook) {
          left = ArmRig(shL, (30, 100),
              elbow: (12.5, 88), front: true, pocket: true);
          if (s.prop == Prop.none) {
            right = ArmRig(shR, (70, 100),
                elbow: (87.5, 88), front: true, pocket: true);
          }
        }
      case Pose.hold:
        if (s.prop != Prop.notebook) {
          left = ArmRig(shL, (27, 96), elbow: (11, 88), front: true);
          right = ArmRig(shR, (standR.$1 + 2, 79));
        }
      case Pose.chin:
        left = ArmRig(shL, (42, 80), elbow: (19, 95), front: true);
        if (s.prop == Prop.none) {
          right = ArmRig(shR, (40, 94), elbow: (78, 93), front: true);
        }
      case Pose.wave:
        if (s.prop != Prop.notebook) {
          left =
              ArmRig(shL, (10, 69), elbow: (17, 88), front: true, open: true);
          if (s.prop == Prop.none) {
            // Tay kia vòng ra sau lưng.
            right = ArmRig(shR, (58, 93), elbow: (80, 90), pocket: true);
          }
        }
      case Pose.stroll:
        if (s.prop != Prop.notebook) {
          left = ArmRig(shL, (34, 100),
              elbow: (14, 90), front: true, pocket: true);
          if (s.prop == Prop.none) {
            right = ArmRig(shR, (66, 100),
                elbow: (86, 90), front: true, pocket: true);
          }
        }
    }
    if (s.prop == Prop.notebook) {
      // Ôm sổ: hai cẳng tay vòng ra trước thân.
      left = ArmRig(shL, standL, elbow: (shL.$1 - 8, 93), front: true);
      right = ArmRig(shR, standR, elbow: (shR.$1 + 8, 93), front: true);
      if (pose == Pose.chin) {
        left = ArmRig(shL, (42, 80), elbow: (19, 95), front: true);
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
        Pose.stroll => (43, 56),
        _ => (40, 60),
      },
      backFootLift: pose == Pose.stroll ? 3 : 0,
      headTilt: switch (pose) {
        Pose.pocket => 0.045,
        Pose.tilt => -0.05,
        Pose.chin => -0.06,
        Pose.wave => -0.07,
        Pose.stroll => 0.06,
        _ => 0,
      },
      bodyLean: switch (pose) {
        Pose.tilt => -0.05,
        Pose.wave => -0.06,
        _ => 0,
      },
      propShift:
          one ? (right.hand.$1 - standR.$1, right.hand.$2 - standR.$2) : (0, 0),
    );
  }

  /// Hai bàn tay ở dáng đứng mặc định theo đạo cụ.
  static (Anchor, Anchor) _standHands(Prop p, bool female, double out) {
    final Anchor free = female ? (21.5 - out, 97) : (16 - out * 0.6, 97);
    return switch (p) {
      Prop.none => (free, (100 - free.$1, free.$2)),
      Prop.pencil || Prop.highlighter => (free, (84, 86)),
      Prop.pencilNotebook => ((24, 93), (83, 86)),
      Prop.ruler => (free, (83, 88)),
      Prop.phone => (free, (83, 87)),
      Prop.cup => (free, (79, 88)),
      Prop.tote || Prop.shoppingBag => (free, (84, 89)),
      Prop.plush => (free, (77, 95)),
      Prop.notebook => ((33, 93), (67, 93)),
      Prop.memeBoard => ((18, 95), (82, 95)),
    };
  }
}
