import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/page_layout.dart';
import 'package:noteti/geometry/element_transform.dart';
import 'package:noteti/models/shape.dart';
import 'package:noteti/models/stroke.dart';
import 'package:noteti/models/stroke_point.dart';

void main() {
  test('trang 16:9 xếp dọc, cách nhau gap', () {
    expect(PageLayout.pageWidth / PageLayout.pageHeight, closeTo(16 / 9, 1e-9));
    expect(PageLayout.origin(0), Offset.zero);
    expect(
        PageLayout.origin(2).dy, 2 * (PageLayout.pageHeight + PageLayout.gap));
    expect(PageLayout.contentHeight(3),
        3 * PageLayout.pageHeight + 2 * PageLayout.gap);
  });

  test('pageAt: trong trang / khe giữa / ngoài trang / quá trang cuối', () {
    expect(PageLayout.pageAt(const Offset(10, 10), 3), 0);
    expect(PageLayout.pageAt(const Offset(10, PageLayout.pageHeight + 5), 3),
        isNull);
    expect(PageLayout.pageAt(const Offset(10, PageLayout.stride + 1), 3), 1);
    expect(PageLayout.pageAt(const Offset(-1, 10), 3), isNull);
    expect(PageLayout.pageAt(const Offset(PageLayout.pageWidth + 1, 10), 3),
        isNull);
    expect(PageLayout.pageAt(const Offset(10, 3 * PageLayout.stride + 1), 3),
        isNull);
  });

  test('nearestPage kẹp trong phạm vi, khe chia đôi cho 2 trang', () {
    expect(PageLayout.nearestPage(-500, 3), 0);
    expect(PageLayout.nearestPage(99999, 3), 2);
    expect(PageLayout.nearestPage(PageLayout.pageHeight + 1, 3), 0);
    expect(PageLayout.nearestPage(PageLayout.stride - 1, 3), 1);
  });

  test('visiblePages chỉ trả các trang giao vùng nhìn', () {
    const r = Rect.fromLTWH(0, PageLayout.stride * 1.5, 100, PageLayout.stride);
    expect(PageLayout.visiblePages(r, 5).toList(), [1, 2]);
    expect(PageLayout.visiblePages(r, 2).toList(), [1]);
  });

  test('transformElement dịch + co mọi tọa độ và độ dày', () {
    final s =
        Stroke(points: const [StrokePoint(10, 20, 0.3)], color: 1, width: 4);
    final t = transformElement(s, 0.5, 100, 200) as Stroke;
    expect(t.points.single.x, 105);
    expect(t.points.single.y, 210);
    expect(t.points.single.pressure, 0.3);
    expect(t.width, 2);
  });

  test('fitIntoBox giữ nguyên tỉ lệ khi nội dung đã vừa khung', () {
    final line = ShapeElement(
        kind: ShapeKind.line,
        x1: 0,
        y1: 0,
        x2: 200,
        y2: 100,
        color: 0,
        width: 2);
    final out =
        fitIntoBox([line], width: 1280, height: 720).single as ShapeElement;
    expect(out.x2 - out.x1, 200);
    expect(out.bounds.left, closeTo(40, 1e-9));
  });
}
