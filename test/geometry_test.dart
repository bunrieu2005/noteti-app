import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/geometry/hit_test.dart';
import 'package:noteti/geometry/point_filter.dart';
import 'package:noteti/geometry/shape_geometry.dart';
import 'package:noteti/geometry/smoothing.dart';
import 'package:noteti/models/shape.dart';
import 'package:noteti/models/stroke.dart';
import 'package:noteti/models/stroke_point.dart';
import 'package:noteti/models/text_node.dart';

ShapeElement _shape(ShapeKind kind) => ShapeElement(
    kind: kind, x1: 0, y1: 0, x2: 100, y2: 60, color: 0xFF000000, width: 2);

void main() {
  group('elementHitBySegment — hình & chữ', () {
    test('chữ nhật: chạm viền thì tẩy, giữa lòng thì không', () {
      final r = _shape(ShapeKind.rectangle);
      expect(elementHitBySegment(r, 50, 2, 50, 2, 5), isTrue);
      expect(elementHitBySegment(r, 50, 30, 50, 30, 5), isFalse);
    });
    test('elip: chạm viền tại đỉnh phải', () {
      final e = _shape(ShapeKind.ellipse);
      expect(elementHitBySegment(e, 100, 30, 100, 30, 3), isTrue);
      expect(elementHitBySegment(e, 50, 30, 50, 30, 3), isFalse);
    });
    test('mũi tên: chạm cánh mũi tên', () {
      final a = _shape(ShapeKind.arrow);
      final h = arrowHead(0, 0, 100, 60, 2);
      expect(elementHitBySegment(a, h.leftX, h.leftY, h.leftX, h.leftY, 1),
          isTrue);
    });
    test('chữ: tẩy không bao giờ xóa chữ (dùng Delete)', () {
      final t = TextElement(
          x: 10,
          y: 10,
          text: 'a',
          fontSize: 20,
          color: 0,
          width: 40,
          height: 26);
      expect(elementHitBySegment(t, 30, 20, 30, 20, 1), isFalse);
      expect(elementHitBySegment(t, 90, 90, 90, 90, 1), isFalse);
    });
  });

  group('constrainShapeEnd', () {
    test('đường thẳng bắt góc 45°', () {
      final (x, y) = constrainShapeEnd(ShapeKind.line, 0, 0, 100, 90);
      expect(x, closeTo(y, 1e-9));
    });
    test('elip → hình tròn giữ hướng kéo', () {
      final (x, y) = constrainShapeEnd(ShapeKind.ellipse, 0, 0, -30, 50);
      expect((x, y), (-50.0, 50.0));
    });
  });

  group('shouldAddPoint', () {
    test('nhận điểm đầu tiên', () {
      expect(shouldAddPoint(null, const StrokePoint(0, 0)), isTrue);
    });
    test('bỏ điểm quá sát, nhận điểm đủ xa', () {
      const last = StrokePoint(0, 0);
      expect(shouldAddPoint(last, const StrokePoint(1, 0)), isFalse);
      expect(shouldAddPoint(last, const StrokePoint(2, 0)), isTrue);
    });
  });

  group('catmullRomToBezier', () {
    test('ít hơn 2 điểm → rỗng', () {
      expect(catmullRomToBezier(const [StrokePoint(1, 1)]), isEmpty);
    });
    test('n điểm → n-1 đoạn, đi qua đúng điểm gốc', () {
      const pts = [StrokePoint(0, 0), StrokePoint(10, 5), StrokePoint(20, 0)];
      final segs = catmullRomToBezier(pts);
      expect(segs, hasLength(2));
      expect(segs.first.start, same(pts[0]));
      expect(segs.first.end, same(pts[1]));
      expect(segs.last.end, same(pts[2]));
    });
    test('nét thẳng giữ nguyên thẳng', () {
      const pts = [StrokePoint(0, 0), StrokePoint(10, 0), StrokePoint(20, 0)];
      for (final s in catmullRomToBezier(pts)) {
        expect(s.control1.y, 0);
        expect(s.control2.y, 0);
      }
    });
  });

  group('strokeHitBySegment', () {
    final stroke = Stroke(
      points: const [StrokePoint(0, 0), StrokePoint(100, 0)],
      color: 0xFF000000,
      width: 2,
    );

    test('tẩy chạm gần nét', () {
      expect(strokeHitBySegment(stroke, 50, 5, 50, 5, 10), isTrue);
    });
    test('tẩy ở xa không chạm', () {
      expect(strokeHitBySegment(stroke, 50, 30, 50, 30, 10), isFalse);
    });
    test('quét nhanh cắt ngang nét vẫn bắt được', () {
      expect(strokeHitBySegment(stroke, 50, -50, 50, 50, 1), isTrue);
    });
    test('nét 1 điểm (chấm)', () {
      final dot = Stroke(
          points: const [StrokePoint(5, 5)], color: 0xFF000000, width: 4);
      expect(strokeHitBySegment(dot, 0, 0, 0, 0, 10), isTrue);
      expect(strokeHitBySegment(dot, 40, 40, 40, 40, 10), isFalse);
    });
  });
}
