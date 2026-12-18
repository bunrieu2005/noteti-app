part of 'selection_toolbar.dart';

/// Thanh nổi của đối tượng mô phỏng:
/// - Mảng: [Nhập mảng…] [−] [+] | 5 màu ô [Xóa màu] | con trỏ i j k l r mid
///   | [Xóa]
/// - Bảng: [+ Hàng] [− Hàng] [+ Cột] [− Cột] | 5 màu ô [Xóa màu] | [Xóa]
List<Widget> _simButtons(
    BuildContext context, DrawingController c, SimElement e, Widget delete) {
  final palette = NotetiThemeData.of(context).board.sim;
  final focus = c.simFocus;
  final focusedMark = switch (e) {
    SimArray a when focus != null => a.marks[focus],
    SimMatrix m when focus != null => m.marks[focus],
    _ => null,
  };
  final marks = <Widget>[
    for (final mark in CellMark.values)
      _MarkSwatch(
        color: SimRenderer.markColor(mark, palette),
        border: palette.stroke,
        tooltip: focus == null
            ? '${mark.label} — bấm một ô trước (hoặc chuột phải vào ô)'
            : '${mark.label} (chuột phải vào ô để đổi nhanh)',
        selected: focusedMark == mark,
        onPressed: focus == null ? null : () => c.setFocusedMark(mark),
      ),
    _Button(
      icon: Icons.format_color_reset_outlined,
      tooltip: 'Xóa màu mọi ô',
      onPressed: c.clearSimMarks,
    ),
  ];

  if (e is SimArray) {
    return [
      _Action(
        icon: Icons.edit_note,
        label: 'Nhập mảng',
        tooltip: 'Nhập nhanh cả mảng, vd: 5, 2, 9, 1, 7',
        onPressed: () => _editArrayValues(context, c, e),
      ),
      _Button(
        icon: Icons.remove,
        tooltip: 'Bớt phần tử cuối',
        onPressed: e.length > 1 ? c.simRemoveLast : null,
      ),
      _Button(
        icon: Icons.add,
        tooltip: 'Thêm phần tử cuối',
        onPressed: e.length < SimArray.maxLength ? c.simAppend : null,
      ),
      const _Divider(),
      ...marks,
      const _Divider(),
      for (final label in SimArray.pointerLabels)
        _Choice(
          label: label,
          tooltip: e.pointer(label) == null
              ? 'Thêm con trỏ $label (tại ô đang chọn) — kéo mũi tên để '
                  'dời, bấm đúp để lật lên / xuống'
              : 'Bỏ con trỏ $label',
          selected: e.pointer(label) != null,
          onPressed: () => c.toggleSimPointer(label),
        ),
      const _Divider(),
      delete,
    ];
  }
  if (e is SimMatrix) {
    return [
      _Action(
        icon: Icons.add,
        label: 'Hàng',
        tooltip: 'Thêm hàng cuối (tối đa ${SimMatrix.maxRows})',
        onPressed: e.rows < SimMatrix.maxRows
            ? () => c.resizeSimMatrix(rows: 1)
            : null,
      ),
      _Action(
        icon: Icons.remove,
        label: 'Hàng',
        tooltip: 'Bớt hàng cuối',
        onPressed: e.rows > 1 ? () => c.resizeSimMatrix(rows: -1) : null,
      ),
      _Action(
        icon: Icons.add,
        label: 'Cột',
        tooltip: 'Thêm cột cuối (tối đa ${SimMatrix.maxCols})',
        onPressed: e.cols < SimMatrix.maxCols
            ? () => c.resizeSimMatrix(cols: 1)
            : null,
      ),
      _Action(
        icon: Icons.remove,
        label: 'Cột',
        tooltip: 'Bớt cột cuối',
        onPressed: e.cols > 1 ? () => c.resizeSimMatrix(cols: -1) : null,
      ),
      const _Divider(),
      ...marks,
      const _Divider(),
      delete,
    ];
  }
  return [delete];
}

/// Hộp thoại nhập nhanh cả mảng (điền sẵn giá trị hiện tại).
Future<void> _editArrayValues(
    BuildContext context, DrawingController c, SimArray a) async {
  final input = TextEditingController(text: a.values.join(', '));
  final text = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Nhập mảng'),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: input,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Giá trị cách nhau bởi dấu phẩy',
            hintText: '5, 2, 9, 1, 7',
          ),
          onSubmitted: (v) => Navigator.of(context).pop(v),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(input.text),
          child: const Text('Đặt'),
        ),
      ],
    ),
  );
  input.dispose();
  if (text != null) c.setSimArrayValues(text);
}

/// Ô màu trạng thái (vuông, viền mảnh); đang là màu của ô chọn → viền đậm.
class _MarkSwatch extends StatelessWidget {
  const _MarkSwatch({
    required this.color,
    required this.border,
    required this.tooltip,
    required this.selected,
    required this.onPressed,
  });

  final Color color;
  final Color border;
  final String tooltip;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Opacity(
            opacity: onPressed == null ? 0.45 : 1,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: color,
                border: Border.all(
                    color: selected ? accent : border,
                    width: selected ? 2.5 : 1),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
