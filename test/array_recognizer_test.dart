import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/geometry/array_recognizer.dart';
import 'package:noteti/geometry/hit_test.dart';
import 'package:noteti/models/array_element.dart';
import 'package:noteti/models/element.dart';
import 'package:noteti/models/shape.dart';
import 'package:noteti/models/stroke.dart';
import 'package:noteti/models/stroke_point.dart';

ShapeElement _rect(double x1, double y1, double x2, double y2) => ShapeElement(
    kind: ShapeKind.rectangle,
    x1: x1,
    y1: y1,
    x2: x2,
    y2: y2,
    color: 0xFF000000,
    width: 2);

ShapeElement _line(double x1, double y1, double x2, double y2) => ShapeElement(
    kind: ShapeKind.line,
    x1: x1,
    y1: y1,
    x2: x2,
    y2: y2,
    color: 0xFF000000,
    width: 2);

void main() {
  group('arrayFrameOf', () {
    test('chữ nhật nằm ngang là khung; hình vuông thì không', () {
      expect(arrayFrameOf(_rect(0, 0, 200, 50)), isNotNull);
      expect(arrayFrameOf(_rect(0, 0, 100, 100)), isNull);
    });
  });

  group('dividerXFor', () {
    final frame = arrayFrameOf(_rect(0, 0, 200, 50))!;

    test('vạch dọc cắt qua khung', () {
      expect(dividerXFor(_line(100, -5, 100, 55), frame), 100);
    });
    test('vạch hơi nghiêng (< 15°) vẫn nhận, lấy x ở giữa khung', () {
      expect(dividerXFor(_line(95, 0, 105, 50), frame), closeTo(100, 1e-9));
    });
    test('vạch nghiêng nhiều bị loại', () {
      expect(dividerXFor(_line(80, 0, 120, 50), frame), isNull);
    });
    test('vạch ngắn không chạm cạnh trên/dưới bị loại', () {
      expect(dividerXFor(_line(100, 15, 100, 35), frame), isNull);
    });
    test('vạch sát mép phải bị loại', () {
      expect(dividerXFor(_line(199, 0, 199, 50), frame), isNull);
    });
    test('nét tay gần thẳng được coi là vạch', () {
      final stroke = Stroke(points: [
        for (var i = 0; i <= 12; i++)
          StrokePoint(60 + (i.isEven ? 0.8 : -0.8), -4 + i * 5.0),
      ], color: 0xFF000000, width: 2);
      expect(dividerXFor(stroke, frame), closeTo(60, 1));
    });
  });

  group('findArrayMerge', () {
    test('khung + 1 vạch → Array 2 ô chia đều', () {
      final elements = <CanvasElement>[
        _rect(0, 0, 200, 50),
        _line(70, -3, 70, 52),
      ];
      final m = findArrayMerge(elements, 1)!;
      expect(m.indices.toSet(), {0, 1});
      expect(m.anchor, 0);
      expect(m.result.cellCount, 2);
      expect(m.result.cellWidth, 100);
      expect(m.result.height, 50);
    });

    test('vẽ vạch trước, vẽ khung sau cũng gộp', () {
      final elements = <CanvasElement>[
        _line(50, 0, 50, 50),
        _line(120, 0, 120, 50),
        _rect(0, 0, 200, 50),
      ];
      final m = findArrayMerge(elements, 2)!;
      expect(m.result.cellCount, 3);
    });

    test('Array có sẵn + vạch mới → thêm 1 ô, giữ giá trị', () {
      final array = ArrayElement(
          x: 0,
          y: 0,
          cellWidth: 50,
          height: 40,
          values: const ['a', 'b'],
          color: 0xFF000000,
          strokeWidth: 2);
      final elements = <CanvasElement>[array, _line(25, -2, 25, 42)];
      final m = findArrayMerge(elements, 1)!;
      expect(m.result.values, ['a', '', 'b']);
      expect(m.result.width, closeTo(100, 1e-9));
    });

    test('đường ngang không gộp', () {
      final elements = <CanvasElement>[
        _rect(0, 0, 200, 50),
        _line(10, 25, 190, 25),
      ];
      expect(findArrayMerge(elements, 1), isNull);
    });
  });

  test('tẩy chạm vạch chia của Array', () {
    final a = ArrayElement(
        x: 0,
        y: 0,
        cellWidth: 50,
        height: 40,
        values: const ['', '', ''],
        color: 0,
        strokeWidth: 2);
    expect(elementHitBySegment(a, 50, 20, 50, 20, 3), isTrue);
    expect(elementHitBySegment(a, 25, 20, 25, 20, 3), isFalse);
  });
}
