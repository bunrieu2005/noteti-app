// ignore_for_file: deprecated_member_use
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/main.dart';
import 'package:noteti/ui/eraser_icon.dart';

Future<void> _mouseDrag(WidgetTester tester, List<Offset> points) async {
  final g = await tester.startGesture(points.first,
      kind: PointerDeviceKind.mouse);
  for (final p in points.skip(1)) {
    await g.moveTo(p);
  }
  await g.up();
  await tester.pump();
}

IconButton _button(WidgetTester tester, IconData icon) =>
    tester.widget<IconButton>(find.widgetWithIcon(IconButton, icon));

void main() {
  testWidgets('Thanh công cụ hiện đủ và vẽ được 1 nét', (tester) async {
    await tester.pumpWidget(const NotetiApp());

    expect(find.byIcon(Icons.edit), findsOneWidget);
    expect(find.byType(EraserIcon), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(_button(tester, Icons.undo).onPressed, isNull);

    await _mouseDrag(tester, const [
      Offset(200, 300),
      Offset(260, 340),
      Offset(320, 300),
    ]);
    expect(_button(tester, Icons.undo).onPressed, isNotNull);
  });

  testWidgets('Ctrl + cuộn chuột đổi mức zoom', (tester) async {
    await tester.pumpWidget(const NotetiApp());
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(const Offset(400, 300)));
    await tester.sendEventToBinding(
        pointer.scroll(const Offset(0, -200))); // cuộn lên = phóng to
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(find.text('100%'), findsNothing);

    await tester.tap(find.byType(TextButton)); // reset
    await tester.pump();
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets('Vẽ khung (R) + vạch dọc (L) → Array; bấm đúp ô để gõ giá trị',
      (tester) async {
    await tester.pumpWidget(const NotetiApp());

    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await _mouseDrag(tester, const [Offset(200, 250), Offset(400, 300)]);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    await _mouseDrag(tester, const [Offset(300, 245), Offset(300, 305)]);

    // Bấm đúp vào ô thứ 2 (công cụ bút).
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await _mouseDrag(tester, const [Offset(350, 275)]);
    await tester.pump(const Duration(milliseconds: 50));
    await _mouseDrag(tester, const [Offset(350, 275)]);
    await tester.pump(); // post-frame: ô nhập xin focus
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), '7');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.byType(TextField), findsNothing);

    // Undo lần 1 bỏ giá trị, lần 2 tách Array → vẫn còn thao tác để undo.
    expect(_button(tester, Icons.undo).onPressed, isNotNull);
  });

  testWidgets('Gõ chữ không kích hoạt phím tắt; Esc xác nhận',
      (tester) async {
    await tester.pumpWidget(const NotetiApp());
    await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
    await tester.pump();

    await _mouseDrag(tester, const [Offset(200, 300)]);
    await tester.pump(); // post-frame: ô nhập xin focus
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ra');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR); // không được đổi sang chữ nhật
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(find.byType(TextField), findsNothing);
    expect(_button(tester, Icons.undo).onPressed, isNotNull);
    // Công cụ Văn bản vẫn được chọn.
    final textTool = _button(tester, Icons.title);
    expect(textTool.style?.backgroundColor?.resolve(<WidgetState>{}),
        isNotNull);
  });
}
