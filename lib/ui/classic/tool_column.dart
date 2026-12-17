// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../canvas/drawing_controller.dart';
import '../theme/noteti_theme.dart';
import '../tool_specs.dart';
import 'retro_box.dart';

/// Cột công cụ dọc bên trái: mỗi công cụ là một ô có viền, icon ở trên,
/// nhãn ngắn ở dưới. Công cụ đang chọn tô nền màu nhấn.
class ToolColumn extends StatelessWidget {
  const ToolColumn({super.key, required this.controller});

  static const double cellWidth = 64;
  static const double cellHeight = 48;

  /// Nhóm công cụ: vẽ · hình · điều hướng.
  static const List<List<DrawingTool>> _groups = <List<DrawingTool>>[
    [DrawingTool.pen, DrawingTool.eraser, DrawingTool.text],
    [
      DrawingTool.rectangle,
      DrawingTool.ellipse,
      DrawingTool.line,
      DrawingTool.arrow,
    ],
    [DrawingTool.select, DrawingTool.hand],
  ];

  final DrawingController controller;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    return Container(
      decoration: BoxDecoration(
        color: t.frame,
        border: Border(right: t.borderSide),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(6),
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var g = 0; g < _groups.length; g++) ...[
                if (g > 0) _GroupDivider(color: t.border),
                for (final tool in _groups[g])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: _cell(tool),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(DrawingTool tool) {
    final spec = ToolSpec.of(tool);
    return RetroButton(
      width: cellWidth,
      height: cellHeight,
      tooltip: spec.tooltip,
      selected: controller.tool == tool,
      onPressed: () => controller.tool = tool,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          spec.icon(size: 20),
          const SizedBox(height: 3),
          Text(
            spec.label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
          ),
        ],
      ),
    );
  }
}

class _GroupDivider extends StatelessWidget {
  const _GroupDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: ToolColumn.cellWidth - 16,
      height: 1,
      margin: const EdgeInsets.only(top: 2, bottom: 6),
      color: color.withValues(alpha: 0.45),
    );
  }
}
