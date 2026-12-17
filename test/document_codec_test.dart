import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/models/array_element.dart';
import 'package:noteti/models/shape.dart';
import 'package:noteti/models/stroke.dart';
import 'package:noteti/models/stroke_point.dart';
import 'package:noteti/models/text_node.dart';
import 'package:noteti/storage/document_codec.dart';
import 'package:noteti/ui/app_settings.dart';

NotetiDocument _sample() => NotetiDocument(
      elements: [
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
      ],
      themeId: 'minimal-dark',
      background: BoardBackground.dots,
      showIndices: false,
      cameraX: -120.5,
      cameraY: 33,
      cameraScale: 1.5,
    );

void main() {
  test('lưu → mở lại giữ nguyên mọi loại phần tử và cấu hình', () {
    final doc = decodeDocument(encodeDocument(_sample()));
    expect(doc.themeId, 'minimal-dark');
    expect(doc.background, BoardBackground.dots);
    expect(doc.showIndices, isFalse);
    expect((doc.cameraX, doc.cameraY, doc.cameraScale), (-120.5, 33.0, 1.5));
    expect(doc.elements, hasLength(8));

    final s = doc.elements[0] as Stroke;
    expect(s.points.first.x, 1.23); // làm tròn 2 chữ số
    expect(s.pressureSensitive, isFalse);
    final p = doc.elements[1] as Stroke;
    expect(p.pressureSensitive, isTrue);
    expect(p.points.last.pressure, 0.75);

    expect(
        doc.elements.whereType<ShapeElement>().map((e) => e.kind).toList(),
        ShapeKind.values);
    expect((doc.elements[6] as TextElement).text, 'Xin chào\nnoteti');
    final a = doc.elements[7] as ArrayElement;
    expect(a.values, ['3', '', '7']);
    expect(a.cellWidth, 40);
  });

  test('nét vẽ lưu dạng mảng phẳng (file gọn)', () {
    final json = jsonDecode(encodeDocument(_sample())) as Map<String, Object?>;
    final first = (json['elements']! as List<Object?>).first as Map;
    expect(first['points'], [1.23, 5.68, 10, 20]);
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
    test('thiếu danh sách phần tử', () {
      expectBad('{"format":"noteti","version":1}', '"elements"');
    });
    test('loại phần tử lạ, báo đúng vị trí', () {
      expectBad(
          '{"format":"noteti","version":1,"elements":[{"type":"blob"}]}',
          'phần tử #1');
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

  test('thiếu settings/camera vẫn mở được với giá trị mặc định', () {
    final doc = decodeDocument('{"format":"noteti","version":1,"elements":[]}');
    expect(doc.elements, isEmpty);
    expect(doc.cameraScale, 1);
    expect(doc.background, isNull);
  });
}
