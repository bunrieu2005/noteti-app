// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/sim/sim_array.dart';
import '../models/sim/sim_element.dart';
import '../models/sim/sim_matrix.dart';
import '../storage/file_actions.dart';

/// Mở hộp thoại "Mô phỏng cấu trúc dữ liệu"; chọn xong → chèn vào giữa
/// phần trang đang nhìn.
Future<void> openSimPicker(BuildContext context, FileActions files) async {
  final sim = await showDialog<SimElement>(
    context: context,
    builder: (context) => const SimPickerDialog(),
  );
  if (sim != null) files.insertSim(sim);
}

/// Hộp thoại tạo đối tượng mô phỏng: Mảng 1 chiều (nhập nhanh giá trị) hoặc
/// Bảng 2 chiều / QHĐ (R × C, giá trị điền sẵn).
class SimPickerDialog extends StatefulWidget {
  const SimPickerDialog({super.key});

  @override
  State<SimPickerDialog> createState() => _SimPickerDialogState();
}

enum _Kind { array, matrix }

class _SimPickerDialogState extends State<SimPickerDialog> {
  _Kind _kind = _Kind.array;
  final TextEditingController _values =
      TextEditingController(text: '5, 2, 9, 1, 7');
  final TextEditingController _fill = TextEditingController();
  int _rows = 4;
  int _cols = 6;

  @override
  void dispose() {
    _values.dispose();
    _fill.dispose();
    super.dispose();
  }

  void _create() {
    final SimElement sim;
    if (_kind == _Kind.array) {
      final values = parseSimValues(_values.text);
      sim = SimArray(
        x: 0,
        y: 0,
        values: values.isEmpty
            ? List<String>.filled(5, '')
            : values.take(SimArray.maxLength).toList(),
      );
    } else {
      final fill = _fill.text.trim();
      sim = SimMatrix(
        x: 0,
        y: 0,
        rows: _rows,
        cols: _cols,
        values: List<String>.filled(_rows * _cols, fill),
      );
    }
    Navigator.of(context).pop(sim);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mô phỏng cấu trúc dữ liệu'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<_Kind>(
              segments: const [
                ButtonSegment(
                  value: _Kind.array,
                  icon: Icon(Icons.data_array),
                  label: Text('Mảng 1 chiều'),
                ),
                ButtonSegment(
                  value: _Kind.matrix,
                  icon: Icon(Icons.grid_on),
                  label: Text('Bảng 2 chiều / QHĐ'),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() => _kind = s.first),
            ),
            const SizedBox(height: 16),
            if (_kind == _Kind.array) ...[
              TextField(
                controller: _values,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Giá trị (cách nhau bởi dấu phẩy)',
                  hintText: '5, 2, 9, 1, 7',
                ),
                onSubmitted: (_) => _create(),
              ),
              const SizedBox(height: 8),
              const Text(
                'Bấm ô → chọn ô · Chuột phải → đổi màu · Bấm đúp → sửa số · '
                'Thêm con trỏ i, j, mid… trên thanh nổi rồi kéo mũi tên.',
                style: TextStyle(fontSize: 12),
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: _Count(
                      label: 'Số hàng',
                      value: _rows,
                      max: SimMatrix.maxRows,
                      onChanged: (v) => setState(() => _rows = v),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _Count(
                      label: 'Số cột',
                      value: _cols,
                      max: SimMatrix.maxCols,
                      onChanged: (v) => setState(() => _cols = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _fill,
                decoration: const InputDecoration(
                  labelText: 'Điền sẵn mọi ô (để trống nếu không cần)',
                  hintText: 'vd: 0 hoặc ∞',
                ),
                onSubmitted: (_) => _create(),
              ),
              const SizedBox(height: 8),
              const Text(
                'Bấm đúp ô để điền (Tab → ô kế tiếp) · Chuột phải để tô màu '
                'ô cơ sở / đường đi / loang BFS.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ],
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
}

/// Ô chọn số lượng 1..[max] với nút [−] / [+].
class _Count extends StatelessWidget {
  const _Count({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.remove, size: 18),
            tooltip: 'Bớt',
            visualDensity: VisualDensity.compact,
            onPressed: value > 1 ? () => onChanged(value - 1) : null,
          ),
          Expanded(child: Text('$value', textAlign: TextAlign.center)),
          IconButton(
            icon: const Icon(Icons.add, size: 18),
            tooltip: 'Thêm',
            visualDensity: VisualDensity.compact,
            onPressed: value < max ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}
