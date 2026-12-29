import '../../algebra/rational.dart';
import 'algebra_element.dart';

/// Lưới 2 xúc xắc 6×6: ô (i, j) = (mặt xúc xắc 1, mặt xúc xắc 2). Bấm /
/// kéo chuột tô các ô thỏa biến cố; dòng dưới tự đếm "Kết quả thuận lợi:
/// k / 36".
class DiceGrid extends AlgebraElement {
  const DiceGrid({
    required super.x,
    required super.y,
    required super.width,
    required super.height,
    super.color,
    this.marked = 0,
    this.showSums = false,
  });

  factory DiceGrid.create({double x = 0, double y = 0, int? color}) => DiceGrid(
        x: x,
        y: y,
        width: 380,
        height: 380,
        color: color ?? AlgebraElement.defaultInk,
      );

  /// Bit `r·6 + c` = ô (r + 1, c + 1) đang tô.
  final int marked;

  /// Trong ô ghi tổng i + j thay cho cặp (i, j).
  final bool showSums;

  @override
  String get kind => 'dice';

  @override
  String get title => 'Lưới 2 xúc xắc';

  @override
  double get minWidth => 200;

  @override
  double get minHeight => 200;

  static int cellId(int r, int c) => r * 6 + c;

  bool isMarked(int cell) => marked & (1 << cell) != 0;

  int get count {
    var n = 0;
    for (var i = 0; i < 36; i++) {
      if (isMarked(i)) n++;
    }
    return n;
  }

  /// P = k / 36 rút gọn.
  Rational get probability => Rational.of(count, 36);

  @override
  DiceGrid tap(int region) =>
      region < 0 || region >= 36 ? this : _copy(marked: marked ^ (1 << region));

  /// Đặt ô [cell] thành [on] (kéo tô).
  DiceGrid withCell(int cell, bool on) {
    if (cell < 0 || cell >= 36 || isMarked(cell) == on) return this;
    return _copy(marked: marked ^ (1 << cell));
  }

  /// Tô đúng các ô thỏa [test] (mặt 1, mặt 2).
  DiceGrid markWhere(bool Function(int a, int b) test) {
    var m = 0;
    for (var r = 0; r < 6; r++) {
      for (var c = 0; c < 6; c++) {
        if (test(r + 1, c + 1)) m |= 1 << cellId(r, c);
      }
    }
    return m == marked ? this : _copy(marked: m);
  }

  DiceGrid clearMarks() => marked == 0 ? this : _copy(marked: 0);

  DiceGrid toggleSums() => _copy(showSums: !showSums);

  DiceGrid _copy({
    double? x,
    double? y,
    double? width,
    double? height,
    int? color,
    int? marked,
    bool? showSums,
  }) =>
      DiceGrid(
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        color: color ?? this.color,
        marked: marked ?? this.marked,
        showSums: showSums ?? this.showSums,
      );

  @override
  DiceGrid withFrame(double x, double y, double width, double height) =>
      _copy(x: x, y: y, width: width, height: height);

  @override
  DiceGrid withColor(int color) => _copy(color: color);
}
