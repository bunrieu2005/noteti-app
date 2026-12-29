// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../algebra/expr_parser.dart';
import '../../canvas/algebra_renderer.dart';
import '../../models/algebra/function_graph.dart';
import '../board_theme.dart';
import '../theme/noteti_theme.dart';

/// Hộp thoại nhập / sửa đồ thị: f(x), g(x), khung nhìn, lưới, tiệm cận,
/// tô diện tích — xem trước trực tiếp, lỗi gõ hiện ngay dưới ô (không chặn
/// khi đang gõ dở). Trả về đồ thị mới, hoặc null nếu hủy.
Future<FunctionGraph?> showGraphDialog(
  BuildContext context,
  FunctionGraph initial, {
  bool editing = false,
}) =>
    showDialog<FunctionGraph>(
      context: context,
      builder: (_) => GraphDialog(initial: initial, editing: editing),
    );

class GraphDialog extends StatefulWidget {
  const GraphDialog({super.key, required this.initial, this.editing = false});

  final FunctionGraph initial;
  final bool editing;

  /// Hàm mẫu bấm nhanh.
  static const List<String> examples = [
    'x^2 - 2x - 3',
    'x^3 - 3x + 1',
    'x^4 - 2x^2',
    '(2x + 1)/(x - 1)',
    '(x^2 + x + 1)/(x + 1)',
    'sin(x)',
    'e^x',
    'ln(x)',
    'sqrt(x)',
    '|x - 1|',
  ];

  @override
  State<GraphDialog> createState() => _GraphDialogState();
}

class _GraphDialogState extends State<GraphDialog> {
  late final FunctionGraph _g = widget.initial;
  late final TextEditingController _f = TextEditingController(text: _g.f);
  late final TextEditingController _gx = TextEditingController(text: _g.g);
  late final List<TextEditingController> _win = [
    for (final v in [_g.xMin, _g.xMax, _g.yMin, _g.yMax])
      TextEditingController(text: _fmt(v)),
  ];
  late final TextEditingController _a = TextEditingController(text: _g.a);
  late final TextEditingController _b = TextEditingController(text: _g.b);
  late bool _grid = _g.grid;
  late bool _asymptotes = _g.asymptotes;
  late bool _area = _g.area;

  /// Khung hợp lệ gần nhất (xem trước vẫn vẽ khi đang gõ dở).
  late List<double> _lastWindow = [_g.xMin, _g.xMax, _g.yMin, _g.yMax];

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  void dispose() {
    for (final c in [_f, _gx, _a, _b, ..._win]) {
      c.dispose();
    }
    super.dispose();
  }

  static String? _exprError(String src, {bool optional = false}) {
    if (src.trim().isEmpty) return optional ? null : 'Nhập biểu thức theo x';
    final e = tryParseExpr(src).error;
    return e == null ? null : '${e.message} (ký tự ${e.position + 1})';
  }

  /// Khung nhìn đang nhập, hoặc lỗi.
  (List<double>?, String?) get _window {
    final v = [for (final c in _win) evalConstant(c.text)];
    if (v.any((e) => e == null)) return (null, 'Khung nhìn: nhập số');
    final w = v.cast<double>();
    if (w[1] <= w[0]) return (null, 'Cần x min < x max');
    if (w[3] <= w[2]) return (null, 'Cần y min < y max');
    if (w[1] - w[0] > 1e6 || w[3] - w[2] > 1e6) {
      return (null, 'Khung nhìn quá lớn');
    }
    return (w, null);
  }

  String? get _areaError {
    if (!_area) return null;
    final a = evalConstant(_a.text), b = evalConstant(_b.text);
    if (a == null || b == null) return 'Cận a, b phải là số (vd: -1, pi/2)';
    if (a == b) return 'Cần a ≠ b';
    return null;
  }

  FunctionGraph _build() {
    final (w, _) = _window;
    if (w != null) _lastWindow = w;
    final win = w ?? _lastWindow;
    return _g.copyWith(
      f: _f.text.trim(),
      g: _gx.text.trim(),
      xMin: win[0],
      xMax: win[1],
      yMin: win[2],
      yMax: win[3],
      grid: _grid,
      asymptotes: _asymptotes,
      area: _area,
      a: _a.text.trim(),
      b: _b.text.trim(),
    );
  }

  bool get _valid =>
      _exprError(_f.text) == null &&
      _exprError(_gx.text, optional: true) == null &&
      _window.$2 == null &&
      _areaError == null;

  void _submit() {
    if (_valid) Navigator.of(context).pop(_build());
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final preview = _build();
    final (_, winError) = _window;

    Widget field(
      TextEditingController c,
      String label, {
      String? hint,
      String? error,
      double? width,
      Key? key,
    }) {
      final f = TextField(
        key: key,
        controller: c,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          errorText: error,
          errorMaxLines: 2,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _submit(),
      );
      return width == null ? f : SizedBox(width: width, child: f);
    }

    final form = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        field(_f, 'y = f(x)',
            hint: 'vd: x^3 - 3x + 1',
            error: _exprError(_f.text),
            key: const Key('graph-f')),
        const SizedBox(height: 6),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final ex in GraphDialog.examples)
              ActionChip(
                label: Text(prettyExpr(ex)),
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _f.text = ex),
              ),
          ],
        ),
        const SizedBox(height: 10),
        field(_gx, 'y = g(x) (không bắt buộc)',
            hint: 'để trống nếu chỉ vẽ f',
            error: _exprError(_gx.text, optional: true),
            key: const Key('graph-g')),
        const SizedBox(height: 10),
        Text('Khung nhìn', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final (i, l) in const [
              (0, 'x min'),
              (1, 'x max'),
              (2, 'y min'),
              (3, 'y max'),
            ]) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(child: field(_win[i], l, key: Key('graph-win-$i'))),
            ],
          ],
        ),
        if (winError != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(winError, style: TextStyle(color: scheme.error)),
          ),
        const SizedBox(height: 4),
        Wrap(
          children: [
            _check('Lưới', _grid, (v) => _grid = v),
            _check('Tiệm cận (nét đứt)', _asymptotes, (v) => _asymptotes = v),
            _check('Tô diện tích', _area, (v) => _area = v),
          ],
        ),
        if (_area) ...[
          Row(
            children: [
              Expanded(child: field(_a, 'a', key: const Key('graph-a'))),
              const SizedBox(width: 6),
              Expanded(child: field(_b, 'b', key: const Key('graph-b'))),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _areaError ??
                  (_gx.text.trim().isEmpty
                      ? 'Miền giữa f và trục Ox trên [a; b]'
                      : 'Miền giữa f và g trên [a; b]'),
              style: TextStyle(
                color:
                    _areaError != null ? scheme.error : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          'Gõ: x^2, 2x, sqrt(x), |x|, sin, cos, tan, ln, log, e^x, pi; '
          'dấu phẩy thập phân 0,5 được.',
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
      ],
    );

    // AlertDialog đo bề rộng nội tại → không dùng LayoutBuilder; lấy theo
    // cỡ cửa sổ.
    final screen = MediaQuery.sizeOf(context);
    final side =
        math.min(300.0, math.min(screen.width * 0.32, screen.height * 0.5));
    return AlertDialog(
      title: Text(widget.editing ? 'Sửa đồ thị hàm số' : 'Đồ thị hàm số'),
      content: SizedBox(
        width: math.min(720.0, screen.width - 140),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: SingleChildScrollView(child: form)),
            const SizedBox(width: 16),
            Container(
              width: side,
              height: side,
              decoration: BoxDecoration(
                color: NotetiThemeData.of(context).board.background,
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: CustomPaint(
                key: const Key('graph-preview'),
                painter: _PreviewPainter(
                  preview,
                  NotetiThemeData.of(context).board,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _valid ? _submit : null,
          child: Text(widget.editing ? 'Cập nhật' : 'Chèn vào trang'),
        ),
      ],
    );
  }

  Widget _check(String label, bool value, void Function(bool) set) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Checkbox(
            value: value,
            visualDensity: VisualDensity.compact,
            onChanged: (v) => setState(() => set(v ?? false)),
          ),
          GestureDetector(
            onTap: () => setState(() => set(!value)),
            child: Text(label),
          ),
          const SizedBox(width: 8),
        ],
      );
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.graph, this.palette);

  final FunctionGraph graph;
  final BoardPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    AlgebraRenderer.paint(
      canvas,
      graph.withFrame(0, 0, size.width, size.height),
      palette,
    );
  }

  @override
  bool shouldRepaint(_PreviewPainter old) => true;
}
