// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../algebra/algebra_catalog.dart';
import '../../canvas/drawing_controller.dart';
import '../../canvas/algebra_renderer.dart';
import '../../models/algebra/algebra_element.dart';
import '../../models/algebra/contingency_table.dart';
import '../../models/algebra/dice_grid.dart';
import '../../models/algebra/formula_card.dart';
import '../../models/algebra/function_graph.dart';
import '../../models/algebra/number_line.dart';
import '../../models/algebra/prob_tree.dart';
import '../../models/algebra/slot_box.dart';
import '../../models/algebra/urn_model.dart';
import '../../models/algebra/variation_table.dart';
import '../../models/algebra/venn.dart';
import '../../storage/file_actions.dart';
import '../board_theme.dart';
import '../theme/noteti_theme.dart';
import 'combinatorics_calculator.dart';
import 'graph_dialog.dart';
import 'solver_dialog.dart';

/// Đối tượng mới (đặt ở gốc tọa độ) của công cụ [id]; null nếu công cụ là
/// hộp thoại (máy tính…).
AlgebraElement? newAlgebraElement(String id) {
  if (id.startsWith('card-')) return FormulaCard.create(id.substring(5));
  return switch (id) {
    'prob-tree' => ProbTree.create(),
    'contingency' => ContingencyTable.create(),
    'venn' => VennDiagram.create(),
    'slot-box' => SlotBox.create(),
    'urn' => UrnModel.create(),
    'dice' => DiceGrid.create(),
    'graph' => FunctionGraph.create(),
    'variation-live' => VariationTable.create(),
    'sign-live' => VariationTable.create(rows: 2),
    'number-line-live' => NumberLineElement.create(),
    _ => null,
  };
}

/// Thực hiện công cụ Đại số [def] chọn trong bảng "Toán": chèn đối tượng
/// tương tác / thẻ công thức vào trang, hoặc mở máy tính / hộp thoại.
Future<void> runAlgebraTool(
    BuildContext context, FileActions files, AlgebraToolDef def) async {
  if (def.id == 'graph') {
    // Đồ thị: nhập hàm trước (xem trước trực tiếp) rồi mới chèn.
    final g = await showGraphDialog(context, FunctionGraph.create());
    if (g != null) files.insertAlgebra(g);
    return;
  }
  final e = newAlgebraElement(def.id);
  if (e != null) {
    files.insertAlgebra(e);
    return;
  }
  switch (def.id) {
    case 'calc-combinatorics':
      final text = await showCombinatoricsCalculator(context);
      if (text != null) files.insertPlainText(text);
    case 'solver':
      final text = await showSolverDialog(context);
      if (text != null) files.insertPlainText(text);
  }
}

/// Bấm đúp đối tượng Đại số [index] mà không trúng ô sửa (hoặc nút [Sửa…]
/// trên thanh nổi): đồ thị → hộp thoại sửa hàm số.
Future<void> editAlgebraElement(
    BuildContext context, DrawingController c, int index) async {
  if (index < 0 || index >= c.elements.length) return;
  final e = c.elements[index];
  if (e is! FunctionGraph) return;
  final next = await showGraphDialog(context, e, editing: true);
  if (next == null) return;
  // Trong lúc mở hộp thoại đối tượng đã bị đổi / bỏ chọn → bỏ.
  if (c.selectedIndex != index || !identical(c.elements[index], e)) return;
  c.updateSelectedAlgebra((_) => next);
}

/// Ảnh thu nhỏ của công cụ trong bảng chọn: vẽ thật đối tượng mặc định;
/// công cụ dạng hộp thoại → biểu tượng.
Widget algebraPreview(BuildContext context, AlgebraToolDef def) {
  final scheme = Theme.of(context).colorScheme;
  final e = newAlgebraElement(def.id);
  if (e == null) {
    return Center(
      child: Icon(
        switch (def.section) {
          AlgebraSection.interactive => Icons.touch_app_outlined,
          AlgebraSection.cards => Icons.style_outlined,
          AlgebraSection.tools => Icons.calculate_outlined,
          AlgebraSection.templates => Icons.grid_on,
        },
        size: 40,
        color: scheme.primary,
      ),
    );
  }
  return CustomPaint(
    size: Size.infinite,
    painter: _AlgebraThumbPainter(
      e.withColor(scheme.onSurface.value),
      NotetiThemeData.of(context).board,
    ),
  );
}

class _AlgebraThumbPainter extends CustomPainter {
  _AlgebraThumbPainter(this.element, this.palette);

  final AlgebraElement element;
  final BoardPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final e = element;
    final s = math.min(size.width / e.width, size.height / e.height);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate((size.width - e.width * s) / 2 - e.x * s,
          (size.height - e.height * s) / 2 - e.y * s)
      ..scale(s);
    AlgebraRenderer.paint(canvas, e, palette);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AlgebraThumbPainter old) =>
      old.element.title != element.title ||
      old.element.color != element.color ||
      old.palette != palette;
}
