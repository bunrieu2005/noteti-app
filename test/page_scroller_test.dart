import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/canvas/page_scroller.dart';

/// Cuốn vở 4 trang, khung 800 × 600, đang ở đầu trang 1.
Future<DrawingController> _setUp(WidgetTester tester) async {
  final c = DrawingController();
  addTearDown(c.dispose);
  await tester.pumpWidget(PageScroller(
    controller: c,
    child: const SizedBox.expand(),
  ));
  c.camera.setViewport(const Size(800, 600));
  for (var i = 0; i < 3; i++) {
    c.addPage();
  }
  await tester.pumpAndSettle();
  c.goToPage(0);
  await tester.pumpAndSettle();
  return c;
}

Future<void> _wheel(WidgetTester tester, double dy) async {
  final pointer = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(pointer.hover(const Offset(400, 300)));
  await tester.sendEventToBinding(pointer.scroll(Offset(0, dy)));
}

void main() {
  testWidgets('bánh xe chuột trượt mượt tới đích thay vì nhảy nấc',
      (tester) async {
    final c = await _setUp(tester);
    final start = c.camera.offset.dy;

    await _wheel(tester, 100);
    await tester.pump(); // khung đầu của hoạt ảnh
    await tester.pump(const Duration(milliseconds: 40));
    final mid = c.camera.offset.dy;
    expect(mid, lessThan(start)); // đã bắt đầu đi xuống…
    expect(mid, greaterThan(start - 100)); // …nhưng chưa nhảy hết nấc

    await tester.pumpAndSettle();
    expect(c.camera.offset.dy, closeTo(start - 100, 1e-6));
  });

  testWidgets('lăn liên tiếp: quãng đường cộng dồn đủ', (tester) async {
    final c = await _setUp(tester);
    final start = c.camera.offset.dy;
    await _wheel(tester, 100);
    await tester.pump(const Duration(milliseconds: 30));
    await _wheel(tester, 100);
    await tester.pump(const Duration(milliseconds: 30));
    await _wheel(tester, 100);
    await tester.pumpAndSettle();
    expect(c.camera.offset.dy, closeTo(start - 300, 1e-6));
  });

  testWidgets('trang đang chọn đi theo khi cuộn, chỉ báo khi chỉ số đổi',
      (tester) async {
    final c = await _setUp(tester);
    expect(c.activePageIndex, 0);
    final seen = <int>[];
    c.addListener(() => seen.add(c.activePageIndex));

    // 6 nấc × 60px: giữa khung nhìn đi từ trang 1 sang trang 2, qua hàng
    // chục khung hình hoạt ảnh.
    for (var i = 0; i < 6; i++) {
      await _wheel(tester, 60);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(c.activePageIndex, 1);
    // 0 → 1 báo đúng một lần, không theo từng pixel cuộn.
    expect(seen, [1]);
  });

  testWidgets('Ctrl + bánh xe không cuộn (để dành cho zoom)', (tester) async {
    final c = await _setUp(tester);
    final start = c.camera.offset;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await _wheel(tester, 100);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(c.camera.offset, start);
  });

  testWidgets('bấm chuột (bắt đầu vẽ) dừng hoạt ảnh cuộn ngay', (tester) async {
    final c = await _setUp(tester);
    await _wheel(tester, 200);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    final g = await tester.startGesture(const Offset(400, 300),
        kind: PointerDeviceKind.mouse);
    final stopped = c.camera.offset;
    await tester.pump(const Duration(milliseconds: 200));
    expect(c.camera.offset, stopped);
    await g.up();
  });
}
