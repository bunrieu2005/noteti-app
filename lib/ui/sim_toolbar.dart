part of 'selection_toolbar.dart';

/// Thanh nổi của đối tượng mô phỏng:
/// - Mảng: [Nhập mảng…] [−] [+] | 5 màu ô [Biến] | con trỏ i j k l r mid
///   | [Xóa]
/// - Bảng: [+ Hàng] [− Hàng] [+ Cột] [− Cột] | 5 màu ô [Xóa màu] | [Xóa]
/// - Ngăn xếp: [ô nhập][Push] [Pop] | màu | [Xóa]
/// - Hàng đợi: [ô nhập][Enqueue] [Dequeue] | màu | [Xóa]
/// - Danh sách: [ô nhập][Thêm node] [Xóa node] | màu | [Xóa]
/// - Đồ thị: [+ Đỉnh] [Nối cạnh] [Xóa đỉnh / cạnh] | [Có hướng]
///   [Trọng số] [0,1,2] [A,B,C] | màu | [Xóa]
List<Widget> _simButtons(
    BuildContext context, DrawingController c, SimElement e, Widget delete) {
  // [Đặt tên] luôn đứng ngay trước [Xóa].
  delete = Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _Button(
        icon: Icons.label_outline,
        tooltip: e.name.isEmpty ? 'Đặt tên' : 'Đổi tên "${e.name}"',
        onPressed: () => _renameSim(context, c, e),
      ),
      delete,
    ],
  );
  final palette = NotetiThemeData.of(context).board.sim;
  final focus = c.simFocus;
  final focusedMark = focus == null ? null : e.cellMarks[focus];
  final swatches = <Widget>[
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
  ];
  final marks = <Widget>[
    ...swatches,
    _Button(
      icon: Icons.format_color_reset_outlined,
      tooltip: 'Xóa màu mọi ô',
      onPressed: c.clearSimMarks,
    ),
  ];

  if (e is SimArray) {
    final marks = <Widget>[
      ...swatches,
      _Action(
        icon: Icons.add_box_outlined,
        label: 'Biến',
        tooltip: 'Đặt thêm biến (sum, max, ans…) — kéo đi đâu cũng được, '
            'bấm đúp ô để ghi giá trị',
        onPressed: () => _addVariables(context, c),
      ),
    ];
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
  if (e is SimVar) {
    return [...swatches, const _Divider(), delete];
  }
  if (e is SimContainer || e is SimLinkedList) {
    final (pushLabel, pushTip, popLabel, popTip, canPush, canPop) = switch (e) {
      SimStack st => (
          'Push',
          'Push: thêm giá trị lên đỉnh (Enter)',
          'Pop',
          'Pop: lấy phần tử đỉnh ra',
          !st.isFull,
          !st.isEmpty,
        ),
      SimQueue q => (
          'Enqueue',
          'Enqueue: thêm giá trị vào cuối (rear) — Enter',
          'Dequeue',
          'Dequeue: lấy phần tử đầu (front) ra',
          !q.isFull,
          !q.isEmpty,
        ),
      SimLinkedList l => (
          'Thêm node',
          focus == null
              ? 'Thêm node vào cuối danh sách (Enter) — bấm chọn 1 node để '
                  'chèn ngay sau nó'
              : 'Chèn node sau node ${focus + 1} (Enter)',
          'Xóa node',
          focus == null ? 'Xóa node cuối' : 'Xóa node đang chọn',
          !l.isFull,
          !l.isEmpty,
        ),
      _ => ('', '', '', '', false, false),
    };
    return [
      _PushField(
        label: pushLabel,
        tooltip: pushTip,
        enabled: canPush,
        onSubmit: c.simPush,
      ),
      _Action(
        icon: e is SimLinkedList ? Icons.remove_circle_outline : Icons.logout,
        label: popLabel,
        tooltip: popTip,
        onPressed: canPop ? c.simPop : null,
      ),
      const _Divider(),
      ...marks,
      const _Divider(),
      delete,
    ];
  }
  if (e is SimGraph) {
    final edge = c.simEdgeFocus;
    return [
      _Action(
        icon: Icons.add_circle_outline,
        label: 'Đỉnh',
        tooltip: 'Thêm đỉnh vào chỗ trống (hoặc bấm đúp chỗ trống trong khung)',
        onPressed: e.isFull ? null : c.addSimVertex,
      ),
      _Choice(
        label: 'Nối cạnh',
        tooltip: c.simConnectMode
            ? 'Đang nối: bấm đỉnh đầu rồi đỉnh cuối (bấm lại cặp cũ để bỏ '
                'cạnh) — Esc để thoát'
            : 'Nối cạnh: bấm 2 đỉnh để nối / bỏ cạnh',
        selected: c.simConnectMode,
        onPressed: c.toggleSimConnect,
      ),
      _Button(
        icon: Icons.backspace_outlined,
        tooltip: edge != null
            ? 'Xóa cạnh đang chọn (Delete)'
            : focus != null
                ? 'Xóa đỉnh đang chọn và các cạnh của nó (Delete)'
                : 'Xóa đỉnh / cạnh — bấm chọn trước',
        onPressed: edge != null || focus != null
            ? () => c.deleteSimGraphFocus()
            : null,
      ),
      const _Divider(),
      _Choice(
        label: 'Có hướng',
        tooltip: 'Cạnh có hướng (mũi tên) / vô hướng',
        selected: e.directed,
        onPressed: c.toggleSimDirected,
      ),
      _Choice(
        label: 'Trọng số',
        tooltip: 'Hiện trọng số cạnh — bấm đúp số trên cạnh để sửa',
        selected: e.weighted,
        onPressed: c.toggleSimWeighted,
      ),
      _Choice(
        label: '0,1,2',
        tooltip: 'Đánh lại nhãn đỉnh 0, 1, 2…',
        selected: !e.letters,
        onPressed: () => c.setSimLetters(false),
      ),
      _Choice(
        label: 'A,B,C',
        tooltip: 'Đánh lại nhãn đỉnh A, B, C…',
        selected: e.letters,
        onPressed: () => c.setSimLetters(true),
      ),
      const _Divider(),
      ...marks,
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

/// Hộp thoại đặt / đổi tên đối tượng mô phỏng.
Future<void> _renameSim(
    BuildContext context, DrawingController c, SimElement e) async {
  final input = TextEditingController(text: e.name);
  final text = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Đặt tên'),
      content: SizedBox(
        width: 320,
        child: TextField(
          controller: input,
          autofocus: true,
          maxLength: SimElement.maxNameLength,
          decoration: const InputDecoration(
            labelText: 'Tên (để trống = bỏ tên)',
            hintText: 'vd: a, dp, S',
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
  if (text != null) c.renameSim(text);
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

/// Hộp thoại [Biến]: chỉ hỏi tên (nhiều biến cách nhau bởi dấu phẩy /
/// khoảng trắng); giá trị ghi sau bằng bấm đúp ô.
Future<void> _addVariables(BuildContext context, DrawingController c) async {
  final text = await showDialog<String>(
    context: context,
    builder: (context) => const _VariableNameDialog(),
  );
  if (text != null) c.addSimVariables(parseSimValues(text));
}

/// Hộp thoại giữ ô nhập riêng — chỉ hủy khi hộp thoại đã đóng hẳn (sau
/// hiệu ứng đóng), tránh dùng ô nhập đã hủy.
class _VariableNameDialog extends StatefulWidget {
  const _VariableNameDialog();

  @override
  State<_VariableNameDialog> createState() => _VariableNameDialogState();
}

class _VariableNameDialogState extends State<_VariableNameDialog> {
  final TextEditingController _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Đặt thêm biến'),
      content: SizedBox(
        width: 320,
        child: TextField(
          controller: _input,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Tên biến',
            hintText: 'sum, max',
            floatingLabelBehavior: FloatingLabelBehavior.always,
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
          onPressed: () => Navigator.of(context).pop(_input.text),
          child: const Text('Đặt'),
        ),
      ],
    );
  }
}

/// Ô nhập nhỏ + nút [Push] / [Enqueue] / [Thêm node]. Enter = bấm nút;
/// thêm xong ô nhập xóa trống và giữ focus để gõ tiếp giá trị sau.
class _PushField extends StatefulWidget {
  const _PushField({
    required this.label,
    required this.tooltip,
    required this.enabled,
    required this.onSubmit,
  });

  final String label;
  final String tooltip;
  final bool enabled;

  /// Trả về true nếu đã thêm (→ xóa ô nhập).
  final bool Function(String value) onSubmit;

  @override
  State<_PushField> createState() => _PushFieldState();
}

class _PushFieldState extends State<_PushField> {
  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'sim-push');

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    if (!widget.enabled) return;
    if (widget.onSubmit(_input.text)) _input.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 72,
          height: 30,
          child: TextField(
            controller: _input,
            focusNode: _focus,
            enabled: widget.enabled,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14),
            decoration: const InputDecoration(
              isDense: true,
              hintText: 'giá trị',
              contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 7),
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => _submit(),
          ),
        ),
        ListenableBuilder(
          listenable: _input,
          builder: (context, _) => _Action(
            icon: Icons.login,
            label: widget.label,
            tooltip: widget.tooltip,
            onPressed: widget.enabled && _input.text.trim().isNotEmpty
                ? _submit
                : null,
          ),
        ),
      ],
    );
  }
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
