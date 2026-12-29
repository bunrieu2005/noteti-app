// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../algebra/solver_report.dart';

/// Giải nhanh: phương trình bậc 2 / bậc 3, hệ 2 ẩn, cấp số cộng / nhân.
/// Trả về lời giải (nhiều dòng) để chèn vào trang, hoặc null nếu đóng.
Future<String?> showSolverDialog(BuildContext context, {SolverKind? initial}) =>
    showDialog<String>(
      context: context,
      builder: (_) => SolverDialog(initial: initial),
    );

class SolverDialog extends StatefulWidget {
  const SolverDialog({super.key, this.initial});

  final SolverKind? initial;

  static SolverKind _lastKind = SolverKind.quadratic;

  /// Ô nhập lần trước của từng dạng.
  static final Map<SolverKind, List<String>> _lastInputs = {
    SolverKind.quadratic: ['1', '-3', '2'],
    SolverKind.cubic: ['1', '-6', '11', '-6'],
    SolverKind.system: ['2', '1', '5', '1', '-1', '1'],
    SolverKind.arithmetic: ['3', '2', '10'],
    SolverKind.geometric: ['1', '1/2', '10'],
  };

  @override
  State<SolverDialog> createState() => _SolverDialogState();
}

class _SolverDialogState extends State<SolverDialog> {
  late SolverKind _kind = widget.initial ?? SolverDialog._lastKind;
  late final Map<SolverKind, List<TextEditingController>> _inputs = {
    for (final k in SolverKind.values)
      k: [
        for (final v in SolverDialog._lastInputs[k]!)
          TextEditingController(text: v),
      ],
  };

  @override
  void dispose() {
    SolverDialog._lastKind = _kind;
    for (final MapEntry(key: k, value: cs) in _inputs.entries) {
      SolverDialog._lastInputs[k] = [for (final c in cs) c.text];
      for (final c in cs) {
        c.dispose();
      }
    }
    super.dispose();
  }

  SolverReport get _report =>
      solve(_kind, [for (final c in _inputs[_kind]!) c.text]);

  void _insert() {
    final r = _report;
    if (r.ok) Navigator.of(context).pop(r.text);
  }

  String get _hint => switch (_kind) {
        SolverKind.quadratic => 'ax² + bx + c = 0',
        SolverKind.cubic => 'ax³ + bx² + cx + d = 0',
        SolverKind.system => 'a₁x + b₁y = c₁;  a₂x + b₂y = c₂',
        SolverKind.arithmetic => 'uₙ = u₁ + (n − 1)d;  Sₙ = n(u₁ + uₙ)/2',
        SolverKind.geometric => 'uₙ = u₁·qⁿ⁻¹;  Sₙ = u₁(1 − qⁿ)/(1 − q)',
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final report = _report;
    final fields = _inputs[_kind]!;
    return AlertDialog(
      title: const Text('Giải nhanh'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final k in SolverKind.values)
                  ChoiceChip(
                    label: Text(k.label),
                    selected: k == _kind,
                    onSelected: (_) => setState(() => _kind = k),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(_hint, style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < fields.length; i++)
                  SizedBox(
                    width: 76,
                    child: TextField(
                      key: Key('solver-${_kind.name}-$i'),
                      controller: fields[i],
                      decoration: InputDecoration(
                        labelText: _kind.fields[i],
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _insert(),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: report.ok
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final l in report.lines)
                          Text(l, style: const TextStyle(fontSize: 16)),
                      ],
                    )
                  : Text(report.error!, style: TextStyle(color: scheme.error)),
            ),
            const SizedBox(height: 6),
            Text(
              'Nhập số nguyên, phân số 3/4 hoặc thập phân 0,5.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Đóng'),
        ),
        FilledButton.icon(
          onPressed: report.ok ? _insert : null,
          icon: const Icon(Icons.input, size: 18),
          label: const Text('Chèn kết quả vào trang'),
        ),
      ],
    );
  }
}
