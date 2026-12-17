import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/models/shape.dart';
import 'package:noteti/storage/png_exporter.dart';
import 'package:noteti/ui/app_settings.dart';
import 'package:noteti/ui/theme/themes.dart';

/// Đọc kích thước ảnh từ header PNG (IHDR).
(int, int) _pngSize(Uint8List png) {
  final data = ByteData.sublistView(png);
  return (data.getUint32(16), data.getUint32(20));
}

ShapeElement _rect(double x, double y) => ShapeElement(
    kind: ShapeKind.rectangle,
    x1: x,
    y1: y,
    x2: x + 100,
    y2: y + 50,
    color: 0xFF000000,
    width: 2);

void main() {
  testWidgets('mặc định xuất đúng khung trang 16:9 ở 2x (2560 × 1440)',
      (tester) async {
    final png = await tester.runAsync(() => PngExporter.export(
          elements: [_rect(100, 100)],
          palette: NotetiThemes.pastelRetro.board,
          background: BoardBackground.dots,
          showIndices: true,
        ));
    expect(png, isNotNull);
    expect(png!.sublist(1, 4), 'PNG'.codeUnits);
    expect(_pngSize(png), (2560, 1440));
  });

  testWidgets('trang trống vẫn xuất được cả khung trang', (tester) async {
    final png = await tester.runAsync(() => PngExporter.export(
          elements: const [],
          palette: NotetiThemes.minimalDark.board,
          background: BoardBackground.squares,
          showIndices: false,
        ));
    expect(_pngSize(png!), (2560, 1440));
  });

  testWidgets('vùng có nét: khung bao + lề 32, độ phân giải 2x',
      (tester) async {
    final png = await tester.runAsync(() => PngExporter.export(
          elements: [_rect(100, 100)],
          palette: NotetiThemes.minimalLight.board,
          background: BoardBackground.plain,
          showIndices: false,
          area: ExportArea.content,
        ));
    // Khung bao (đã nới nửa độ dày = 1) = 102 × 52, cộng lề 2 × 32, nhân 2.
    expect(_pngSize(png!), ((102 + 64) * 2, (52 + 64) * 2));
  });

  testWidgets('vùng có nét bị cắt theo khung trang', (tester) async {
    final png = await tester.runAsync(() => PngExporter.export(
          elements: [_rect(0, 0)],
          palette: NotetiThemes.minimalLight.board,
          background: BoardBackground.plain,
          showIndices: false,
          area: ExportArea.content,
        ));
    // Bao −1..101 × −1..51, nới lề → −33..133 × −33..83, cắt từ 0.
    expect(_pngSize(png!), (133 * 2, 83 * 2));
  });

  testWidgets('vùng có nét của trang trống → không xuất', (tester) async {
    final png = await tester.runAsync(() => PngExporter.export(
          elements: const [],
          palette: NotetiThemes.minimalLight.board,
          background: BoardBackground.plain,
          showIndices: false,
          area: ExportArea.content,
        ));
    expect(png, isNull);
  });
}
