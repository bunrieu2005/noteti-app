// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/geometry/math_stamps/catalog.dart';
import 'package:noteti/main.dart';
import 'package:noteti/algebra/algebra_catalog.dart';
import 'package:noteti/ui/math_picker.dart';
import 'package:noteti/ui/theme/themes.dart';

const _minimal = NotetiApp(initialTheme: NotetiThemes.minimalLight);

Finder get _dialog => find.byType(MathPickerDialog);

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
  setUp(MathPickerDialog.resetMemory);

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
    await tester.tap(find.byIcon(Icons.functions));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'lập phương');
    await tester.pumpAndSettle();
    expect(find.text('2 mục'), findsOneWidget);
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

  testWidgets('Bố cục khung: ô "Toán" ở cột công cụ mở bảng Toán',
      (tester) async {
    await tester.pumpWidget(const NotetiApp());
    // Cửa sổ test thấp (600px): cột công cụ phải cuộn tới ô này.
    await tester.ensureVisible(find.text('Toán'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toán'));
    await tester.pumpAndSettle();
    expect(_dialog, findsOneWidget);

    await tester.tap(find.text(StampGroup.values[1].title));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tứ diện thường (trơn)'));
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);
    expect(find.text('Nhãn'), findsOneWidget);
  });

  testWidgets('Nhánh Đại số: 3 tab con, mẫu tĩnh đã chuyển sang; nhớ nhánh',
      (tester) async {
    await tester.pumpWidget(_minimal);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();
    // Mặc định nhánh Hình học: tab "Vectơ & Tọa độ" thay cho Tọa độ & Giải tích.
    expect(find.text('Vectơ & Tọa độ'), findsOneWidget);
    expect(find.text('Tọa độ & Giải tích'), findsNothing);

    await tester.tap(find.text('Đại số'));
    await tester.pumpAndSettle();
    for (final t in AlgebraTab.values) {
      expect(find.text(t.title), findsOneWidget);
    }
    // Tab Hàm số & Đồ thị: bảng xét dấu / biến thiên tĩnh + lối tắt Oxy.
    await tester.tap(find.text(AlgebraTab.functions.title));
    await tester.pumpAndSettle();
    expect(find.text('Bảng xét dấu x | f(x)'), findsOneWidget);
    expect(find.text('Hệ trục Oxy đơn giản'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // Mở lại → vẫn ở nhánh Đại số, tab Hàm số.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();
    expect(find.text('Bảng xét dấu x | f(x)'), findsOneWidget);

    // Tìm kiếm xuyên 2 nhánh; mẫu cũ đã ẩn (Venn / sơ đồ cây) không hiện.
    await tester.enterText(find.byType(TextField), 'trục');
    await tester.pumpAndSettle();
    expect(find.text('Trục số: khoảng (a; b)'), findsOneWidget);
    expect(find.text('Hệ trục Oxy đơn giản'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'sơ đồ cây xác suất');
    await tester.pumpAndSettle();
    expect(find.text('Sơ đồ cây xác suất'), findsNothing);
  });

  Future<void> openProbability(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đại số'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AlgebraTab.probability.title));
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String name) async {
    await tester.ensureVisible(find.text(name));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  testWidgets('Xác suất: chèn sơ đồ cây → thanh nổi đổi số nhánh, Tự tính',
      (tester) async {
    await tester.pumpWidget(_minimal);
    await openProbability(tester);
    await pick(tester, 'Sơ đồ cây xác suất & Bayes');
    expect(_dialog, findsNothing);
    expect(find.text('3 nhánh'), findsOneWidget);
    expect(find.text('2 nhánh con'), findsOneWidget);
    expect(_toggleOn(tester, 'Tự tính'), isTrue);

    await tester.tap(find.byTooltip('Thêm nhánh con tầng 2'));
    await tester.pump();
    expect(find.text('3 nhánh con'), findsOneWidget);
    await tester.tap(find.text('Tự tính'));
    await tester.pump();
    expect(_toggleOn(tester, 'Tự tính'), isFalse);

    // Lưới xúc xắc: Tô nhanh "Tổng bằng 7" có sẵn trong menu.
    await openProbability(tester);
    await pick(tester, 'Lưới 2 xúc xắc 6×6');
    expect(find.text('Tô nhanh'), findsOneWidget);
    await tester.tap(find.text('Tô nhanh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tổng bằng 7'));
    await tester.pumpAndSettle();
    expect(find.text('Bỏ tô'), findsOneWidget);
  });

  testWidgets('Máy tính Tổ hợp: tính n!, C, A; chèn kết quả thành khối chữ',
      (tester) async {
    await tester.pumpWidget(_minimal);
    await openProbability(tester);
    // Tìm không dấu → công cụ ở cuối tab vẫn ra ngay.
    await tester.enterText(find.byType(TextField), 'giai thua');
    await tester.pumpAndSettle();
    await pick(tester, 'Máy tính n!, C(n, k), A(n, k)');
    expect(find.text('Máy tính Tổ hợp'), findsOneWidget);
    expect(find.text('C(10, 3) = 120'), findsOneWidget);
    expect(find.text('A(10, 3) = 720'), findsOneWidget);
    expect(find.text('10! = 3.628.800'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('comb-k')), '12');
    await tester.pump();
    expect(find.text('C(n, k): Cần 0 ≤ k ≤ n'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('comb-k')), '2');
    await tester.pump();
    await tester.tap(find.text('A(10, 2) = 90'));
    await tester.pump();
    await tester.tap(find.text('Chèn kết quả vào trang'));
    await tester.pumpAndSettle();
    expect(find.text('Máy tính Tổ hợp'), findsNothing);
    // Khối chữ vừa chèn đang được chọn → thanh nổi của chữ.
    expect(find.text('Chuyển thành Code'), findsOneWidget);
  });

  testWidgets('Đồ thị: nhập hàm có lỗi mềm → chèn → Sửa hàm số… cập nhật',
      (tester) async {
    await tester.pumpWidget(_minimal);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đại số'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AlgebraTab.functions.title));
    await tester.pumpAndSettle();
    await pick(tester, 'Đồ thị hàm số y = f(x)');
    expect(find.text('Đồ thị hàm số'), findsOneWidget);
    expect(find.byKey(const Key('graph-preview')), findsOneWidget);

    FilledButton submit() => tester.widget<FilledButton>(find.ancestor(
        of: find.text('Chèn vào trang'),
        matching: find.byWidgetPredicate((w) => w is FilledButton)));

    // Gõ dở → báo lỗi ngay dưới ô, chưa cho chèn.
    await tester.enterText(find.byKey(const Key('graph-f')), '(2x + 1)/(x -');
    await tester.pump();
    expect(find.textContaining('ký tự'), findsOneWidget);
    expect(submit().onPressed, isNull);
    // Khung sai.
    await tester.enterText(
        find.byKey(const Key('graph-f')), '(2x + 1)/(x - 1)');
    await tester.enterText(find.byKey(const Key('graph-win-1')), '-10');
    await tester.pump();
    expect(find.text('Cần x min < x max'), findsOneWidget);
    expect(submit().onPressed, isNull);
    await tester.enterText(find.byKey(const Key('graph-win-1')), '6');
    await tester.pump();
    expect(submit().onPressed, isNotNull);

    await tester.tap(find.text('Chèn vào trang'));
    await tester.pumpAndSettle();
    expect(find.text('Đồ thị hàm số'), findsNothing);
    expect(find.text('Sửa hàm số…'), findsOneWidget);
    expect(_toggleOn(tester, 'Tiệm cận'), isTrue);

    await tester.tap(find.text('Sửa hàm số…'));
    await tester.pumpAndSettle();
    expect(find.text('Sửa đồ thị hàm số'), findsOneWidget);
    // Giữ nguyên hàm đã nhập.
    expect(find.text('(2x + 1)/(x - 1)'), findsWidgets);
    await tester.tap(find.text('sin(x)'));
    await tester.pump();
    await tester.tap(find.text('Cập nhật'));
    await tester.pumpAndSettle();
    expect(find.text('Sửa đồ thị hàm số'), findsNothing);
    expect(find.text('Sửa hàm số…'), findsOneWidget);
  });

  testWidgets('Bảng biến thiên: thanh nổi đổi Xét dấu / Biến thiên, thêm mốc',
      (tester) async {
    await tester.pumpWidget(_minimal);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đại số'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AlgebraTab.functions.title));
    await tester.pumpAndSettle();
    await pick(tester, 'Bảng biến thiên (bấm đổi dấu)');
    expect(find.text('4 mốc'), findsOneWidget);
    await tester
        .tap(find.byTooltip('Thêm mốc x (nghiệm / điểm không xác định)'));
    await tester.pump();
    expect(find.text('5 mốc'), findsOneWidget);
    await tester.tap(find.text('Xét dấu'));
    await tester.pump();
    expect(find.text('5 mốc'), findsOneWidget);
  });

  testWidgets('Tập hợp & Công thức: trục số, Giải nhanh chèn lời giải',
      (tester) async {
    await tester.pumpWidget(_minimal);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đại số'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AlgebraTab.setsTrig.title));
    await tester.pumpAndSettle();
    await pick(tester, 'Trục số (bấm đổi ngoặc, gạch bỏ)');
    expect(find.text('2 mốc'), findsOneWidget);
    await tester.tap(find.byTooltip('Thêm mốc bên phải'));
    await tester.pump();
    expect(find.text('3 mốc'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'giai phuong trinh');
    await tester.pumpAndSettle();
    await pick(tester, 'Giải nhanh: phương trình, hệ, cấp số');
    expect(find.text('Giải nhanh'), findsOneWidget);
    expect(find.text('x₁ = 1;  x₂ = 2'), findsOneWidget);
    await tester.tap(find.text('Hệ 2 ẩn'));
    await tester.pump();
    expect(find.text('(x; y) = (2; 1)'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('solver-system-0')), 'abc');
    await tester.pump();
    expect(find.text('a₁ không phải số'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('solver-system-0')), '2');
    await tester.pump();
    await tester.tap(find.text('Chèn kết quả vào trang'));
    await tester.pumpAndSettle();
    expect(find.text('Giải nhanh'), findsNothing);
    expect(find.text('Chuyển thành Code'), findsOneWidget);
  });

  test('id mẫu cũ vẫn tra được (file cũ mở bình thường)', () {
    for (final id in [
      'numline-open',
      'venn2',
      'prob-tree',
      'sign-table',
      'variation-table',
      'trig-circle',
    ]) {
      expect(StampCatalog.byId(id), isNotNull, reason: id);
    }
    expect(StampCatalog.byId('venn2')!.hidden, isTrue);
    expect(StampCatalog.inGroup(StampGroup.analytic).map((d) => d.id),
        ['axes-oxy', 'vector-ab', 'vector-sum', 'axes-oxy-full', 'axes-oxyz']);
  });
}
