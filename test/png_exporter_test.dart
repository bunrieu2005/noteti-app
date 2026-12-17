import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/camera.dart';
import 'package:noteti/models/shape.dart';
import 'package:noteti/storage/png_exporter.dart';
import 'package:noteti/ui/app_settings.dart';
import 'package:noteti/ui/theme/themes.dart';

/// Đọc kích thước ảnh từ header PNG (IHDR).
(int, int) _pngSize(Uint8List png) {
  final data = ByteData.sublistView(png);
  return (data.getUint32(16), data.getUint32(20));
}

void main() {
  final rect = ShapeElement(
      kind: ShapeKind.rectangle,
      x1: 0,
      y1: 0,
      x2: 100,
      y2: 50,
      color: 0xFF000000,
      width: 2);

  testWidgets('xuất toàn bộ nội dung: khung bao + lề 32, độ phân giải 2x',
      (tester) async {
    final camera = Camera();
    final png = await tester.runAsync(() => PngExporter.export(
          elements: [rect],
          camera: camera,
          palette: NotetiThemes.minimalDark.board,
          background: BoardBackground.squares,
          showIndices: true,
        ));
    expect(png, isNotNull);
    expect(png!.sublist(1, 4), 'PNG'.codeUnits);
    // Khung bao (đã nới nửa độ dày = 1) = 102 × 52, cộng lề 2 × 32, nhân 2.
    expect(_pngSize(png), ((102 + 64) * 2, (52 + 64) * 2));
    camera.dispose();
  });

  testWidgets('xuất vùng đang nhìn: đúng kích thước viewport × 2',
      (tester) async {
    final camera = Camera()
      ..viewport = const Size(400, 300)
      ..setView(const Offset(50, 20), 2);
    final png = await tester.runAsync(() => PngExporter.export(
          elements: [rect],
          camera: camera,
          palette: NotetiThemes.pastelRetro.board,
          background: BoardBackground.dots,
          showIndices: false,
          area: ExportArea.viewport,
        ));
    expect(_pngSize(png!), (800, 600));
    camera.dispose();
  });

  testWidgets('bảng trống → không xuất', (tester) async {
    final camera = Camera();
    final png = await tester.runAsync(() => PngExporter.export(
          elements: const [],
          camera: camera,
          palette: NotetiThemes.minimalLight.board,
          background: BoardBackground.plain,
          showIndices: false,
        ));
    expect(png, isNull);
    camera.dispose();
  });
}
