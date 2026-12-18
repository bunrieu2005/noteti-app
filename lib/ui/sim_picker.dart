// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sim/sim_array.dart';
import '../models/sim/sim_element.dart';
import '../models/sim/sim_generate.dart';
import '../models/sim/sim_graph.dart';
import '../models/sim/sim_linked_list.dart';
import '../models/sim/sim_matrix.dart';
import '../models/sim/sim_stack_queue.dart';
import '../storage/file_actions.dart';

/// Mở hộp thoại tạo đối tượng mô phỏng loại [kind]; chọn xong → chèn vào
/// giữa phần trang đang nhìn.
Future<void> openSimPicker(BuildContext context, FileActions files,
    {SimKind kind = SimKind.array}) async {
  final sim = await showDialog<SimElement>(
    context: context,
    builder: (context) => SimPickerDialog(kind: kind),
  );
  if (sim != null) files.insertSim(sim);
}

/// Loại đối tượng mô phỏng.
enum SimKind {
  array('Mảng 1 chiều', Icons.data_array, 1, SimArray.maxLength, 8),
  matrix('Bảng 2 chiều / QHĐ', Icons.grid_on, 1, SimMatrix.maxRows, 4),
  stack('Ngăn xếp (Stack)', Icons.layers_outlined, 0, SimContainer.maxLength,
      3),
  queue('Hàng đợi (Queue)', Icons.view_week_outlined, 0,
      SimContainer.maxLength, 3),
  list('Danh sách liên kết', Icons.linear_scale, 0, SimLinkedList.maxLength,
      4),
  tree('Cây nhị phân', Icons.account_tree_outlined, 1, SimGraph.maxVertices,
      7),
  graph('Đồ thị', Icons.hub_outlined, 1, 15, 6);

  const SimKind(this.label, this.icon, this.minCount, this.maxCount,
      this.defaultCount);

  final String label;
  final IconData icon;

  /// Số phần tử (bảng: số hàng; cây / đồ thị: số đỉnh) cho phép / mặc định.
  final int minCount;
  final int maxCount;
  final int defaultCount;

  bool get isContainer => this == stack || this == queue;

  /// Các cách tạo dữ liệu ban đầu, theo thứ tự hiện (chỉ 1 cách → không
  /// hiện lựa chọn).
  List<SimFill> get fills => switch (this) {
        matrix => const [SimFill.preset, SimFill.manual],
        tree => const [SimFill.preset, SimFill.manual],
        graph => const [SimFill.manual, SimFill.preset],
        _ => const [SimFill.manual],
      };

  String fillLabel(SimFill f) => switch ((this, f)) {
        (matrix, SimFill.preset) => 'Điền sẵn',
        (tree, SimFill.preset) => 'Đánh số',
        (graph, SimFill.preset) => 'Chỉ đỉnh',
        (graph, SimFill.manual) => 'Tự ghi cạnh',
        _ => 'Tự ghi',
      };
}

/// Cách tạo dữ liệu ban đầu.
enum SimFill { manual, preset }

/// Hộp thoại tạo một loại đối tượng mô phỏng: tên, số phần tử, dữ liệu
/// ngẫu nhiên hoặc tự ghi (ngăn xếp ⇄ hàng đợi đổi qua lại được).
class SimPickerDialog extends StatefulWidget {
  const SimPickerDialog({super.key, this.kind = SimKind.array});

  final SimKind kind;

  @override
  State<SimPickerDialog> createState() => _SimPickerDialogState();
}

class _SimPickerDialogState extends State<SimPickerDialog> {
  late SimKind _kind = widget.kind;
  late SimFill _fill = _kind.fills.first;
  late int _count = _kind.defaultCount;
  int _cols = 6;

  final TextEditingController _name = TextEditingController();
  final TextEditingController _values = TextEditingController();
  final TextEditingController _preset = TextEditingController();

  /// Mảng: sắp tăng / giảm dần (null = giữ nguyên thứ tự gõ).
  bool? _ascending;
  bool _directed = false;
  bool _weighted = false;
  late bool _letters = _kind == SimKind.graph;

  @override
  void dispose() {
    for (final c in [_name, _values, _preset]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Các hàng của bảng tự ghi: mỗi dòng một hàng.
  List<List<String>> get _matrixRows => [
        for (final line in _values.text.split('\n'))
          if (parseSimValues(line).isNotEmpty) parseSimValues(line),
      ];

  ({List<SimEdge> edges, int vertices}) get _parsedEdges =>
      parseEdgeList(_values.text, letters: _letters, directed: _directed);

  /// Gõ dữ liệu tự ghi → số phần tử / kích thước bảng chạy theo.
  void _onValuesChanged(String _) {
    setState(() {
      switch (_kind) {
        case SimKind.matrix:
          final rows = _matrixRows;
          if (rows.isEmpty) return;
          _count = rows.length.clamp(1, SimMatrix.maxRows);
          _cols = rows.map((r) => r.length).reduce(math.max).clamp(
                1,
                SimMatrix.maxCols,
              );
        case SimKind.graph:
          final n = _parsedEdges.vertices;
          if (n > _count) _count = n.clamp(1, SimGraph.maxVertices);
        case SimKind.tree:
          break;
        default:
          final n = parseSimValues(_values.text).length;
          if (n > 0) _count = n.clamp(_kind.minCount, _kind.maxCount);
      }
    });
  }

  void _create() {
    final n = _count.clamp(_kind.minCount, _kind.maxCount);
    final manual = parseSimValues(_values.text);
    List<String> items() => fitCount(manual, n);
    // Mảng có chọn tăng / giảm dần: sắp các giá trị đã gõ; chưa gõ gì thì
    // sinh số ngẫu nhiên đã sắp.
    List<String> arrayValues() {
      final asc = _ascending;
      if (asc == null) return items();
      final values = manual.isEmpty
          ? randomValues(n, sorted: true)
          : sortedValues(manual.take(n).toList());
      return fitCount(asc ? values : values.reversed.toList(), n);
    }
    final SimElement sim = switch (_kind) {
      SimKind.array => SimArray(x: 0, y: 0, values: arrayValues()),
      SimKind.stack => SimStack(x: 0, y: 0, items: items()),
      SimKind.queue => SimQueue(x: 0, y: 0, items: items()),
      SimKind.list => SimLinkedList(x: 0, y: 0, values: items()),
      SimKind.matrix => SimMatrix(
          x: 0,
          y: 0,
          rows: n,
          cols: _cols,
          values: switch (_fill) {
            SimFill.manual => [
                for (var r = 0; r < n; r++)
                  ...fitCount(
                      r < _matrixRows.length ? _matrixRows[r] : const [],
                      _cols),
              ],
            SimFill.preset =>
              List<String>.filled(n * _cols, _preset.text.trim()),
          },
        ),
      SimKind.tree => switch (_fill) {
          SimFill.preset => completeTree(n, letters: _letters),
          SimFill.manual => treeFromLevelOrder(manual),
        },
      SimKind.graph => () {
          final parsed = _parsedEdges;
          final edges = switch (_fill) {
            SimFill.manual => parsed.edges,
            SimFill.preset => const <SimEdge>[],
          };
          final hasWeights = edges.any((e) => e.weight.isNotEmpty);
          final g = circleGraph(
            _fill == SimFill.manual ? math.max(n, parsed.vertices) : n,
            edges: edges,
            directed: _directed,
            weighted: _weighted || hasWeights,
            letters: _letters,
          );
          return g.weighted ? g.withWeighted(true) : g;
        }(),
    };
    final name = SimElement.cleanName(_name.text);
    Navigator.of(context).pop(name.isEmpty ? sim : sim.withName(name));
  }

  @override
  Widget build(BuildContext context) {
    final kind = _kind;
    final manualTree = kind == SimKind.tree && _fill == SimFill.manual;
    return AlertDialog(
      title: Row(
        children: [
          Icon(kind.isContainer ? Icons.layers_outlined : kind.icon),
          const SizedBox(width: 10),
          Expanded(
              child:
                  Text(kind.isContainer ? 'Ngăn xếp / Hàng đợi' : kind.label)),
        ],
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (kind.isContainer) ...[
                Wrap(
                  spacing: 6,
                  children: [
                    for (final k in const [SimKind.stack, SimKind.queue])
                      ChoiceChip(
                        avatar: Icon(k.icon, size: 18),
                        label: Text(k.label),
                        selected: kind == k,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _kind = k),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _name,
                      autofocus: true,
                      maxLength: SimElement.maxNameLength,
                      decoration: InputDecoration(
                        labelText: switch (kind) {
                          SimKind.array => 'Tên mảng',
                          SimKind.matrix => 'Tên bảng',
                          SimKind.tree => 'Tên cây',
                          SimKind.graph => 'Tên đồ thị',
                          _ => 'Tên',
                        },
                        counterText: '',
                      ),
                      onSubmitted: (_) => _create(),
                    ),
                  ),
                  if (!manualTree) ...[
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 150,
                      child: _Count(
                        key: ValueKey(('count', kind)),
                        label: switch (kind) {
                          SimKind.matrix => 'Số hàng',
                          SimKind.tree => 'Số node',
                          SimKind.graph => 'Số đỉnh',
                          _ => 'Số phần tử',
                        },
                        value: _count.clamp(kind.minCount, kind.maxCount),
                        min: kind.minCount,
                        max: kind.maxCount,
                        onChanged: (v) => setState(() => _count = v),
                      ),
                    ),
                  ],
                  if (kind == SimKind.matrix) ...[
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 150,
                      child: _Count(
                        key: const ValueKey('cols'),
                        label: 'Số cột',
                        value: _cols,
                        min: 1,
                        max: SimMatrix.maxCols,
                        onChanged: (v) => setState(() => _cols = v),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              if (kind.fills.length > 1) ...[
                Wrap(
                  spacing: 6,
                  children: [
                    for (final f in kind.fills)
                      ChoiceChip(
                        label: Text(kind.fillLabel(f)),
                        selected: _fill == f,
                        onSelected: (_) => setState(() => _fill = f),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              ..._fillOptions(kind),
              if (kind == SimKind.graph) ...[
                const SizedBox(height: 4),
                Wrap(
                  children: [
                    _Check(
                        label: 'Có hướng',
                        value: _directed,
                        onChanged: (v) => setState(() => _directed = v)),
                    _Check(
                        label: 'Có trọng số',
                        value: _weighted,
                        onChanged: (v) => setState(() => _weighted = v)),
                    _Check(
                        label: 'Nhãn A, B, C',
                        value: _letters,
                        onChanged: (v) => setState(() => _letters = v)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(onPressed: _create, child: const Text('Chèn')),
      ],
    );
  }

  /// Ô nhập theo cách tạo dữ liệu đang chọn.
  List<Widget> _fillOptions(SimKind kind) {
    switch (_fill) {
      case SimFill.manual:
        final multiLine = kind == SimKind.matrix || kind == SimKind.graph;
        return [
          TextField(
            key: ValueKey(('values', kind)),
            controller: _values,
            minLines: multiLine ? 3 : 1,
            maxLines: multiLine ? 6 : 1,
            keyboardType: multiLine ? TextInputType.multiline : null,
            decoration: InputDecoration(
              labelText: switch (kind) {
                SimKind.matrix => 'Giá trị từng hàng',
                SimKind.tree => 'Giá trị theo tầng',
                SimKind.graph => 'Danh sách cạnh',
                _ => 'Giá trị',
              },
              hintText: switch (kind) {
                SimKind.matrix => '1 2 3\n4 5 6',
                SimKind.tree => '8, 3, 10, 1, 6, null, 14',
                SimKind.graph =>
                  _letters ? 'A B 4, A C 2\nB D 5' : '0 1 4, 0 2 2\n1 3 5',
                _ => '5, 2, 9, 1, 7',
              },
              // Nhãn luôn nằm trên → số mẫu hiện sẵn, không cần bấm vào ô.
              floatingLabelBehavior: FloatingLabelBehavior.always,
              border: const OutlineInputBorder(),
            ),
            onChanged: _onValuesChanged,
            onSubmitted: multiLine ? null : (_) => _create(),
          ),
          if (kind == SimKind.array) ...[
            const SizedBox(height: 6),
            Wrap(
              children: [
                // Bấm lại ô đang tích → bỏ chọn (giữ thứ tự gõ).
                for (final asc in const [true, false])
                  _Check(
                    label: asc ? 'Tăng dần' : 'Giảm dần',
                    value: _ascending == asc,
                    onChanged: (on) =>
                        setState(() => _ascending = on ? asc : null),
                  ),
              ],
            ),
          ],
        ];
      case SimFill.preset:
        return switch (kind) {
          SimKind.matrix => [
              TextField(
                controller: _preset,
                decoration: const InputDecoration(
                  labelText: 'Giá trị mọi ô',
                  hintText: '0',
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                ),
                onSubmitted: (_) => _create(),
              ),
            ],
          SimKind.tree => [
              _Check(
                  label: 'Nhãn A, B, C (thay vì 0, 1, 2)',
                  value: _letters,
                  onChanged: (v) => setState(() => _letters = v)),
            ],
          _ => const [],
        };
    }
  }
}

/// Ô chọn số lượng [min]..[max]: gõ số hoặc bấm [−] / [+].
class _Count extends StatefulWidget {
  const _Count({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  State<_Count> createState() => _CountState();
}

class _CountState extends State<_Count> {
  late final TextEditingController _text =
      TextEditingController(text: '${widget.value}');

  @override
  void didUpdateWidget(_Count old) {
    super.didUpdateWidget(old);
    if (int.tryParse(_text.text) != widget.value) {
      _text.text = '${widget.value}';
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _set(int v) => widget.onChanged(v.clamp(widget.min, widget.max));

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    return InputDecorator(
      decoration: InputDecoration(
        labelText: widget.label,
        isDense: true,
        contentPadding: const EdgeInsets.fromLTRB(0, 8, 0, 4),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.remove, size: 18),
            tooltip: 'Bớt',
            visualDensity: VisualDensity.compact,
            onPressed: v > widget.min ? () => _set(v - 1) : null,
          ),
          Expanded(
            child: TextField(
              controller: _text,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration.collapsed(hintText: ''),
              onChanged: (s) {
                final n = int.tryParse(s);
                if (n != null) _set(n);
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add, size: 18),
            tooltip: 'Thêm',
            visualDensity: VisualDensity.compact,
            onPressed: v < widget.max ? () => _set(v + 1) : null,
          ),
        ],
      ),
    );
  }
}

/// Ô tích có nhãn (bấm cả nhãn cũng đổi).
class _Check extends StatelessWidget {
  const _Check({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
          Flexible(child: Text(label)),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}
