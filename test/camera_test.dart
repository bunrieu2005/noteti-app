import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/camera.dart';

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
}
