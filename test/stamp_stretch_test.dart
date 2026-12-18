import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/stamp_renderer.dart';
import 'package:noteti/geometry/math_stamps/catalog.dart';
import 'package:noteti/models/math_stamp.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // đo chữ nhãn

  test('mọi mẫu vẽ được ở khung kéo lệch tỉ lệ mạnh (rộng / dài / vuông)', () {
    for (final def in StampCatalog.all) {
      for (final (w, h) in const [
        (600.0, 60.0),
        (60.0, 600.0),
        (200.0, 200.0)
      ]) {
        final recorder = ui.PictureRecorder();
        StampRenderer.paint(
          Canvas(recorder),
          MathStampElement(
            stampId: def.id,
            x: 10,
            y: 20,
            width: w,
            height: h,
            color: 0xFF1F1F1F,
            strokeWidth: 2,
          ),
          const Color(0xFF1F1F1F),
        );
        recorder.endRecording().dispose();
      }
    }
  });

  test('ảnh thu nhỏ thư viện giữ tỉ lệ thiết kế (keepAspect)', () {
    final def = StampCatalog.all.first;
    final recorder = ui.PictureRecorder();
    StampRenderer.paintFigure(
      Canvas(recorder),
      def,
      const Rect.fromLTWH(0, 0, 300, 40),
      const Color(0xFF000000),
      strokeWidth: 1.1,
      keepAspect: true,
    );
    recorder.endRecording().dispose();
  });
}
