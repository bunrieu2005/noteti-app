import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/geometry/image_geometry.dart';

void main() {
  group('placeImage', () {
    test('ảnh nhỏ giữ nguyên cỡ (1 px = 1 đơn vị), tâm đặt đúng chỗ', () {
      final r = placeImage(
        pixelWidth: 200,
        pixelHeight: 100,
        pageWidth: 1280,
        pageHeight: 720,
        centerX: 640,
        centerY: 360,
      );
      expect(r, (x: 540.0, y: 310.0, width: 200.0, height: 100.0));
    });

    test('ảnh to thu nhỏ đều cho vừa 90% trang, giữ tỉ lệ', () {
      final r = placeImage(
        pixelWidth: 3840,
        pixelHeight: 2160,
        pageWidth: 1280,
        pageHeight: 720,
        centerX: 640,
        centerY: 360,
      );
      expect(r.width, closeTo(1152, 1e-9));
      expect(r.height, closeTo(648, 1e-9));
      expect(r.width / r.height, closeTo(3840 / 2160, 1e-9));
      expect(r.x, closeTo(64, 1e-9));
      expect(r.y, closeTo(36, 1e-9));
    });

    test('tâm sát mép → dịch cho ảnh nằm trọn trong trang', () {
      final r = placeImage(
        pixelWidth: 200,
        pixelHeight: 100,
        pageWidth: 1280,
        pageHeight: 720,
        centerX: 1270,
        centerY: 5,
      );
      expect(r.x, 1080);
      expect(r.y, 0);
    });
  });

  group('resizeKeepingAspect', () {
    const box = (x: 100.0, y: 100.0, width: 200.0, height: 100.0);

    test('kéo góc dưới phải: góc trên trái đứng yên, giữ tỉ lệ', () {
      final r = resizeKeepingAspect(box, 2, 500, 150);
      expect(r.x, 100);
      expect(r.y, 100);
      expect(r.width, 400);
      expect(r.height, 200);
    });

    test('kéo góc trên trái: góc dưới phải đứng yên', () {
      final r = resizeKeepingAspect(box, 0, 200, 150);
      expect(r.x + r.width, 300);
      expect(r.y + r.height, 200);
      expect(r.width, 100);
      expect(r.height, 50);
    });

    test('kéo ngược quá góc đối diện → dừng ở cỡ tối thiểu', () {
      final r = resizeKeepingAspect(box, 2, 0, 0, minSide: 16);
      expect(r.height, 16);
      expect(r.width, 32);
      expect(r.x, 100);
      expect(r.y, 100);
    });
  });

  test('cornerAt tìm góc trong vùng dung sai', () {
    const box = (x: 0.0, y: 0.0, width: 100.0, height: 50.0);
    expect(cornerAt(box, 2, -3, 8), 0);
    expect(cornerAt(box, 104, 1, 8), 1);
    expect(cornerAt(box, 99, 55, 8), 2);
    expect(cornerAt(box, -5, 47, 8), 3);
    expect(cornerAt(box, 50, 25, 8), isNull);
  });

  group('resizeEdges (kéo tự do)', () {
    const box = (x: 100.0, y: 100.0, width: 200.0, height: 100.0);

    test('cạnh phải chỉ đổi chiều rộng', () {
      expect(resizeEdges(box, 350, 999, right: true),
          (x: 100.0, y: 100.0, width: 250.0, height: 100.0));
    });

    test('cạnh trên chỉ đổi chiều cao, cạnh dưới đứng yên', () {
      expect(resizeEdges(box, -5, 50, top: true),
          (x: 100.0, y: 50.0, width: 200.0, height: 150.0));
    });

    test('góc dưới-trái đổi 2 chiều độc lập', () {
      expect(resizeEdges(box, 50, 300, left: true, bottom: true),
          (x: 50.0, y: 100.0, width: 250.0, height: 200.0));
    });

    test('kéo quá cạnh đối diện → dừng ở cỡ tối thiểu, không lật', () {
      final r = resizeEdges(box, 900, 900,
          left: true, top: true, minWidth: 40, minHeight: 40);
      expect(r, (x: 260.0, y: 160.0, width: 40.0, height: 40.0));
    });
  });
}
