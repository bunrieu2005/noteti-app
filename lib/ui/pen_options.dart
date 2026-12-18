// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../canvas/drawing_controller.dart';
import 'selection_toolbar.dart';
import 'theme/noteti_theme.dart';

/// Màu của theme + thanh trượt độ dày nét (cũng là cỡ chữ cho chữ mới);
/// công cụ Chữ có thêm 3 nút kiểu chữ.
class PenOptions extends StatelessWidget {
  const PenOptions({
    super.key,
    required this.controller,
    required this.theme,
  });

  final DrawingController controller;
  final NotetiThemeData theme;

  @override
  Widget build(BuildContext context) {
    final usesColor = controller.tool != DrawingTool.hand &&
        controller.tool != DrawingTool.eraser;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final argb in theme.swatches)
          _ColorDot(
            color: theme.board.ink(argb),
            selected: usesColor && controller.color == argb,
            onTap: () => controller.color = argb,
          ),
        const SizedBox(width: 4),
        SizedBox(
          width: 110,
          child: Slider(
            value: controller.width,
            min: DrawingController.minWidth,
            max: DrawingController.maxWidth,
            onChanged: (v) => controller.width = v,
          ),
        ),
        SizedBox(
          width: 24,
          child: Text(
            controller.width.round().toString(),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
        if (controller.tool == DrawingTool.text ||
            (controller.isEditingText && !controller.isEditingCode)) ...[
          const SizedBox(width: 6),
          TextFontButtons(controller: controller),
        ],
      ],
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ring = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? ring : const Color(0x00000000),
              width: 2,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}
