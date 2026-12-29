// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../algebra/combinatorics.dart';

/// Máy tính nhanh n!, A(n, k), C(n, k). Trả về dòng chữ để chèn vào trang
/// (vd "C(10, 3) = 120"), hoặc null nếu đóng.
Future<String?> showCombinatoricsCalculator(BuildContext context) =>
    showDialog<String>(
      context: context,
      builder: (_) => const CombinatoricsCalculator(),
    );

enum CombKind {
  factorial('n!', 'Hoán vị Pₙ = n!'),
  arrangement('A(n, k)', 'Chỉnh hợp A = n! / (n − k)!'),
  combination('C(n, k)', 'Tổ hợp C = n! / (k! (n − k)!)');

  const CombKind(this.label, this.formula);
  final String label;
  final String formula;
}

class CombinatoricsCalculator extends StatefulWidget {
  const CombinatoricsCalculator({super.key});

  /// Lựa chọn lần trước (mở lại vẫn giữ).
  static CombKind _lastKind = CombKind.combination;
  static String _lastN = '10', _lastK = '3';

  @override
  State<CombinatoricsCalculator> createState() =>
      _CombinatoricsCalculatorState();
}

class _CombinatoricsCalculatorState extends State<CombinatoricsCalculator> {
  late final TextEditingController _n =
      TextEditingController(text: CombinatoricsCalculator._lastN);
  late final TextEditingController _k =
      TextEditingController(text: CombinatoricsCalculator._lastK);
  CombKind _kind = CombinatoricsCalculator._lastKind;

  @override
  void dispose() {
    CombinatoricsCalculator._lastN = _n.text;
    CombinatoricsCalculator._lastK = _k.text;
    CombinatoricsCalculator._lastKind = _kind;
    _n.dispose();
    _k.dispose();
    super.dispose();
  }

  /// (Dòng chèn vào trang, lỗi) cho [kind] với n, k đang nhập.
  (String?, String?) _result(CombKind kind) {
    final n = int.tryParse(_n.text.trim());
    if (n == null) return (null, 'Nhập n là số nguyên');
    final kText = _k.text.trim();
    final k = int.tryParse(kText);
    try {
      switch (kind) {
        case CombKind.factorial:
          return ('$n! = ${groupDigits(factorial(n))}', null);
        case CombKind.arrangement:
          if (k == null) return (null, 'Nhập k');
          return ('A($n, $k) = ${groupDigits(arrangements(n, k))}', null);
        case CombKind.combination:
          if (k == null) return (null, 'Nhập k');
          return ('C($n, $k) = ${groupDigits(combinations(n, k))}', null);
      }
    } on CombinatoricsError catch (e) {
      return (null, e.message);
    }
  }

  void _insert() {
    final (text, _) = _result(_kind);
    if (text != null) Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (selected, _) = _result(_kind);
    Widget field(String label, TextEditingController c, Key key) => SizedBox(
          width: 110,
          child: TextField(
            key: key,
            controller: c,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: label,
              isDense: true,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _insert(),
          ),
        );
    return AlertDialog(
      title: const Text('Máy tính Tổ hợp'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                field('n', _n, const Key('comb-n')),
                const SizedBox(width: 12),
                field('k', _k, const Key('comb-k')),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '0 ≤ k ≤ n ≤ $maxCombinatoricsN',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final kind in CombKind.values) _row(kind, scheme),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Đóng'),
        ),
        FilledButton.icon(
          onPressed: selected == null ? null : _insert,
          icon: const Icon(Icons.input, size: 18),
          label: const Text('Chèn kết quả vào trang'),
        ),
      ],
    );
  }

  Widget _row(CombKind kind, ColorScheme scheme) {
    final (text, error) = _result(kind);
    final on = kind == _kind;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: on ? scheme.secondaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => setState(() => _kind = kind),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  on ? Icons.radio_button_checked : Icons.radio_button_off,
                  size: 18,
                  color: on ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        text ?? '${kind.label}: $error',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: text == null ? scheme.error : null,
                        ),
                      ),
                      Text(
                        kind.formula,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
