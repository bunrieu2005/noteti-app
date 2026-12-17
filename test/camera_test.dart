import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/camera.dart';
import 'package:noteti/canvas/page_layout.dart';

void main() {
  test('toWorld / toScreen là nghịch đảo của nhau', () {
    final cam = Camera()
      ..panBy(const Offset(30, -20))
      ..zoomAt(const Offset(100, 100), 2.5);
    const p = Offset(123, 456);
    final back = cam.toScreen(cam.toWorld(p));
    expect(back.dx, closeTo(p.dx, 1e-9));
    expect(back.dy, closeTo(p.dy, 1e-9));
  });

  test('zoom giữ nguyên điểm dưới con trỏ', () {
    final cam = Camera()..panBy(const Offset(50, 80));
    const focal = Offset(300, 200);
    final before = cam.toWorld(focal);
    cam.zoomAt(focal, 1.7);
    final after = cam.toWorld(focal);
    expect(after.dx, closeTo(before.dx, 1e-9));
    expect(after.dy, closeTo(before.dy, 1e-9));
  });

  test('zoom bị giới hạn và reset về đúng 100%', () {
    final cam = Camera()..zoomAt(Offset.zero, 1000);
    expect(cam.scale, Camera.maxScale);
    cam.zoomAt(Offset.zero, 1e-6);
    expect(cam.scale, Camera.minScale);
    cam.resetZoom(const Offset(400, 300));
    expect(cam.scale, 1);
  });

  group('cuốn vở', () {
    TestWidgetsFlutterBinding.ensureInitialized(); // setViewport hẹn notify

    test('mặc định vừa chiều rộng trang, căn giữa ngang, 100%', () {
      final cam = Camera()..setViewport(const Size(1000, 700));
      const expected = (1000 - 2 * Camera.margin) / PageLayout.pageWidth;
      expect(cam.scale, closeTo(expected, 1e-9));
      expect(cam.zoomPercent, 100);
      final page = cam.toScreenRect(PageLayout.pageRect(0));
      expect(page.left, closeTo(Camera.margin, 1e-9));
      expect(page.right, closeTo(1000 - Camera.margin, 1e-9));
      expect(page.top, closeTo(Camera.margin, 1e-9));
      cam.dispose();
    });

    test('đổi kích thước cửa sổ → tự co lại vừa trang', () {
      final cam = Camera()..setViewport(const Size(1000, 700));
      cam.setViewport(const Size(600, 700));
      expect(cam.zoomPercent, 100);
      final page = cam.toScreenRect(PageLayout.pageRect(0));
      expect(page.width, closeTo(600 - 2 * Camera.margin, 1e-6));
      cam.dispose();
    });

    test('zoom bị giới hạn 25%–400% so với vừa trang', () {
      final cam = Camera()..setViewport(const Size(1000, 700));
      cam.zoomAt(const Offset(500, 350), 1000);
      expect(cam.zoomPercent, 400);
      cam.zoomAt(const Offset(500, 350), 1e-6);
      expect(cam.zoomPercent, 25);
      cam.dispose();
    });

    test('cuộn bị giới hạn trong dải trang', () {
      final cam = Camera()
        ..pageCount = 3
        ..setViewport(const Size(1000, 700));
      cam.panBy(const Offset(0, 5000)); // kéo quá trang đầu
      expect(cam.offset.dy, Camera.margin);
      cam.panBy(const Offset(0, -99999)); // kéo quá trang cuối
      final bottom = cam.toScreen(Offset(0, PageLayout.contentHeight(3))).dy;
      expect(bottom, closeTo(700 - Camera.margin, 1e-6));
      cam.panBy(const Offset(300, 0)); // trang vừa khung → không trôi ngang
      expect(cam.toScreen(Offset.zero).dx, closeTo(Camera.margin, 1e-9));
      cam.dispose();
    });

    test('scrollToPage đưa trang lên trên cùng', () {
      final cam = Camera()
        ..pageCount = 4
        ..setViewport(const Size(1000, 700))
        ..scrollToPage(2);
      expect(
          cam.toScreen(PageLayout.origin(2)).dy, closeTo(Camera.margin, 1e-6));
      cam.dispose();
    });
  });
}
