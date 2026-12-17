import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/page_layout.dart';
import 'package:noteti/models/array_element.dart';
import 'package:noteti/models/page_document.dart';
import 'package:noteti/models/shape.dart';
import 'package:noteti/models/stroke.dart';
import 'package:noteti/models/stroke_point.dart';
import 'package:noteti/models/text_node.dart';
import 'package:noteti/storage/document_codec.dart';
import 'package:noteti/ui/app_settings.dart';

NotetiDocument _sample() => NotetiDocument(
      pages: [
        PageDocument(id: 'trang-a', elements: [
          Stroke(
            points: const [StrokePoint(1.234, 5.678), StrokePoint(10, 20)],
            color: 0xFF1F1F1F,
            width: 3,
          ),
          Stroke(
            points: const [StrokePoint(0, 0, 0.25), StrokePoint(5, 5, 0.75)],
            color: 0xFFE53935,
            width: 4,
            pressureSensitive: true,
          ),
          for (final kind in ShapeKind.values)
            ShapeElement(
                kind: kind,
                x1: 0,
                y1: 0,
                x2: 100,
                y2: 50,
                color: 0xFF1E88E5,
                width: 2),
          TextElement(
              x: 10,
              y: 20,
              text: 'Xin chào\nnoteti',
              fontSize: 20,
              color: 0xFF000000,
              width: 80,
              height: 52),
          ArrayElement(
              x: 0,
              y: 100,
              cellWidth: 40,
              height: 40,
              values: const ['3', '', '7'],
              color: 0xFF000000,
              strokeWidth: 2),
        ]),
        PageDocument(id: 'trang-b'),
      ],
      activePage: 1,
      themeId: 'minimal-dark',
      background: BoardBackground.dots,
      showIndices: false,
    );

void main() {
  test('lưu → mở lại giữ nguyên các trang, mọi loại phần tử và cấu hình', () {
    final doc = decodeDocument(encodeDocument(_sample()));
    expect(doc.themeId, 'minimal-dark');
    expect(doc.background, BoardBackground.dots);
    expect(doc.showIndices, isFalse);
    expect(doc.activePage, 1);
    expect(doc.pages.map((p) => p.id), ['trang-a', 'trang-b']);
    expect(doc.pages[1].elements, isEmpty);

    final elements = doc.pages[0].elements;
    expect(elements, hasLength(8));
    final s = elements[0] as Stroke;
    expect(s.points.first.x, 1.23); // làm tròn 2 chữ số
    expect(s.pressureSensitive, isFalse);
    final p = elements[1] as Stroke;
    expect(p.pressureSensitive, isTrue);
    expect(p.points.last.pressure, 0.75);

    expect(elements.whereType<ShapeElement>().map((e) => e.kind).toList(),
        ShapeKind.values);
    expect((elements[6] as TextElement).text, 'Xin chào\nnoteti');
    final a = elements[7] as ArrayElement;
    expect(a.values, ['3', '', '7']);
    expect(a.cellWidth, 40);
  });

  test('định dạng v2: có "pages", nét vẽ lưu dạng mảng phẳng (file gọn)', () {
    final json = jsonDecode(encodeDocument(_sample())) as Map<String, Object?>;
    expect(json['version'], currentVersion);
    expect(json.containsKey('elements'), isFalse);
    final pages = json['pages']! as List<Object?>;
    expect(pages, hasLength(2));
    final first =
        ((pages.first! as Map)['elements']! as List<Object?>).first as Map;
    expect(first['points'], [1.23, 5.68, 10, 20]);
  });

  group('tương thích file v1 (bảng vô hạn, chưa có "pages")', () {
    test('gói toàn bộ nội dung vào Trang 1, dời về lề 40', () {
      final doc = decodeDocument('{"format":"noteti","version":1,'
          '"camera":{"x":10,"y":20,"scale":2},"elements":['
          '{"type":"shape","kind":"line","x1":-500,"y1":-300,'
          '"x2":-400,"y2":-250,"color":0,"width":2}]}');
      expect(doc.pages, hasLength(1));
      expect(doc.activePage, 0);
      final line = doc.pages.single.elements.single as ShapeElement;
      // Bao −501..−399 × −301..−249 → góc trên trái về (40, 40), không co.
      expect(line.bounds.left, closeTo(40, 1e-9));
      expect(line.bounds.top, closeTo(40, 1e-9));
      expect(line.x2 - line.x1, closeTo(100, 1e-9));
      expect(line.width, 2);
    });

    test('nội dung lớn hơn trang → thu nhỏ đều cho vừa khung', () {
      final doc = decodeDocument('{"format":"noteti","version":1,"elements":['
          '{"type":"stroke","color":0,"width":4,'
          '"points":[0,0, 6000,0, 6000,1000]},'
          '{"type":"text","x":100,"y":100,"text":"A","fontSize":40,'
          '"color":0,"width":30,"height":52}]}');
      final page = doc.pages.single;
      for (final e in page.elements) {
        expect(e.bounds.left, greaterThanOrEqualTo(40 - 1e-9));
        expect(e.bounds.top, greaterThanOrEqualTo(40 - 1e-9));
        expect(e.bounds.right,
            lessThanOrEqualTo(PageLayout.pageWidth - 40 + 1e-9));
        expect(e.bounds.bottom,
            lessThanOrEqualTo(PageLayout.pageHeight - 40 + 1e-9));
      }
      final text = page.elements[1] as TextElement;
      expect(text.fontSize, lessThan(40)); // cỡ chữ co cùng tỉ lệ
    });

    test('file v1 trống → 1 trang trống', () {
      final doc =
          decodeDocument('{"format":"noteti","version":1,"elements":[]}');
      expect(doc.pages, hasLength(1));
      expect(doc.pages.single.elements, isEmpty);
      expect(doc.background, isNull);
    });
  });

  test('id trang trùng / thiếu → cấp id mới; activePage ngoài phạm vi → kẹp',
      () {
    final doc = decodeDocument('{"format":"noteti","version":2,'
        '"activePage":9,"pages":['
        '{"id":"x","elements":[]},{"id":"x","elements":[]},{"elements":[]}]}');
    expect(doc.pages, hasLength(3));
    expect(doc.pages.map((p) => p.id).toSet(), hasLength(3));
    expect(doc.pages.first.id, 'x');
    expect(doc.activePage, 2);
  });

  test('"pages" rỗng → vẫn có 1 trang', () {
    final doc = decodeDocument('{"format":"noteti","version":2,"pages":[]}');
    expect(doc.pages, hasLength(1));
  });

  group('file hỏng / sai định dạng → FormatException, không crash', () {
    void expectBad(String source, String messagePart) {
      expect(
        () => decodeDocument(source),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains(messagePart))),
      );
    }

    test('không phải JSON', () => expectBad('{oops', 'JSON'));
    test('JSON nhưng không phải file noteti',
        () => expectBad('{"hello": 1}', 'noteti'));
    test('phiên bản mới hơn', () {
      expectBad('{"format":"noteti","version":99,"elements":[]}', 'mới hơn');
    });
    test('v1 thiếu danh sách phần tử', () {
      expectBad('{"format":"noteti","version":1}', '"elements"');
    });
    test('v2: "pages" không phải danh sách', () {
      expectBad('{"format":"noteti","version":2,"pages":{}}', '"pages"');
    });
    test('v2: trang thiếu "elements", báo đúng trang', () {
      expectBad('{"format":"noteti","version":2,"pages":[{"elements":[]},{}]}',
          'trang 2');
    });
    test('loại phần tử lạ, báo đúng trang và vị trí', () {
      expectBad(
          '{"format":"noteti","version":2,"pages":[{"elements":[]},'
              '{"elements":[{"type":"blob"}]}]}',
          'trang 2, phần tử #1');
    });
    test('nét có số tọa độ lẻ', () {
      expectBad(
          '{"format":"noteti","version":1,"elements":'
              '[{"type":"stroke","color":0,"width":2,"points":[1,2,3]}]}',
          'điểm');
    });
    test('độ dày âm', () {
      expectBad(
          '{"format":"noteti","version":1,"elements":[{"type":"shape",'
              '"kind":"line","x1":0,"y1":0,"x2":1,"y2":1,"color":0,"width":-1}]}',
          '"width"');
    });
  });
}
