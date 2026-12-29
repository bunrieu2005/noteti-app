import '../../algebra/formula_cards.dart';
import 'algebra_element.dart';

/// Thẻ công thức theo chủ đề ([topic] = id trong `formula_cards.dart`).
/// Đổi cỡ khung → công thức co giãn đều cho vừa (không méo).
class FormulaCard extends AlgebraElement {
  const FormulaCard({
    required super.x,
    required super.y,
    required super.width,
    required super.height,
    super.color,
    required this.topic,
  });

  factory FormulaCard.create(String topic,
      {double x = 0, double y = 0, int? color}) {
    final lines = formulaCardById(topic)?.lines.length ?? 4;
    return FormulaCard(
      x: x,
      y: y,
      width: 560,
      height: 64.0 + lines * 40,
      color: color ?? AlgebraElement.defaultInk,
      topic: topic,
    );
  }

  final String topic;

  FormulaCardDef? get def => formulaCardById(topic);

  @override
  String get kind => 'formula-card';

  @override
  String get title => 'Thẻ công thức ${def?.title ?? ''}'.trim();

  @override
  double get minWidth => 200;

  @override
  double get minHeight => 90;

  @override
  FormulaCard withFrame(double x, double y, double width, double height) =>
      FormulaCard(
          x: x, y: y, width: width, height: height, color: color, topic: topic);

  @override
  FormulaCard withColor(int color) => FormulaCard(
      x: x, y: y, width: width, height: height, color: color, topic: topic);
}
