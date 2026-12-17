import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/geometry/rdp.dart';
import 'package:noteti/geometry/shape_recognizer.dart';
import 'package:noteti/models/shape.dart';
import 'package:noteti/models/stroke.dart';
import 'package:noteti/models/stroke_point.dart';

Stroke _stroke(List<StrokePoint> pts) =>
    Stroke(points: pts, color: 0xFF000000, width: 3);

/// Rung tay giả lập (xác định, không ngẫu nhiên).
double _jitter(int i, double amp) => amp * math.sin(i * 1.7);

/// Đi dọc các đỉnh [corners] (khép kín), mỗi [step] đơn vị một điểm.
List<StrokePoint> _polygon(List<(double, double)> corners,
    {double step = 5, double jitter = 1.5, bool close = true}) {
  final pts = <StrokePoint>[];
  var k = 0;
  final n = close ? corners.length : corners.length - 1;
  for (var c = 0; c < n; c++) {
    final (ax, ay) = corners[c];
    final (bx, by) = corners[(c + 1) % corners.length];
    final len = math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));
    final steps = math.max(1, (len / step).round());
    for (var s = 0; s < steps; s++) {
      final t = s / steps;
      pts.add(StrokePoint(ax + (bx - ax) * t + _jitter(k, jitter),
          ay + (by - ay) * t + _jitter(k + 7, jitter)));
      k++;
    }
  }
  // Điểm cuối hơi lệch khỏi điểm đầu như nét tay thật.
  final (ex, ey) = close ? corners.first : corners.last;
  pts.add(StrokePoint(ex + 3, ey + 2));
  return pts;
}

List<StrokePoint> _ellipse(double cx, double cy, double rx, double ry,
    {int n = 64, double startDeg = 0}) {
  return [
    for (var i = 0; i <= n; i++)
      () {
        final t = (startDeg * math.pi / 180) + 2 * math.pi * i / n;
        return StrokePoint(cx + rx * math.cos(t) + _jitter(i, 1),
            cy + ry * math.sin(t) + _jitter(i + 3, 1));
      }(),
  ];
}

void main() {
  group('simplifyRdp', () {
    test('đường gấp khúc chữ L giữ 3 đỉnh', () {
      final pts = [
        for (var i = 0; i <= 10; i++) StrokePoint(i * 10.0, 0),
        for (var i = 1; i <= 10; i++) StrokePoint(100, i * 10.0),
      ];
      final s = simplifyRdp(pts, 1);
      expect(s.map((p) => (p.x, p.y)), [(0.0, 0.0), (100.0, 0.0), (100.0, 100.0)]);
    });
  });

  group('recognizeShape', () {
    test('đường gần ngang → snap về 0°', () {
      final pts = [
        for (var i = 0; i <= 40; i++)
          StrokePoint(i * 5.0, 100 + i * 0.3 + _jitter(i, 1)),
      ];
      final s = recognizeShape(_stroke(pts))!;
      expect(s.kind, ShapeKind.line);
      expect(s.y1, s.y2);
    });

    test('đường chéo 45° giữ nguyên hướng', () {
      final pts = [
        for (var i = 0; i <= 30; i++) StrokePoint(i * 5.0, i * 5.0),
      ];
      final s = recognizeShape(_stroke(pts))!;
      expect(s.kind, ShapeKind.line);
      expect(s.x2 - s.x1, closeTo(s.y2 - s.y1, 1e-9));
    });

    test('chữ nhật vẽ tay (bắt đầu từ góc) → chữ nhật chuẩn', () {
      final s = recognizeShape(_stroke(_polygon(
          [(0, 0), (200, 0), (200, 100), (0, 100)])))!;
      expect(s.kind, ShapeKind.rectangle);
      expect(s.x1, closeTo(0, 4));
      expect(s.y1, closeTo(0, 4));
      expect(s.x2, closeTo(200, 4));
      expect(s.y2, closeTo(100, 4));
    });

    test('chữ nhật bắt đầu giữa cạnh cũng nhận ra', () {
      final s = recognizeShape(_stroke(_polygon(
          [(100, 0), (200, 0), (200, 80), (0, 80), (0, 0)])))!;
      expect(s.kind, ShapeKind.rectangle);
    });

    test('hình tròn vẽ tay → hình tròn chuẩn (2 bán trục bằng nhau)', () {
      final s = recognizeShape(_stroke(_ellipse(100, 100, 50, 47)))!;
      expect(s.kind, ShapeKind.ellipse);
      expect((s.x2 - s.x1), closeTo(s.y2 - s.y1, 1e-9));
    });

    test('elip dẹt giữ nguyên tỉ lệ', () {
      final s =
          recognizeShape(_stroke(_ellipse(0, 0, 120, 50, startDeg: 30)))!;
      expect(s.kind, ShapeKind.ellipse);
      expect(s.x2 - s.x1, greaterThan((s.y2 - s.y1) * 2));
    });

    test('chữ nhật xoay 45° (hình thoi) không bị nắn thành chữ nhật', () {
      final s = recognizeShape(_stroke(_polygon(
          [(100, 0), (200, 100), (100, 200), (0, 100)])));
      expect(s?.kind, isNot(ShapeKind.rectangle));
    });

    test('nét chữ viết tay (zigzag hở) → không nắn', () {
      final pts = [
        for (var i = 0; i <= 40; i++)
          StrokePoint(i * 4.0, (i % 8 < 4 ? i % 4 : 4 - i % 4) * 12.0),
      ];
      expect(recognizeShape(_stroke(pts)), isNull);
    });

    test('cung tròn hở → không nắn', () {
      final pts = _ellipse(0, 0, 60, 60, n: 64).sublist(0, 30);
      expect(recognizeShape(_stroke(pts)), isNull);
    });

    test('nét quá nhỏ (chấm, dấu phẩy) → không nắn', () {
      expect(
          recognizeShape(_stroke(const [
            StrokePoint(0, 0),
            StrokePoint(2, 3),
            StrokePoint(3, 5),
          ])),
          isNull);
    });
  });
}
