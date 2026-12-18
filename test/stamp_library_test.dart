// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/geometry/math_stamps/catalog.dart';
import 'package:noteti/main.dart';
import 'package:noteti/ui/stamp_picker.dart';
import 'package:noteti/ui/theme/themes.dart';

const _minimal = NotetiApp(initialTheme: NotetiThemes.minimalLight);

Finder get _dialog => find.byType(StampPickerDialog);

/// Công tắc trên thanh nổi: (bật?) theo icon ô đánh dấu.
bool _toggleOn(WidgetTester tester, String label) {
  final button = find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate((w) => w is TextButton));
  final icon = tester
      .widget<Icon>(find.descendant(of: button, matching: find.byType(Icon)));
  return icon.icon == Icons.check_box;
}

void main() {
  testWidgets('Phím M mở thư viện: tab đầu Hình cơ bản; tab khác Cơ bản trước',
      (tester) async {
    await tester.pumpWidget(_minimal);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();

    expect(_dialog, findsOneWidget);
    for (final g in StampGroup.values) {
      expect(find.text(g.title), findsOneWidget);
    }
    expect(StampGroup.values.first, StampGroup.basic);
    // Tab đầu: Hình cơ bản (kéo vẽ trực tiếp).
    expect(find.text('Hình vuông'), findsOneWidget);
    expect(find.text('Lục giác đều'), findsOneWidget);
    expect(find.textContaining('kéo trên trang để vẽ'), findsOneWidget);

    // Tab Chóp: Cơ bản phía trên Chi tiết.
    await tester.tap(find.text(StampGroup.values[1].title));
    await tester.pumpAndSettle();
    final basic = tester.getTopLeft(find.text('Cơ bản'));
    final detail = tester.getTopLeft(find.text('Chi tiết (chuẩn đề thi)'));
    expect(basic.dy, lessThan(detail.dy));
    expect(find.text('Chóp tam giác trơn S.ABC'), findsOneWidget);

    // Sang tab Khối tròn xoay (thanh tab cuộn ngang).
    await tester.ensureVisible(find.text(StampGroup.revolution.title));
    await tester.pumpAndSettle();
    await tester.tap(find.text(StampGroup.revolution.title));
    await tester.pumpAndSettle();
    expect(find.text('Hình nón trơn'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);
  });

  testWidgets(
      'Tìm "lập phương" → chèn; thanh nổi bật/tắt Nhãn, Đường phụ có Undo',
      (tester) async {
    await tester.pumpWidget(_minimal);
    await tester.tap(find.byIcon(Icons.category_outlined));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'lập phương');
    await tester.pumpAndSettle();
    expect(find.text('2 mẫu'), findsOneWidget);
    expect(find.text('Hình lập phương trơn'), findsOneWidget);
    expect(find.text('Chóp tam giác trơn S.ABC'), findsNothing);

    await tester.tap(find.text('Hình lập phương trơn'));
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);

    // Hình vừa chèn được chọn → thanh nổi: Nét đứt (tắt), Nhãn (bật);
    // hình trơn không có lớp đường phụ → ẩn công tắc Đường phụ.
    expect(find.text('Nhãn'), findsOneWidget);
    expect(find.text('Đường phụ'), findsNothing);
    expect(_toggleOn(tester, 'Nhãn'), isTrue);
    expect(_toggleOn(tester, 'Nét đứt'), isFalse);

    await tester.tap(find.text('Nhãn'));
    await tester.pump();
    expect(_toggleOn(tester, 'Nhãn'), isFalse);
    expect(_toggleOn(tester, 'Nét đứt'), isFalse);

    // Ctrl+Z: nhãn bật lại (thanh nổi ẩn vì Undo bỏ chọn — chọn lại).
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(find.text('Nhãn'), findsNothing);
  });

  testWidgets('Enter trong ô tìm kiếm chèn kết quả đầu tiên', (tester) async {
    await tester.pumpWidget(_minimal);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Oxyz');
    await tester.showKeyboard(find.byType(TextField));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);
    expect(find.text('Đường phụ'), findsOneWidget);
  });

  testWidgets('Bố cục khung: ô "Hình học" ở cột công cụ mở thư viện',
      (tester) async {
    await tester.pumpWidget(const NotetiApp());
    // Cửa sổ test thấp (600px): cột công cụ phải cuộn tới ô này.
    await tester.ensureVisible(find.text('Hình học'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hình học'));
    await tester.pumpAndSettle();
    expect(_dialog, findsOneWidget);

    await tester.tap(find.text(StampGroup.values[1].title));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tứ diện thường (trơn)'));
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);
    expect(find.text('Nhãn'), findsOneWidget);
  });
}
