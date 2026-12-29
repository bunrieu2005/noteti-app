// Tạo ảnh demo "nắn nét" bằng chính DrawingController + PngExporter của app.
// Chạy từ gốc repo:
//   flutter test .claude/skills/noteti-promo-design/scripts/smart_shape_demo_test.dart
// Kết quả: $NOTETI_DEMO_OUT hoặc promo/shots/p3-nan-net.png
// (trái: nét tay gốc, phải: app tự nắn / gộp Array).
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/models/stroke_point.dart';
import 'package:noteti/storage/png_exporter.dart';
import 'package:noteti/ui/app_settings.dart';
import 'package:noteti/ui/theme/themes.dart';

typedef P = (double, double);

final _rnd = math.Random(7);

/// Làm nét hơi run như vẽ tay.
List<P> _wobble(List<P> pts, P o, double amp) {
  final ph = _rnd.nextDouble() * 6;
  return [
    for (var i = 0; i < pts.length; i++)
      (
        o.$1 + pts[i].$1 + amp * math.sin(ph + i / pts.length * 9) +
            (_rnd.nextDouble() - .5) * .4,
        o.$2 + pts[i].$2 + amp * math.cos(ph + i / pts.length * 7) +
            (_rnd.nextDouble() - .5) * .4,
      ),
  ];
}

List<P> _seg(P a, P b) {
  final n = math.max(4, (math.sqrt(math.pow(b.$1 - a.$1, 2) + math.pow(b.$2 - a.$2, 2)) / 5).round());
  return [
    for (var i = 0; i <= n; i++)
      (a.$1 + (b.$1 - a.$1) * i / n, a.$2 + (b.$2 - a.$2) * i / n),
  ];
}

List<P> _poly(List<P> ps) => [
      for (var i = 0; i + 1 < ps.length; i++) ..._seg(ps[i], ps[i + 1]).take(_seg(ps[i], ps[i + 1]).length - 1),
      ps.last,
    ];

/// Bộ hình mẫu: tròn, chữ nhật, khung + 4 vạch (→ Array), đoạn thẳng.
List<List<P>> _doodles(P o) {
  const r = 80.0;
  return [
    _wobble([
      for (var i = 0; i <= 64; i++)
        (110 + r * 1.06 * math.cos(i / 64 * 2 * math.pi * 1.04 - 1.6),
            100 + r * .94 * math.sin(i / 64 * 2 * math.pi * 1.04 - 1.6)),
    ], o, 4),
    _wobble(_poly([(240, 30), (440, 24), (444, 176), (236, 182), (242, 34)]), o, 3),
    _wobble(_poly([(20, 280), (440, 274), (444, 356), (16, 360), (22, 283)]), o, 3),
    for (final x in [105.0, 190.0, 272.0, 357.0])
      _wobble(_seg((x, 264), (x + 4, 372)), o, 1.5),
    _wobble(_seg((30, 450), (430, 432)), o, 3),
  ];
}

void _draw(DrawingController c, List<P> pts) {
  c.beginStroke(StrokePoint(pts.first.$1, pts.first.$2), pressureSensitive: false);
  for (final p in pts.skip(1)) {
    c.extendStroke(StrokePoint(p.$1, p.$2));
  }
  c.endStroke();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('xuất ảnh demo nắn nét', (tester) async {
    final c = DrawingController()..width = 4;

    // Trái: tắt Nắn nét → giữ nguyên nét tay.
    c
      ..smartShape = false
      ..color = 0xFF2B2B2B;
    for (final s in _doodles((90, 170))) {
      _draw(c, s);
    }
    // Mũi tên ở giữa (nét tay, màu hồng).
    c.color = 0xFFE57399;
    _draw(c, _wobble(_seg((0, 0), (110, 0)), (585, 400), 2));
    _draw(c, _wobble(_poly([(80, -26), (112, 0), (80, 26)]), (585, 400), 1.5));

    // Phải: bật Nắn nét → app tự nắn thành hình chuẩn / gộp Array.
    c
      ..smartShape = true
      ..color = 0xFF1E88E5;
    for (final s in _doodles((740, 170))) {
      _draw(c, s);
    }

    final png = await tester.runAsync(() => PngExporter.export(
          elements: c.elements,
          palette: NotetiThemes.pastelRetro.board,
          background: BoardBackground.dots,
          showIndices: false,
        ));
    File(Platform.environment['NOTETI_DEMO_OUT'] ?? 'promo/shots/p3-nan-net.png')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(png!);
    // ignore: avoid_print
    print(c.elements.map((e) => e.runtimeType).toList());
  });
}
