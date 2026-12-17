// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../canvas/drawing_controller.dart';
import 'app_settings.dart';
import 'board_theme.dart';
import 'eraser_icon.dart';
import 'pen_options.dart';

/// Thanh công cụ nổi: công cụ · màu/độ dày · Undo/Redo · nền · Sáng/Tối.
class Toolbar extends StatelessWidget {
  const Toolbar({super.key, required this.controller, required this.settings});

  final DrawingController controller;
  final AppSettings settings;

  static const Map<BoardBackground, (IconData, String)> _backgrounds = {
    BoardBackground.plain: (Icons.check_box_outline_blank, 'Nền: trơn'),
    BoardBackground.dots: (Icons.grain, 'Nền: lưới chấm'),
    BoardBackground.squares: (Icons.grid_on, 'Nền: ô vuông'),
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[controller, settings]),
      builder: (context, _) {
        final c = controller;
        final (bgIcon, bgLabel) = _backgrounds[settings.background]!;

        Widget tool(DrawingTool t, Widget icon, String tooltip) => _ToolButton(
              icon: icon,
              tooltip: tooltip,
              selected: c.tool == t,
              onPressed: () => c.tool = t,
            );

        return Material(
          elevation: 3,
          color: scheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            // Màn hình hẹp → cuộn ngang thay vì tràn.
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  tool(DrawingTool.hand, const Icon(Icons.pan_tool_outlined),
                      'Kéo bảng (H, giữ Space)'),
                  tool(DrawingTool.pen, const Icon(Icons.edit), 'Bút (P)'),
                  tool(DrawingTool.eraser, const EraserIcon(),
                      'Tẩy theo nét (E)'),
                  const _Separator(),
                  tool(DrawingTool.rectangle, const Icon(Icons.crop_square),
                      'Hình chữ nhật (R) — Shift: hình vuông'),
                  tool(DrawingTool.ellipse, const Icon(Icons.circle_outlined),
                      'Hình tròn / elip (O) — Shift: hình tròn'),
                  tool(
                      DrawingTool.line,
                      Transform.rotate(
                        angle: -math.pi / 4,
                        child: const Icon(Icons.remove),
                      ),
                      'Đường thẳng (L) — Shift: bắt góc 45°'),
                  tool(DrawingTool.arrow, const Icon(Icons.north_east),
                      'Mũi tên (A) — Shift: bắt góc 45°'),
                  tool(DrawingTool.text, const Icon(Icons.title),
                      'Văn bản (T) — bấm để gõ, kéo để di chuyển'),
                  const _Separator(),
                  _ToolButton(
                    icon: const Icon(Icons.auto_fix_high),
                    tooltip: c.smartShape
                        ? 'Nắn nét: BẬT (S) — vẽ rồi giữ yên để nắn hình, '
                            'kẻ vạch dọc qua khung chữ nhật để tạo Array'
                        : 'Nắn nét: TẮT (S)',
                    selected: c.smartShape,
                    onPressed: () => c.smartShape = !c.smartShape,
                  ),
                  _ToolButton(
                    icon: const Icon(Icons.format_list_numbered),
                    tooltip: settings.showIndices
                        ? 'Ẩn chỉ số Array (I)'
                        : 'Hiện chỉ số Array (I)',
                    selected: settings.showIndices,
                    onPressed: settings.toggleIndices,
                  ),
                  const _Separator(),
                  PenOptions(
                    controller: c,
                    palette: BoardPalette.of(dark: settings.dark),
                  ),
                  const _Separator(),
                  IconButton(
                    tooltip: 'Hoàn tác (Ctrl+Z)',
                    icon: const Icon(Icons.undo),
                    onPressed: c.canUndo ? c.undo : null,
                  ),
                  IconButton(
                    tooltip: 'Làm lại (Ctrl+Y)',
                    icon: const Icon(Icons.redo),
                    onPressed: c.canRedo ? c.redo : null,
                  ),
                  const _Separator(),
                  IconButton(
                    tooltip: '$bgLabel (G)',
                    icon: Icon(bgIcon),
                    onPressed: settings.cycleBackground,
                  ),
                  IconButton(
                    tooltip: settings.dark ? 'Chế độ sáng' : 'Chế độ tối',
                    icon: Icon(
                        settings.dark ? Icons.light_mode : Icons.dark_mode),
                    onPressed: settings.toggleDark,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onPressed,
  });

  final Widget icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      icon: icon,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: selected ? scheme.secondaryContainer : null,
        foregroundColor: selected ? scheme.onSecondaryContainer : null,
      ),
    );
  }
}

class _Separator extends StatelessWidget {
  const _Separator();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: Theme.of(context).dividerColor,
    );
  }
}
