// ignore_for_file: deprecated_member_use
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/code_editor_overlay.dart';
import 'package:noteti/canvas/drawing_canvas.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/canvas/page_layout.dart';
import 'package:noteti/geometry/sim_layout.dart';
import 'package:noteti/main.dart';
import 'package:noteti/models/sim/sim_array.dart';
import 'package:noteti/models/sim/sim_element.dart';
import 'package:noteti/models/sim/sim_graph.dart';
import 'package:noteti/models/sim/sim_stack_queue.dart';
import 'package:noteti/models/sim/sim_var.dart';
import 'package:noteti/ui/board_viewport.dart';
import 'package:noteti/ui/classic/classic_frame.dart';
import 'package:noteti/ui/classic/classic_menu_bar.dart';
import 'package:noteti/ui/classic/palette_bar.dart';
import 'package:noteti/ui/classic/retro_box.dart';
import 'package:noteti/ui/eraser_icon.dart';
import 'package:noteti/ui/page_overview.dart';
import 'package:noteti/ui/selection_toolbar.dart';
import 'package:noteti/ui/theme/themes.dart';

Future<void> _mouseDrag(WidgetTester tester, List<Offset> points) async {
  final g =
      await tester.startGesture(points.first, kind: PointerDeviceKind.mouse);
  for (final p in points.skip(1)) {
    await g.moveTo(p);
  }
  await g.up();
  await tester.pump();
}

IconButton _button(WidgetTester tester, IconData icon) =>
    tester.widget<IconButton>(find.widgetWithIcon(IconButton, icon));

RetroButton _retro(WidgetTester tester, String tooltip) =>
    tester.widget<RetroButton>(find.ancestor(
        of: find.byTooltip(tooltip), matching: find.byType(RetroButton)));

const _minimal = NotetiApp(initialTheme: NotetiThemes.minimalLight);

const _openOverview = 'Tổng quan: xem lưới mọi trang';

/// Tooltip ô "Hình học" khi đang kéo vẽ một hình cơ bản.
const _drawing = 'Toán (M) — đang vẽ:';
const _closeOverview = 'Đóng Tổng quan, quay lại viết (Esc)';

final _thumbnails = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is PageThumbnailPainter);

void main() {
  group('Minimal Light (thanh nổi)', () {
    testWidgets('Thanh công cụ hiện đủ và vẽ được 1 nét', (tester) async {
      await tester.pumpWidget(_minimal);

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
      await tester.pumpWidget(_minimal);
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
      await tester.pumpWidget(_minimal);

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
      await tester.pumpWidget(_minimal);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
      await tester.pump();

      await _mouseDrag(tester, const [Offset(200, 300)]);
      await tester.pump(); // post-frame: ô nhập xin focus
      expect(find.byType(TextField), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'ra');
      await tester.sendKeyEvent(
          LogicalKeyboardKey.keyR); // không được đổi sang chữ nhật
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(find.byType(TextField), findsNothing);
      expect(_button(tester, Icons.undo).onPressed, isNotNull);
      // Công cụ Văn bản vẫn được chọn.
      final textTool = _button(tester, Icons.title);
      expect(
          textTool.style?.backgroundColor?.resolve(<WidgetState>{}), isNotNull);
    });

    testWidgets(
        'Bấm 1 lần vào chữ → chọn + thanh nổi; đổi font, Delete, bấm đúp sửa',
        (tester) async {
      await tester.pumpWidget(_minimal);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
      await _mouseDrag(tester, const [Offset(200, 300)]);
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'abc');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      final toolbar = find.byType(SelectionToolbar);
      expect(find.descendant(of: toolbar, matching: find.text('Viết tay')),
          findsNothing);

      // 1 click → chọn, hiện thanh nổi (không mở ô nhập).
      await tester.pump(const Duration(seconds: 1)); // tránh tính là bấm đúp
      await _mouseDrag(tester, const [Offset(206, 300)]);
      expect(find.byType(TextField), findsNothing);
      final handFont =
          find.descendant(of: toolbar, matching: find.text('Viết tay'));
      expect(handFont, findsOneWidget);

      await tester.tap(handFont);
      await tester.pump();
      expect(find.byType(TextField), findsNothing);

      // Bấm đúp → sửa nội dung tại chỗ.
      await tester.pump(const Duration(seconds: 1));
      await _mouseDrag(tester, const [Offset(206, 300)]);
      await _mouseDrag(tester, const [Offset(206, 300)]);
      await tester.pump();
      expect(find.byType(TextField), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      // Vẫn đang chọn → Delete xóa; Ctrl+Z khôi phục.
      expect(find.descendant(of: toolbar, matching: find.text('Viết tay')),
          findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      expect(find.descendant(of: toolbar, matching: find.text('Viết tay')),
          findsNothing);
    });
    testWidgets('Ctrl+V code C++ → khối code + thanh nổi; bấm đúp sửa, Tab',
        (tester) async {
      String? clipboard = '#include <iostream>\r\nint main() {\r\n'
          '\treturn 0;\r\n}\r\n';
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') {
          return clipboard == null
              ? null
              : <String, Object?>{'text': clipboard};
        }
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));

      await tester.pumpWidget(_minimal);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();

      final toolbar = find.byType(SelectionToolbar);
      for (final label in ['C', 'C++', 'Python', 'Copy']) {
        expect(find.descendant(of: toolbar, matching: find.text(label)),
            findsOneWidget);
      }
      // Copy trên thanh nổi → clipboard (đã chuẩn hóa Tab / CRLF).
      await tester
          .tap(find.descendant(of: toolbar, matching: find.text('Copy')));
      await tester.pumpAndSettle();
      expect(clipboard, '#include <iostream>\nint main() {\n    return 0;\n}');

      // Công cụ Chọn, bấm đúp khối code (giữa vùng nhìn) → sửa tại chỗ.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      final c =
          tester.widget<DrawingCanvas>(find.byType(DrawingCanvas)).controller;
      final center = c.camera.toScreen(PageLayout.origin(0) +
          DrawingController.frameOf(c.elements.single).center);
      await tester.pump(const Duration(seconds: 1));
      await _mouseDrag(tester, [center]);
      await _mouseDrag(tester, [center]);
      await tester.pump();
      expect(find.byType(CodeEditBox), findsOneWidget);
      final field = find.descendant(
          of: find.byType(CodeEditBox), matching: find.byType(EditableText));
      final input = tester.widget<EditableText>(field).controller;
      input.selection = const TextSelection.collapsed(offset: 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(input.text, startsWith('    #include'));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byType(CodeEditBox), findsNothing);
      expect(find.descendant(of: toolbar, matching: find.text('C++')),
          findsOneWidget);
    });
    testWidgets(
        'Mảng: Tăng dần sắp giá trị đã gõ; Giảm dần khi trống → '
        'số ngẫu nhiên giảm dần', (tester) async {
      await tester.pumpWidget(_minimal);
      final c =
          tester.widget<DrawingCanvas>(find.byType(DrawingCanvas)).controller;

      await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextField, 'Giá trị'), '1 2 4 2 5');
      await tester.tap(find.text('Tăng dần'));
      await tester.pump();
      await tester.tap(find.text('Chèn'));
      await tester.pumpAndSettle();
      expect((c.elements.last as SimArray).values, ['1', '2', '2', '4', '5']);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
      await tester.pumpAndSettle();
      // Tích Tăng dần rồi Giảm dần → chỉ còn Giảm dần.
      await tester.tap(find.text('Tăng dần'));
      await tester.tap(find.text('Giảm dần'));
      await tester.pump();
      await tester.tap(find.text('Chèn'));
      await tester.pumpAndSettle();
      final v = (c.elements.last as SimArray).values.map(int.parse).toList();
      expect(v.length, 8);
      expect(v, [...v]..sort((a, b) => b.compareTo(a)));
    });

    testWidgets('Mảng: nút Biến thay Xóa màu; chỉ hỏi tên → biến độc lập',
        (tester) async {
      await tester.pumpWidget(_minimal);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chèn'));
      await tester.pumpAndSettle();
      final c =
          tester.widget<DrawingCanvas>(find.byType(DrawingCanvas)).controller;
      final toolbar = find.byType(SelectionToolbar);
      expect(find.byTooltip('Xóa màu mọi ô'), findsNothing);
      final btn = find.descendant(of: toolbar, matching: find.text('Biến'));
      await tester.ensureVisible(btn);
      await tester.tap(btn);
      await tester.pumpAndSettle();
      // Chỉ có ô tên, không có ô giá trị.
      expect(find.widgetWithText(TextField, 'Giá trị'), findsNothing);
      await tester.enterText(
          find.widgetWithText(TextField, 'Tên biến'), 'sum, ans');
      await tester.tap(find.text('Đặt'));
      await tester.pumpAndSettle();
      expect(c.elements.length, 3);
      expect([for (final e in c.elements.skip(1)) (e as SimVar).name],
          ['sum', 'ans']);
      expect((c.elements.last as SimVar).value, '');
      // Biến đang chọn: thanh nổi có Đổi tên, không có nút Biến.
      expect(find.byTooltip('Đổi tên "ans"'), findsOneWidget);
      expect(find.descendant(of: toolbar, matching: find.text('Biến')),
          findsNothing);
    });

    testWidgets('D → Mô phỏng mảng: thanh nổi, chuột phải tô màu, con trỏ',
        (tester) async {
      await tester.pumpWidget(_minimal);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
      await tester.pumpAndSettle();
      // D chỉ mở form Mảng 1 chiều (không có lựa chọn loại khác).
      expect(find.text('Mảng 1 chiều'), findsOneWidget);
      expect(find.text('Ngăn xếp (Stack)'), findsNothing);
      // Không còn ngẫu nhiên / khoảng Từ–Đến / dòng hướng dẫn.
      expect(find.text('Ngẫu nhiên'), findsNothing);
      expect(find.text('Từ'), findsNothing);
      expect(find.textContaining('Bấm ô'), findsNothing);
      await tester.enterText(find.widgetWithText(TextField, 'Tên mảng'), 'a');
      await tester.enterText(
          find.widgetWithText(TextField, 'Giá trị'), '5, 2, 9, 1, 7');
      await tester.pump();
      await tester.tap(find.text('Chèn'));
      await tester.pumpAndSettle();

      final c =
          tester.widget<DrawingCanvas>(find.byType(DrawingCanvas)).controller;
      final a = c.elements.single as SimArray;
      expect(a.values, ['5', '2', '9', '1', '7']);
      expect(a.name, 'a');
      final toolbar = find.byType(SelectionToolbar);
      expect(find.descendant(of: toolbar, matching: find.text('mid')),
          findsOneWidget);

      // Chuột phải vào ô 2 → vàng (đang xét) và chọn ô đó.
      final b = simCellBox(a, 2);
      final cell = c.camera.toScreen(
          PageLayout.origin(0) + Offset(b.x + b.width / 2, b.y + b.height / 2));
      final g = await tester.startGesture(cell,
          kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
      await g.up();
      await tester.pump();
      expect((c.elements.single as SimArray).marks[2], CellMark.active);
      expect(c.simFocus, 2);

      // Con trỏ i thêm tại ô đang chọn; Ctrl+Z gỡ từng bước.
      await tester.tap(find.descendant(of: toolbar, matching: find.text('i')));
      await tester.pump();
      expect((c.elements.single as SimArray).pointer('i')?.index, 2);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      final undone = c.elements.single as SimArray;
      expect(undone.pointers, isEmpty);
      expect(undone.marks[2], CellMark.none);
    });
    testWidgets('Stack: gõ giá trị + Enter → Push; Pop; Ctrl+Z từng bước',
        (tester) async {
      await tester.pumpWidget(_minimal);
      await _openSimFromPanel(tester, 'Ngăn xếp / Hàng đợi');
      expect(find.text('Ngăn xếp / Hàng đợi'), findsOneWidget); // tiêu đề
      expect(find.text('Ngăn xếp (Stack)'), findsOneWidget);
      expect(find.text('Mảng 1 chiều'), findsNothing);
      await tester.enterText(
          find.widgetWithText(TextField, 'Giá trị'), '3, 7, 1');
      await tester.tap(find.text('Chèn'));
      await tester.pumpAndSettle();

      final c =
          tester.widget<DrawingCanvas>(find.byType(DrawingCanvas)).controller;
      SimStack stack() => c.elements.single as SimStack;
      expect(stack().items, ['3', '7', '1']);

      final toolbar = find.byType(SelectionToolbar);
      final field =
          find.descendant(of: toolbar, matching: find.byType(TextField));
      await tester.enterText(field, '42');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(stack().items, ['3', '7', '1', '42']);
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);

      await tester
          .tap(find.descendant(of: toolbar, matching: find.text('Pop')));
      await tester.pump();
      expect(stack().items, ['3', '7', '1']);
      expect(stack().lastOut, '42');

      // Undo lùi đúng bước Pop.
      c.undo();
      await tester.pump();
      expect(stack().items, ['3', '7', '1', '42']);
    });
    testWidgets('Đồ thị: Nối cạnh bấm 2 đỉnh, Esc thoát, Delete xóa đỉnh',
        (tester) async {
      await tester.pumpWidget(_minimal);
      await _openSimFromPanel(tester, 'Cây nhị phân');
      await tester.tap(find.text('Chèn'));
      await tester.pumpAndSettle();

      final c =
          tester.widget<DrawingCanvas>(find.byType(DrawingCanvas)).controller;
      SimGraph graph() => c.elements.single as SimGraph;
      expect(graph().vertices.length, 7);
      Offset vertex(int i) => c.camera.toScreen(PageLayout.origin(0) +
          Offset(graph().center(i).x, graph().center(i).y));

      final toolbar = find.byType(SelectionToolbar);
      final connect =
          find.descendant(of: toolbar, matching: find.text('Nối cạnh'));
      await tester.ensureVisible(connect);
      await tester.tap(connect);
      await tester.pump();
      expect(c.simConnectMode, isTrue);
      for (final v in [4, 3]) {
        await tester.pump(const Duration(seconds: 1));
        await _mouseDrag(tester, [vertex(v)]);
      }
      expect(graph().edgeIndex(3, 4), greaterThanOrEqualTo(0));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(c.simConnectMode, isFalse);
      expect(c.selectedSim, isNotNull);

      await tester.pump(const Duration(seconds: 1));
      await _mouseDrag(tester, [vertex(4)]);
      expect(c.simFocus, 4);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      expect(graph().vertices.length, 6);
      expect(graph().edgeIndex(3, 4), -1);
    });
  });

  group('Pastel Retro (khung retro, mặc định)', () {
    testWidgets('Mặc định hiện khung: menu, cột công cụ, bảng màu',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());

      for (final menu in ['File', 'Edit', 'View', 'Theme']) {
        expect(find.text(menu), findsOneWidget);
      }
      for (final label in [
        'Bút',
        'Tẩy',
        'Chữ',
        'Lập trình',
        'Đường',
        'Toán',
        'Kéo',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      // Chữ nhật / Tròn / Mũi tên đã gộp vào Hình học & Đường.
      for (final label in ['Chữ nhật', 'Tròn', 'Mũi tên']) {
        expect(find.text(label), findsNothing);
      }
      expect(find.text('100%'), findsOneWidget);
      // Bút đang chọn → ô Bút tô màu nhấn.
      expect(_retro(tester, 'Bút (P)').selected, isTrue);
    });

    testWidgets('Menu sát mép trên, bảng màu sát mép dưới, canvas lấp giữa',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      final screen = tester.getRect(find.byType(ClassicFrame));
      final menu = tester.getRect(find.byType(ClassicMenuBar));
      final palette = tester.getRect(find.byType(PaletteBar));
      final canvas = tester.getRect(find.byType(BoardViewport));
      expect(menu.top, screen.top);
      expect(palette.bottom, screen.bottom);
      // Ranh giới chỉ là đúng 1 đường kẻ 1px, không gờ nổi hay lề thừa.
      expect(canvas.top - menu.bottom, 1);
      expect(palette.top, canvas.bottom);
    });

    testWidgets('Nút nghỉ trong suốt; rê chuột / đang chọn mới hiện nền',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      const t = NotetiThemes.pastelRetro;
      (Color, Color) look(String label) {
        final box = tester.widget<AnimatedContainer>(find
            .ancestor(
                of: find.text(label), matching: find.byType(AnimatedContainer))
            .first);
        final border =
            (box.foregroundDecoration! as BoxDecoration).border! as Border;
        return ((box.decoration! as BoxDecoration).color!, border.top.color);
      }

      expect(look('Tẩy').$1.a, 0);
      expect(look('Tẩy').$2.a, 0);
      expect(look('Bút'), (t.accent, t.soft!.activeBorder));

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('Tẩy')));
      await tester.pumpAndSettle();
      expect(look('Tẩy').$1, t.soft!.hover);
    });

    testWidgets('Tên file nằm trên hàng menu, kèm * khi chưa lưu',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      final name = find.descendant(
          of: find.byType(ClassicMenuBar),
          matching: find.text('Bảng chưa đặt tên'));
      expect(name, findsOneWidget);
      expect(tester.getCenter(name).dy,
          closeTo(tester.getCenter(find.text('File')).dy, 2));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await _mouseDrag(tester, const [Offset(300, 250), Offset(380, 300)]);
      await tester.pump();
      expect(find.text('Bảng chưa đặt tên *'), findsOneWidget);
    });

    testWidgets('Vẽ nét trong khung canvas → bật được Hoàn tác',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      expect(_retro(tester, 'Hoàn tác (Ctrl+Z)').onPressed, isNull);

      await _mouseDrag(tester, const [
        Offset(300, 250),
        Offset(360, 300),
        Offset(420, 260),
      ]);
      expect(_retro(tester, 'Hoàn tác (Ctrl+Z)').onPressed, isNotNull);
    });

    testWidgets('Canvas lọt trong khung vẫn khớp tọa độ ô nhập chữ',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      await tester.tap(find.text('Chữ'));
      await tester.pump();

      await _mouseDrag(tester, const [Offset(300, 250)]);
      await tester.pump();
      final field = find.byType(TextField);
      expect(field, findsOneWidget);
      // Ô nhập bắt đầu đúng tại điểm bấm (theo chiều ngang).
      expect(tester.getTopLeft(field).dx, closeTo(300, 0.5));

      await tester.enterText(field, 'ra');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byType(TextField), findsNothing);
      expect(
          _retro(tester, 'Văn bản (T) — bấm để gõ, kéo để di chuyển').selected,
          isTrue);
    });

    testWidgets('Bấm nút trong khung không làm mất phím tắt', (tester) async {
      await tester.pumpWidget(const NotetiApp());
      await tester.tap(find.text('Tẩy'));
      await tester.pump();
      expect(_retro(tester, 'Tẩy theo nét (E)').selected, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.pump();
      expect(_retro(tester, '$_drawing Hình chữ nhật').selected, isTrue);
    });

    testWidgets('Bảng màu và độ dày đổi màu/nét hiện tại', (tester) async {
      await tester.pumpWidget(const NotetiApp());
      await tester.tap(find.byTooltip('#E53935'));
      await tester.tap(find.byTooltip('Độ dày 8'));
      await tester.pump();
      final c =
          tester.widget<DrawingCanvas>(find.byType(DrawingCanvas)).controller;
      expect((c.color, c.width), (0xFFE53935, 8));
      expect(_retro(tester, 'Độ dày 8').selected, isTrue);
    });

    testWidgets('Menu Theme chuyển qua lại Pastel Retro ↔ Minimal',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());

      await tester.tap(find.text('Theme'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Minimal Dark'));
      await tester.pumpAndSettle();

      expect(find.byType(ClassicFrame), findsNothing);
      expect(find.byIcon(Icons.edit), findsOneWidget); // thanh nổi
      expect(Theme.of(tester.element(find.byType(Scaffold))).brightness,
          Brightness.dark);
      // Phím tắt vẫn chạy sau khi đổi bố cục.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.pump();
      expect(
          _button(tester, Icons.functions)
              .style
              ?.backgroundColor
              ?.resolve(<WidgetState>{}),
          isNotNull);

      // Font test (Ahem) rộng → thanh nổi cuộn ngang, nút Theme ở cuối.
      await tester.ensureVisible(find.byTooltip('Theme'));
      await tester.tap(find.byTooltip('Theme'));
      await tester.pumpAndSettle();
      await tester.tap(find.ancestor(
          of: find.text('Pastel Retro'),
          matching: find.byWidgetPredicate((w) => w is PopupMenuEntry)));
      await tester.pumpAndSettle();
      expect(find.byType(ClassicFrame), findsOneWidget);
      // Công cụ được giữ nguyên khi đổi theme.
      expect(_retro(tester, '$_drawing Hình chữ nhật').selected, isTrue);
    });

    testWidgets('Menu Edit → Hoàn tác, sau đó phím tắt vẫn chạy',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      // Hình chữ nhật = đúng 1 bước undo (nét bút có thể bị nắn → 2 bước).
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await _mouseDrag(tester, const [Offset(300, 250), Offset(380, 300)]);
      expect(_retro(tester, 'Hoàn tác (Ctrl+Z)').onPressed, isNotNull);

      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(_retro(tester, 'Hoàn tác (Ctrl+Z)').onPressed, isNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
      await tester.pump();
      expect(_retro(tester, '$_drawing Hình elip').selected, isTrue);
    });
  });

  group('Thanh quản lý trang ở đáy', () {
    Future<void> tapTooltip(WidgetTester tester, String tooltip) async {
      await tester.tap(find.byTooltip(tooltip));
      await tester.pumpAndSettle();
    }

    Future<void> drawRect(WidgetTester tester) async {
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await _mouseDrag(tester, const [Offset(300, 250), Offset(380, 300)]);
    }

    testWidgets('Thêm trang → chuyển sang trang mới; Undo tách theo trang',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      expect(_retro(tester, 'Trang 1').selected, isTrue);
      expect(_retro(tester, 'Cần ít nhất 2 trang để xóa').onPressed, isNull);

      await drawRect(tester);
      expect(_retro(tester, 'Hoàn tác (Ctrl+Z)').onPressed, isNotNull);

      await tapTooltip(tester, 'Thêm trang');
      expect(_retro(tester, 'Trang 2').selected, isTrue);
      expect(_retro(tester, 'Trang 1').selected, isFalse);
      expect(_retro(tester, 'Xóa trang 2').onPressed, isNotNull);
      // Trang mới → lịch sử Undo riêng, đang rỗng.
      expect(_retro(tester, 'Hoàn tác (Ctrl+Z)').onPressed, isNull);

      await tapTooltip(tester, 'Trang 1');
      expect(_retro(tester, 'Trang 1').selected, isTrue);
      expect(_retro(tester, 'Hoàn tác (Ctrl+Z)').onPressed, isNotNull);
    });

    testWidgets('Xóa trang trống: không hỏi, xóa ngay', (tester) async {
      await tester.pumpWidget(const NotetiApp());
      await tapTooltip(tester, 'Thêm trang');
      await tapTooltip(tester, 'Xóa trang 2');

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byTooltip('Trang 2'), findsNothing);
      expect(_retro(tester, 'Trang 1').selected, isTrue);
      expect(_retro(tester, 'Cần ít nhất 2 trang để xóa').onPressed, isNull);
    });

    testWidgets('Xóa trang có nét: hỏi xác nhận, Hủy thì giữ nguyên',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      await tapTooltip(tester, 'Thêm trang');
      await drawRect(tester); // vẽ lên trang 2

      await tapTooltip(tester, 'Xóa trang 2');
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Trang 2'), findsOneWidget);

      await tapTooltip(tester, 'Xóa trang 2');
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Trang 2'), findsNothing);
      expect(_retro(tester, 'Trang 1').selected, isTrue);
    });

    testWidgets('PageUp / PageDown chuyển trang', (tester) async {
      await tester.pumpWidget(const NotetiApp());
      await tapTooltip(tester, 'Thêm trang');
      expect(_retro(tester, 'Trang 2').selected, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pumpAndSettle();
      expect(_retro(tester, 'Trang 1').selected, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp); // đã ở trang đầu
      await tester.pumpAndSettle();
      expect(_retro(tester, 'Trang 1').selected, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(_retro(tester, 'Trang 2').selected, isTrue);
    });

    testWidgets('Tổng quan: lưới thumbnail; bấm trang → về Viết đúng trang',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      await tapTooltip(tester, 'Thêm trang');
      await drawRect(tester); // trang 2 có nét, trang 1 trống

      await tapTooltip(tester, _openOverview);
      expect(_thumbnails, findsNWidgets(2));
      expect(find.text('Thêm trang'), findsOneWidget); // ô [+] cuối lưới
      expect(_retro(tester, _closeOverview).selected, isTrue);

      await tester.tap(find.text('Trang 1'));
      await tester.pumpAndSettle();
      expect(_thumbnails, findsNothing);
      expect(_retro(tester, 'Trang 1').selected, isTrue);
      // Undo riêng theo trang: trang 1 chưa có thao tác nào.
      expect(_retro(tester, 'Hoàn tác (Ctrl+Z)').onPressed, isNull);

      // Vẽ được ngay sau khi quay về (tọa độ không lệch).
      await drawRect(tester);
      expect(_retro(tester, 'Hoàn tác (Ctrl+Z)').onPressed, isNotNull);
    });

    testWidgets('Tổng quan: ô [+], rê chuột hiện nút xóa, Esc / nút để thoát',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      await tapTooltip(tester, _openOverview);
      expect(_thumbnails, findsOneWidget);

      await tester.tap(find.text('Thêm trang'));
      await tester.pumpAndSettle();
      expect(_thumbnails, findsNWidgets(2));
      expect(_retro(tester, 'Trang 2').selected, isTrue); // vẫn ở Tổng quan

      // Chỉ 1 trang → không có nút xóa khi rê chuột; 2 trang → có.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(find.text('Trang 1')));
      await tester.pump();
      expect(find.byTooltip('Xóa trang 1'), findsOneWidget);
      await tester.tap(find.byTooltip('Xóa trang 1')); // trang trống → xóa ngay
      await tester.pumpAndSettle();
      expect(_thumbnails, findsOneWidget);
      expect(find.byTooltip('Xóa trang 1'), findsNothing);
      await mouse.removePointer();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_thumbnails, findsNothing);

      await tapTooltip(tester, _openOverview);
      expect(_thumbnails, findsOneWidget);
      await tapTooltip(tester, _closeOverview);
      expect(_thumbnails, findsNothing);
    });

    testWidgets('Minimal: thanh trang nổi góc dưới cũng thêm/chọn được',
        (tester) async {
      await tester.pumpWidget(_minimal);
      expect(_retro(tester, 'Trang 1').selected, isTrue);
      await tapTooltip(tester, 'Thêm trang');
      expect(_retro(tester, 'Trang 2').selected, isTrue);
      await tapTooltip(tester, 'Trang 1');
      expect(_retro(tester, 'Trang 1').selected, isTrue);
    });
  });

  group('Khối lập trình', () {
    const cellTip = 'Lập trình — khối code (K), mô phỏng cấu trúc dữ liệu (D)…';

    Future<void> openPanel(WidgetTester tester) async {
      await tester.tap(find.text('Lập trình'));
      await tester.pumpAndSettle();
      expect(find.text('Khối lập trình'), findsOneWidget);
    }

    testWidgets('Bấm Lập trình → bảng nhóm Code / Mô phỏng / Sắp có',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      // Code và Mô phỏng không còn là 2 ô riêng trong cột công cụ.
      expect(find.text('Mô phỏng'), findsNothing);
      await openPanel(tester);
      expect(find.text('Mô phỏng cấu trúc dữ liệu'), findsOneWidget);
      expect(find.text('Cây nhị phân'), findsOneWidget);

      // Mục "Sắp có" không làm gì; Esc đóng bảng.
      await tester.ensureVisible(find.text('Sắp xếp từng bước'));
      await tester.tap(find.text('Sắp xếp từng bước'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Khối lập trình'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Khối lập trình'), findsNothing);

      // Cây nhị phân → hộp thoại chỉ có form Cây nhị phân.
      await openPanel(tester);
      await tester.tap(find.text('Cây nhị phân'));
      await tester.pumpAndSettle();
      expect(find.text('Đánh số'), findsOneWidget);
      expect(find.text('Đồ thị'), findsNothing);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
    });

    testWidgets('Khối code → chọn công cụ Code, ô Lập trình sáng lên',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      expect(_retro(tester, cellTip).selected, isFalse);
      await openPanel(tester);
      await tester.tap(find.text('Khối code'));
      await tester.pumpAndSettle();
      expect(find.text('Khối lập trình'), findsNothing);
      expect(_retro(tester, cellTip).selected, isTrue);
      expect(
          tester
              .widget<DrawingCanvas>(find.byType(DrawingCanvas))
              .controller
              .tool,
          DrawingTool.code);
    });

    testWidgets('Bảng 2 chiều / QHĐ → hộp thoại Mô phỏng mở sẵn tab Bảng',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());
      await openPanel(tester);
      await tester.tap(find.text('Bảng 2 chiều / QHĐ'));
      await tester.pumpAndSettle();
      expect(find.text('Khối lập trình'), findsNothing);
      expect(find.textContaining('Số hàng'), findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Số hàng'), findsNothing);
    });

    testWidgets('Minimal: nút Lập trình trên thanh nổi mở cùng bảng',
        (tester) async {
      await tester.pumpWidget(_minimal);
      await tester.ensureVisible(find.byTooltip(cellTip));
      await tester.tap(find.byTooltip(cellTip));
      await tester.pumpAndSettle();
      expect(find.text('Khối lập trình'), findsOneWidget);
      await tester.tap(find.byTooltip('Đóng (Esc)'));
      await tester.pumpAndSettle();
      expect(find.text('Khối lập trình'), findsNothing);
    });
  });
}

/// Mở bảng Khối lập trình (nút trên thanh nổi Minimal) rồi bấm mục [tile]
/// → hộp thoại Mô phỏng của đúng loại đó.
Future<void> _openSimFromPanel(WidgetTester tester, String tile) async {
  const tip = 'Lập trình — khối code (K), mô phỏng cấu trúc dữ liệu (D)…';
  await tester.ensureVisible(find.byTooltip(tip));
  await tester.tap(find.byTooltip(tip));
  await tester.pumpAndSettle();
  await tester.tap(find.text(tile));
  await tester.pumpAndSettle();
}
