// ignore_for_file: deprecated_member_use
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/main.dart';
import 'package:noteti/ui/classic/retro_box.dart';
import 'package:noteti/ui/eraser_icon.dart';
import 'package:noteti/ui/page_overview.dart';
import 'package:noteti/ui/theme/themes.dart';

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

RetroButton _retro(WidgetTester tester, String tooltip) =>
    tester.widget<RetroButton>(find.ancestor(
        of: find.byTooltip(tooltip), matching: find.byType(RetroButton)));

const _minimal = NotetiApp(initialTheme: NotetiThemes.minimalLight);

const _openOverview = 'Tổng quan: xem lưới mọi trang';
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
  });

  group('Pastel Retro (khung retro, mặc định)', () {
    testWidgets('Mặc định hiện khung: title, menu, cột công cụ, bảng màu',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());

      expect(find.text('noteti'), findsOneWidget);
      for (final menu in ['File', 'Edit', 'View', 'Theme']) {
        expect(find.text(menu), findsOneWidget);
      }
      for (final label in ['Bút', 'Tẩy', 'Chữ', 'Mũi tên', 'Kéo']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('100%'), findsOneWidget);
      expect(find.textContaining('Giữ yên cuối nét'), findsOneWidget);
      // Bút đang chọn → ô Bút tô màu nhấn.
      expect(_retro(tester, 'Bút (P)').selected, isTrue);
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
      expect(find.textContaining('Bấm để gõ chữ'), findsOneWidget);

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
      expect(_retro(tester, 'Văn bản (T) — bấm để gõ, kéo để di chuyển')
          .selected, isTrue);
    });

    testWidgets('Bấm nút trong khung không làm mất phím tắt', (tester) async {
      await tester.pumpWidget(const NotetiApp());
      await tester.tap(find.text('Tẩy'));
      await tester.pump();
      expect(_retro(tester, 'Tẩy theo nét (E)').selected, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.pump();
      expect(_retro(tester, 'Hình chữ nhật (R) — Shift: hình vuông').selected,
          isTrue);
      expect(find.textContaining('Shift: hình vuông'), findsOneWidget);
    });

    testWidgets('Bảng màu và độ dày đổi màu/nét hiện tại', (tester) async {
      await tester.pumpWidget(const NotetiApp());
      await tester.tap(find.byTooltip('#E53935'));
      await tester.tap(find.byTooltip('Độ dày 8'));
      await tester.pump();
      expect(find.text('Bút · 8px'), findsOneWidget);
      expect(_retro(tester, 'Độ dày 8').selected, isTrue);
    });

    testWidgets('Menu Theme chuyển qua lại Pastel Retro ↔ Minimal',
        (tester) async {
      await tester.pumpWidget(const NotetiApp());

      await tester.tap(find.text('Theme'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Minimal Dark'));
      await tester.pumpAndSettle();

      expect(find.text('noteti'), findsNothing);
      expect(find.byIcon(Icons.edit), findsOneWidget); // thanh nổi
      expect(Theme.of(tester.element(find.byType(Scaffold))).brightness,
          Brightness.dark);
      // Phím tắt vẫn chạy sau khi đổi bố cục.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.pump();
      expect(_button(tester, Icons.crop_square).style?.backgroundColor
          ?.resolve(<WidgetState>{}), isNotNull);

      // Font test (Ahem) rộng → thanh nổi cuộn ngang, nút Theme ở cuối.
      await tester.ensureVisible(find.byTooltip('Theme'));
      await tester.tap(find.byTooltip('Theme'));
      await tester.pumpAndSettle();
      await tester.tap(find.ancestor(
          of: find.text('Pastel Retro'),
          matching: find.byWidgetPredicate((w) => w is PopupMenuEntry)));
      await tester.pumpAndSettle();
      expect(find.text('noteti'), findsOneWidget);
      // Công cụ được giữ nguyên khi đổi theme.
      expect(_retro(tester, 'Hình chữ nhật (R) — Shift: hình vuông').selected,
          isTrue);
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
      expect(_retro(tester, 'Hình tròn / elip (O) — Shift: hình tròn').selected,
          isTrue);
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
      expect(find.textContaining('Tổng quan —'), findsOneWidget);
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
}
