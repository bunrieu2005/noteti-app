import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/canvas/page_layout.dart';
import 'package:noteti/models/algebra/venn.dart';
import 'package:noteti/models/page_document.dart';
import 'package:noteti/models/stroke.dart';
import 'package:noteti/models/stroke_point.dart';
import 'package:noteti/storage/png_exporter.dart';
import 'package:noteti/ui/app_settings.dart';
import 'package:noteti/ui/theme/themes.dart';

const double _base = PageLayout.pageHeight;

Stroke _line(double y1, double y2) => Stroke(
      points: [StrokePoint(100, y1), StrokePoint(200, y2)],
      color: 0xFF1F1F1F,
      width: 3,
    );

/// Vẽ một nét bằng bút từ y1 xuống y2 trên trang đang chọn.
void _draw(DrawingController c, double y1, double y2) {
  c.beginStroke(StrokePoint(100, y1), pressureSensitive: false);
  for (var y = y1; y <= y2; y += 20) {
    c.extendStroke(StrokePoint(100, y));
  }
  c.extendStroke(StrokePoint(100, y2));
  c.endStroke();
}

/// (rộng, cao) đọc từ khối IHDR của PNG.
(int, int) _pngSize(Uint8List png) {
  final d = ByteData.sublistView(png);
  return (d.getUint32(16), d.getUint32(20));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PageGrowth', () {
    test('trong trang / chạm mép → chuẩn; lố → giãn theo bậc; có trần', () {
      expect(PageGrowth.heightFor(0), _base);
      expect(PageGrowth.heightFor(_base), _base);
      expect(PageGrowth.heightFor(_base + PageGrowth.tolerance), _base);
      expect(PageGrowth.heightFor(_base + 20), _base + PageGrowth.growStep);
      expect(PageGrowth.heightFor(_base + PageGrowth.growStep),
          _base + 2 * PageGrowth.growStep);
      expect(PageGrowth.heightFor(1e6), PageGrowth.maxHeight);
      expect(PageGrowth.heightOf([_line(10, 50), _line(30, _base + 100)]),
          _base + 2 * PageGrowth.growStep);
    });
  });

  group('PageStack', () {
    final s = PageStack([_base, 1000, _base]);

    test('gốc trang cộng dồn chiều cao + khe', () {
      expect(s.origin(0), Offset.zero);
      expect(s.top(1), _base + PageLayout.gap);
      expect(s.top(2), _base + 1000 + 2 * PageLayout.gap);
      expect(s.contentHeight, 2 * _base + 1000 + 2 * PageLayout.gap);
      expect(s.localRect(1).height, 1000);
      // Trang đều = bố cục cố định cũ.
      final u = PageStack.uniform(3);
      for (var i = 0; i < 3; i++) {
        expect(u.origin(i), PageLayout.origin(i));
      }
    });

    test('pageAt / nearestPage / visiblePages với trang dài', () {
      final top1 = s.top(1);
      expect(s.pageAt(Offset(10, top1 + 900)), 1); // phần dài thêm
      expect(s.pageAt(Offset(10, top1 - 2)), isNull); // khe
      expect(s.pageAt(Offset(10, s.top(2) + 5)), 2);
      expect(s.pageAt(Offset(10, s.contentHeight + 5)), isNull);
      expect(s.pageAt(const Offset(-1, 10)), isNull);
      expect(s.nearestPage(top1 - 1), 1);
      expect(s.nearestPage(top1 - PageLayout.gap + 1), 0);
      expect(s.nearestPage(1e9), 2);
      expect(s.nearestPage(-50), 0);
      expect(s.visiblePages(Rect.fromLTWH(0, top1 + 950, 100, 100)).toList(),
          [1, 2]);
      expect(
          s.visiblePages(Rect.fromLTWH(0, top1 + 10, 100, 10)).toList(), [1]);
    });
  });

  group('controller', () {
    test('vẽ lố mép dưới → trang giãn, trang sau dời xuống; Undo → co lại', () {
      // Tắt nắn hình: nét thẳng không bị đổi thành đoạn thẳng (thêm 1 bước
      // Undo).
      final c = DrawingController()
        ..smartShape = false
        ..loadPages([PageDocument(), PageDocument()]);
      final top1 = c.layout.top(1);
      _draw(c, _base - 100, _base + 60);
      expect(c.layout.height(0), _base + PageGrowth.growStep);
      expect(c.layout.top(1), top1 + PageGrowth.growStep);
      expect(identical(c.camera.pages, c.layout), isTrue);
      c.undo();
      expect(c.layout.height(0), _base);
      expect(c.layout.top(1), top1);
      c.redo();
      expect(c.layout.height(0), _base + PageGrowth.growStep);
      c.dispose();
    });

    test('mở file: chiều cao tính lại cho mọi trang từ nội dung', () {
      final c = DrawingController()
        ..loadPages([
          PageDocument(elements: [_line(0, 10)]),
          PageDocument(elements: [_line(0, _base + 300)]),
        ]);
      expect(c.layout.heights, [_base, _base + 3 * PageGrowth.growStep]);
      c.deletePage(0);
      expect(c.layout.heights, [_base + 3 * PageGrowth.growStep]);
      c.addPage();
      expect(c.layout.heights.last, _base);
      c.dispose();
    });

    test('kéo đối tượng lố mép dưới → giãn ngay khi kéo; chèn thì vừa trang',
        () {
      final c = DrawingController()
        ..insertAlgebra(VennDiagram.create(x: 100, y: 5000));
      final v = c.elements.single as VennDiagram;
      expect(v.bottom, lessThanOrEqualTo(_base)); // chèn: kẹp trong trang
      c.beginDrag(0, Offset(v.x + 5, v.y + 5), SelectionHandle.body);
      c.dragTo(Offset(v.x + 5, v.y + 5 + 400));
      expect(c.layout.height(0), greaterThan(_base));
      c.endDrag();
      final moved = c.elements.single as VennDiagram;
      expect(moved.y, v.y + 400);
      expect(c.layout.height(0), greaterThanOrEqualTo(moved.bottom));
      c.undo();
      expect(c.layout.height(0), _base);
      c.dispose();
    });
  });

  test('xuất PNG cả trang: gồm phần trang dài thêm', () async {
    final png = await PngExporter.export(
      elements: [_line(10, _base + 200)],
      palette: NotetiThemes.minimalLight.board,
      background: BoardBackground.plain,
      showIndices: false,
    );
    final (w, h) = _pngSize(png!);
    expect(w, (PageLayout.pageWidth * PngExporter.pixelRatio).ceil());
    expect(
        h, (PageGrowth.heightFor(_base + 200) * PngExporter.pixelRatio).ceil());
    expect(PageGrowth.heightFor(_base + 200), greaterThan(_base));
  });
}
