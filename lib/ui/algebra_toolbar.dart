part of 'selection_toolbar.dart';

/// Thanh nổi của đối tượng Đại số:
/// - Sơ đồ cây: [2 nhánh] [3 nhánh] | [−] nhánh con [+] | [Tự tính] | [Bỏ tô]
/// - Bảng chéo: [Tự cộng Tổng] | [Bỏ tô]
/// - Venn: [2 tập] [3 tập] | [Bỏ tô]
/// - Dãy ô: [−] [+]
/// - Hộp bi: [1 hộp] [2 hộp] | [Bi trắng]
/// - Xúc xắc: [Tô nhanh ▾] [Ghi tổng] | [Bỏ tô]
/// - Đồ thị: [Sửa hàm số…] | [Lưới] [Tiệm cận]
/// - Bảng biến thiên: [Xét dấu] [Biến thiên] | [−] mốc [+]
/// - Trục số: [−] mốc [+] | [Bỏ gạch]
/// - Thẻ công thức: chỉ [Xóa].
List<Widget> _algebraButtons(BuildContext context, DrawingController c,
    AlgebraElement e, Widget delete) {
  final clear = _Action(
    icon: Icons.format_color_reset_outlined,
    label: 'Bỏ tô',
    tooltip: 'Bỏ mọi vùng / ô đang tô',
    onPressed: c.algebraClearMarks,
  );
  void update(AlgebraElement Function(AlgebraElement e) f) =>
      c.updateSelectedAlgebra(f);

  final body = switch (e) {
    ProbTree t => <Widget>[
        for (final n in [2, 3])
          _Choice(
            label: '$n nhánh',
            tooltip: '$n nhánh tầng 1',
            selected: t.first.length == n,
            onPressed: () => update((e) => (e as ProbTree).withFirstCount(n)),
          ),
        const _Divider(),
        _Button(
          icon: Icons.remove,
          tooltip: 'Bớt nhánh con tầng 2',
          onPressed: t.childCount > ProbTree.minSecond
              ? () => update(
                  (e) => (e as ProbTree).withChildCount(t.childCount - 1))
              : null,
        ),
        Tooltip(
          message: 'Số nhánh con tầng 2',
          child: Text('${t.childCount} nhánh con'),
        ),
        _Button(
          icon: Icons.add,
          tooltip: 'Thêm nhánh con tầng 2',
          onPressed: t.childCount < ProbTree.maxSecond
              ? () => update(
                  (e) => (e as ProbTree).withChildCount(t.childCount + 1))
              : null,
        ),
        const _Divider(),
        _Toggle(
          label: 'Tự tính',
          tooltip: 'Gợi ý xác suất nhánh bù (1 − p) và ghi tích ở cuối mỗi '
              'đường đi',
          value: t.auto,
          onPressed: () => update((e) => (e as ProbTree).toggleAuto()),
        ),
        clear,
      ],
    ContingencyTable t => <Widget>[
        _Toggle(
          label: 'Tự cộng Tổng',
          tooltip: 'Hàng / cột Tổng tự cộng từ các ô số (ô Tổng đã gõ tay '
              'được giữ nguyên)',
          value: t.autoSum,
          onPressed: () =>
              update((e) => (e as ContingencyTable).toggleAutoSum()),
        ),
        clear,
      ],
    VennDiagram v => <Widget>[
        for (final n in [2, 3])
          _Choice(
            label: '$n tập',
            tooltip: 'Sơ đồ Venn $n tập hợp',
            selected: v.sets == n,
            onPressed: () => update((e) => (e as VennDiagram).withSets(n)),
          ),
        clear,
      ],
    SlotBox s => <Widget>[
        _Button(
          icon: Icons.remove,
          tooltip: 'Bớt một ô',
          onPressed: s.length > SlotBox.minSlots
              ? () => update((e) => (e as SlotBox).withLength(s.length - 1))
              : null,
        ),
        Tooltip(
          message: 'Số ô',
          child: Text('${s.length} ô'),
        ),
        _Button(
          icon: Icons.add,
          tooltip: 'Thêm một ô',
          onPressed: s.length < SlotBox.maxSlots
              ? () => update((e) => (e as SlotBox).withLength(s.length + 1))
              : null,
        ),
      ],
    UrnModel u => <Widget>[
        _Choice(
          label: '1 hộp',
          tooltip: 'Một hộp bi',
          selected: !u.two,
          onPressed: () => update((e) => (e as UrnModel).withTwo(false)),
        ),
        _Choice(
          label: '2 hộp',
          tooltip: 'Hai hộp bi, có mũi tên chuyển bi',
          selected: u.two,
          onPressed: () => update((e) => (e as UrnModel).withTwo(true)),
        ),
        const _Divider(),
        _Toggle(
          label: 'Bi trắng',
          tooltip: 'Màu thứ ba: bi trắng thay cho bi vàng',
          value: u.white,
          onPressed: () => update((e) => (e as UrnModel).toggleWhite()),
        ),
      ],
    DiceGrid d => <Widget>[
        PopupMenuButton<bool Function(int, int)>(
          tooltip: 'Tô nhanh các kết quả thỏa điều kiện',
          onSelected: (test) => update((e) => (e as DiceGrid).markWhere(test)),
          itemBuilder: (context) => [
            for (final (label, test) in _diceQuickMarks)
              PopupMenuItem(value: test, child: Text(label)),
          ],
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_fix_high, size: 16),
                SizedBox(width: 6),
                Text('Tô nhanh'),
                Icon(Icons.arrow_drop_down, size: 18),
              ],
            ),
          ),
        ),
        _Toggle(
          label: 'Ghi tổng',
          tooltip: 'Trong ô ghi tổng hai mặt thay cho cặp (a, b)',
          value: d.showSums,
          onPressed: () => update((e) => (e as DiceGrid).toggleSums()),
        ),
        clear,
      ],
    FunctionGraph g => <Widget>[
        _Action(
          icon: Icons.edit_outlined,
          label: 'Sửa hàm số…',
          tooltip: 'Đổi f(x), g(x), khung nhìn, tô diện tích (bấm đúp đồ thị)',
          onPressed: () => c.onEditAlgebra?.call(c.selectedIndex!),
        ),
        const _Divider(),
        _Toggle(
          label: 'Lưới',
          tooltip: 'Hiện / ẩn lưới ô vuông',
          value: g.grid,
          onPressed: () =>
              update((e) => (e as FunctionGraph).copyWith(grid: !g.grid)),
        ),
        _Toggle(
          label: 'Tiệm cận',
          tooltip: 'Hiện / ẩn đường tiệm cận (nét đứt)',
          value: g.asymptotes,
          onPressed: () => update(
              (e) => (e as FunctionGraph).copyWith(asymptotes: !g.asymptotes)),
        ),
      ],
    VariationTable t => <Widget>[
        for (final n in [2, 3])
          _Choice(
            label: n == 2 ? 'Xét dấu' : 'Biến thiên',
            tooltip: n == 2
                ? 'Bảng xét dấu 2 hàng: x | dấu'
                : "Bảng biến thiên 3 hàng: x | y' | y",
            selected: t.rows == n,
            onPressed: () => update((e) => (e as VariationTable).withRows(n)),
          ),
        const _Divider(),
        _Button(
          icon: Icons.remove,
          tooltip: 'Bớt mốc x (giữ hai đầu)',
          onPressed: t.points > VariationTable.minPoints
              ? () => update((e) => (e as VariationTable).removePoint())
              : null,
        ),
        Tooltip(
          message: 'Bấm ô dấu để đổi: + → − → 0 → || → trống',
          child: Text('${t.points} mốc'),
        ),
        _Button(
          icon: Icons.add,
          tooltip: 'Thêm mốc x (nghiệm / điểm không xác định)',
          onPressed: t.points < VariationTable.maxPoints
              ? () => update((e) => (e as VariationTable).addPoint())
              : null,
        ),
      ],
    NumberLineElement n => <Widget>[
        _Button(
          icon: Icons.remove,
          tooltip: 'Bớt mốc cuối',
          onPressed: n.points > NumberLineElement.minPoints
              ? () => update((e) => (e as NumberLineElement).removePoint())
              : null,
        ),
        Tooltip(
          message: 'Bấm gần mốc để đổi ngoặc ( [ ) ]; bấm đoạn để gạch bỏ',
          child: Text('${n.points} mốc'),
        ),
        _Button(
          icon: Icons.add,
          tooltip: 'Thêm mốc bên phải',
          onPressed: n.points < NumberLineElement.maxPoints
              ? () => update((e) => (e as NumberLineElement).addPoint())
              : null,
        ),
        _Action(
          icon: Icons.format_color_reset_outlined,
          label: 'Bỏ gạch',
          tooltip: 'Bỏ mọi đoạn đang gạch',
          onPressed: c.algebraClearMarks,
        ),
      ],
    _ => const <Widget>[],
  };
  return [
    if (body.isNotEmpty) ...[...body, const _Divider()],
    delete,
  ];
}

/// Điều kiện tô nhanh của lưới xúc xắc (mặt 1 = a, mặt 2 = b).
final List<(String, bool Function(int, int))> _diceQuickMarks = [
  ('Tổng bằng 7', (a, b) => a + b == 7),
  ('Tổng ≥ 10', (a, b) => a + b >= 10),
  ('Tổng chẵn', (a, b) => (a + b).isEven),
  ('Tổng là số nguyên tố', (a, b) => const {2, 3, 5, 7, 11}.contains(a + b)),
  ('Hai mặt bằng nhau', (a, b) => a == b),
  ('Có ít nhất một mặt 6', (a, b) => a == 6 || b == 6),
  ('Tích chia hết cho 3', (a, b) => (a * b) % 3 == 0),
  ('Mặt 1 lớn hơn mặt 2', (a, b) => a > b),
];
