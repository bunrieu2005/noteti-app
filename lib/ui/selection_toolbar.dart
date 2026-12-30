// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../canvas/drawing_controller.dart';
import '../canvas/element_renderer.dart';
import '../canvas/sim_renderer.dart';
import '../character/corner_character.dart';
import '../geometry/math_stamps/catalog.dart';
import '../models/algebra/algebra_element.dart';
import '../models/algebra/contingency_table.dart';
import '../models/algebra/dice_grid.dart';
import '../models/algebra/function_graph.dart';
import '../models/algebra/number_line.dart';
import '../models/algebra/prob_tree.dart';
import '../models/algebra/slot_box.dart';
import '../models/algebra/urn_model.dart';
import '../models/algebra/variation_table.dart';
import '../models/algebra/venn.dart';
import '../models/code_block.dart';
import '../models/element.dart';
import '../models/array_element.dart';
import '../models/character_element.dart';
import '../models/math_stamp.dart';
import '../models/sim/sim_array.dart';
import '../models/sim/sim_element.dart';
import '../models/sim/sim_graph.dart';
import '../models/sim/sim_linked_list.dart';
import '../models/sim/sim_matrix.dart';
import '../models/sim/sim_stack_queue.dart';
import '../models/sim/sim_var.dart';
import '../models/text_node.dart';
import '../storage/file_actions.dart';
import 'classic/retro_box.dart';
import 'theme/noteti_theme.dart';

part 'algebra_toolbar.dart';
part 'character_toolbar.dart';
part 'sim_toolbar.dart';

/// Thanh nổi ngay trên (hoặc dưới, nếu sát mép trên) chữ / ảnh đang chọn.
///
/// - Chữ: [−] [cỡ] [+] | [Thường] [Viết tay] [Mono] | [→ Code] | [Xóa]
/// - Code: [−] [cỡ] [+] | [C] [C++] [Python] | [Copy] | [→ Chữ] | [Xóa]
/// - Ảnh: [−] [+] | [Đổi ảnh] | [Xoay 90°] | [Tỉ lệ gốc] | [Xóa]
/// - Mẫu hình học: [−] [+] [Tỉ lệ] | [Nét đứt] [Nhãn] [Đường phụ] | [Xóa]
///   (Nhãn / Đường phụ chỉ hiện khi hình có lớp đó.)
/// - Mô phỏng: xem sim_toolbar.dart; Đại số: xem algebra_toolbar.dart;
///   Nhân vật: xem character_toolbar.dart.
///
/// Ẩn khi đang kéo, đang gõ chữ, ở Tổng quan hoặc khi đối tượng đã cuộn
/// khuất. Chỉ phần thanh nhận chuột; vùng còn lại để canvas xử lý.
class SelectionToolbar extends StatelessWidget {
  const SelectionToolbar({
    super.key,
    required this.controller,
    required this.files,
  });

  final DrawingController controller;
  final FileActions files;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[c, c.camera, c.revision]),
      builder: (context, _) {
        final e = c.selectedElement;
        if (e == null || c.overview || c.isEditingText || c.dragging) {
          return const SizedBox.shrink();
        }
        final cam = c.camera;
        final frame = cam.toScreenRect(DrawingController.frameOf(e)
            .shift(c.layout.origin(c.activePageIndex)));
        if (!frame.overlaps(Offset.zero & cam.viewport)) {
          return const SizedBox.shrink();
        }
        return CustomSingleChildLayout(
          delegate: _ToolbarLayout(frame.inflate(6)),
          child: _Bar(children: _buttons(context, e)),
        );
      },
    );
  }

  List<Widget> _buttons(BuildContext context, CanvasElement e) {
    final c = controller;
    final index = c.selectedIndex!;
    final delete = _Button(
      icon: Icons.delete_outline,
      tooltip: 'Xóa (Delete)',
      onPressed: c.deleteSelected,
    );
    if (e is SimElement) return _simButtons(context, c, e, delete);
    if (e is CharacterElement) {
      return _characterButtons(context, c, files, e, delete);
    }
    if (e is AlgebraElement) return _algebraButtons(context, c, e, delete);
    if (e is ArrayElement) {
      return [
        _Action(
          icon: Icons.auto_awesome,
          label: 'Nâng cấp thành Mảng mô phỏng',
          tooltip: 'Đổi Array vẽ tay thành mảng tương tác: chỉ số, tô màu '
              'ô, con trỏ i / j / mid…',
          onPressed: c.upgradeSelectedArray,
        ),
        const _Divider(),
        delete,
      ];
    }
    if (e is TextElement) {
      return [
        _Button(
          icon: Icons.remove,
          tooltip: 'Nhỏ chữ',
          onPressed: e.fontSize > TextElement.minFontSize
              ? () => c.stepSelectedFontSize(-1)
              : null,
        ),
        SizedBox(
          width: 30,
          child: Text(
            e.fontSize.round().toString(),
            textAlign: TextAlign.center,
          ),
        ),
        _Button(
          icon: Icons.add,
          tooltip: 'To chữ',
          onPressed: e.fontSize < TextElement.maxFontSize
              ? () => c.stepSelectedFontSize(1)
              : null,
        ),
        const _Divider(),
        TextFontButtons(controller: c),
        const _Divider(),
        _Action(
          icon: Icons.code,
          label: 'Chuyển thành Code',
          tooltip: 'Đổi khối chữ này thành khối code (tự nhận C / C++ / '
              'Python)',
          onPressed: c.convertSelectedTextToCode,
        ),
        const _Divider(),
        delete,
      ];
    }
    if (e is CodeBlockElement) {
      return [
        _Button(
          icon: Icons.remove,
          tooltip: 'Nhỏ chữ',
          onPressed: e.fontSize > CodeBlockElement.minFontSize
              ? () => c.stepSelectedFontSize(-1)
              : null,
        ),
        SizedBox(
          width: 30,
          child: Text(
            e.fontSize.round().toString(),
            textAlign: TextAlign.center,
          ),
        ),
        _Button(
          icon: Icons.add,
          tooltip: 'To chữ',
          onPressed: e.fontSize < CodeBlockElement.maxFontSize
              ? () => c.stepSelectedFontSize(1)
              : null,
        ),
        const _Divider(),
        for (final lang in CodeLanguage.values)
          _Choice(
            label: lang.label,
            tooltip: 'Tô màu cú pháp ${lang.label}',
            selected: e.language == lang,
            onPressed: () => c.setSelectedCodeLanguage(lang),
          ),
        const _Divider(),
        _Action(
          icon: Icons.copy,
          label: 'Copy',
          tooltip: 'Chép code vào clipboard',
          onPressed: c.copySelectedCode,
        ),
        _Action(
          icon: Icons.title,
          label: 'Chuyển về Chữ thường',
          tooltip: 'Đổi khối code này thành khối chữ thường',
          onPressed: c.convertSelectedCodeToText,
        ),
        const _Divider(),
        delete,
      ];
    }
    if (e is MathStampElement) {
      final def = StampCatalog.byId(e.stampId);
      final name = def?.name ?? 'Mẫu hình';
      final fig = def?.figure;
      final labels = fig?.hasLabels ?? true;
      final construction = fig?.hasConstruction ?? true;
      return [
        _Button(
          icon: Icons.remove,
          tooltip: 'Thu nhỏ hình',
          onPressed: () =>
              c.scaleSelectedImage(1 / DrawingController.imageScaleStep),
        ),
        _Button(
          icon: Icons.add,
          tooltip: 'Phóng to hình',
          onPressed: () =>
              c.scaleSelectedImage(DrawingController.imageScaleStep),
        ),
        _Button(
          icon: Icons.aspect_ratio,
          tooltip: 'Đặt lại tỉ lệ chuẩn (khi đã kéo rộng / kéo dài lệch)',
          onPressed:
              c.selectedStampDistorted ? c.resetSelectedStampAspect : null,
        ),
        const _Divider(),
        _Toggle(
          label: 'Nét đứt',
          tooltip: '$name\nĐổi nét liền ↔ nét đứt (cạnh khuất)',
          value: e.dashed,
          onPressed: c.toggleSelectedStampDashed,
        ),
        if (labels)
          _Toggle(
            label: 'Nhãn',
            tooltip: 'Hiện / ẩn tên đỉnh, độ dài và chữ (A, B, S, O, h, r…)',
            value: e.showLabels,
            onPressed: c.toggleSelectedStampLabels,
          ),
        if (construction)
          _Toggle(
            label: 'Đường phụ',
            tooltip: 'Hiện / ẩn đường cao, đường chéo, ký hiệu góc vuông, '
                'bán kính, vạch bằng nhau, lưới',
            value: e.showConstruction,
            onPressed: c.toggleSelectedStampConstruction,
          ),
        const _Divider(),
        delete,
      ];
    }
    return [
      _Button(
        icon: Icons.remove,
        tooltip: 'Thu nhỏ ảnh',
        onPressed: () =>
            c.scaleSelectedImage(1 / DrawingController.imageScaleStep),
      ),
      _Button(
        icon: Icons.add,
        tooltip: 'Phóng to ảnh',
        onPressed: () => c.scaleSelectedImage(DrawingController.imageScaleStep),
      ),
      const _Divider(),
      _Button(
        icon: Icons.swap_horiz,
        tooltip: 'Đổi ảnh… (bấm đúp ảnh)',
        onPressed: () => files.replaceImage(index),
      ),
      _Button(
        icon: Icons.rotate_90_degrees_cw,
        tooltip: 'Xoay 90°',
        onPressed: c.rotateSelectedImage,
      ),
      _Button(
        icon: Icons.aspect_ratio,
        tooltip: 'Đặt lại cỡ gốc',
        onPressed: c.resetSelectedImageSize,
      ),
      const _Divider(),
      delete,
    ];
  }
}

/// 3 nút kiểu chữ [Thường] [Viết tay] [Mono], mỗi nhãn hiển thị bằng chính
/// kiểu chữ đó. Áp cho chữ đang chọn / đang gõ, và cho chữ mới.
///
/// Nằm trong [TextFieldTapRegion]: bấm nút khi đang gõ không làm ô nhập
/// mất focus (không bị xác nhận giữa chừng).
class TextFontButtons extends StatelessWidget {
  const TextFontButtons({super.key, required this.controller});

  final DrawingController controller;

  static const Map<TextFont, (String, String)> labels = {
    TextFont.sans: ('Thường', 'Chữ thường (Be Vietnam Pro)'),
    TextFont.hand: ('Viết tay', 'Chữ viết tay (Patrick Hand)'),
    TextFont.mono: ('Mono', 'Chữ đều nét (monospace)'),
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final activeSide = NotetiThemeData.of(context).activeSide;
    final current = controller.textFont;
    return TextFieldTapRegion(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final MapEntry(key: font, value: (label, tooltip))
              in labels.entries)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Tooltip(
                message: tooltip,
                child: TextButton(
                  onPressed: () => controller.textFont = font,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    visualDensity: VisualDensity.compact,
                    side: font == current ? activeSide : null,
                    backgroundColor:
                        font == current ? scheme.secondaryContainer : null,
                    foregroundColor: font == current
                        ? scheme.onSecondaryContainer
                        : scheme.onSurface,
                  ),
                  child: Text(label, style: _fontStyle(font)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static TextStyle _fontStyle(TextFont font) {
    final (family, fallback) = ElementRenderer.fontFamilyOf(font);
    return TextStyle(
        fontFamily: family, fontFamilyFallback: fallback, fontSize: 14);
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return PopupSurface(
      elevation: 4,
      radius: 8,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        // Cửa sổ hẹp hơn thanh → cuộn ngang thay vì tràn.
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 18),
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      padding: EdgeInsets.zero,
    );
  }
}

/// Nút lệnh có icon + chữ.
class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Tooltip(
        message: tooltip,
        child: TextButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 16),
          label: Text(label),
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 32),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            visualDensity: VisualDensity.compact,
            foregroundColor: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

/// Một lựa chọn trong nhóm (đang chọn → nền màu nhấn).
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.tooltip,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final String tooltip;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Tooltip(
        message: tooltip,
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 32),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            visualDensity: VisualDensity.compact,
            side: selected ? NotetiThemeData.of(context).activeSide : null,
            backgroundColor: selected ? scheme.secondaryContainer : null,
            foregroundColor:
                selected ? scheme.onSecondaryContainer : scheme.onSurface,
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

/// Công tắc chữ: đang bật → nền màu nhấn + dấu ✓.
class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.label,
    required this.tooltip,
    required this.value,
    required this.onPressed,
  });

  final String label;
  final String tooltip;
  final bool value;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Tooltip(
        message: tooltip,
        child: TextButton.icon(
          onPressed: onPressed,
          icon: Icon(value ? Icons.check_box : Icons.check_box_outline_blank,
              size: 16),
          label: Text(label),
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 32),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            visualDensity: VisualDensity.compact,
            side: value ? NotetiThemeData.of(context).activeSide : null,
            backgroundColor: value ? scheme.secondaryContainer : null,
            foregroundColor:
                value ? scheme.onSecondaryContainer : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 20,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: Theme.of(context).dividerColor,
    );
  }
}

/// Đặt thanh ở giữa phía trên [target]; không đủ chỗ thì xuống dưới; luôn
/// nằm trong khung nhìn.
class _ToolbarLayout extends SingleChildLayoutDelegate {
  _ToolbarLayout(this.target);

  static const double _gap = 6;
  static const double _edge = 4;

  final Rect target;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    var top = target.top - _gap - childSize.height;
    if (top < _edge) top = target.bottom + _gap;
    final maxTop = size.height - childSize.height - _edge;
    if (top > maxTop) top = maxTop; // khung cao hơn khung nhìn
    final left = (target.center.dx - childSize.width / 2).clamp(_edge,
        (size.width - childSize.width - _edge).clamp(_edge, double.infinity));
    return Offset(
        left.toDouble(), top.clamp(_edge, double.infinity).toDouble());
  }

  @override
  bool shouldRelayout(_ToolbarLayout oldDelegate) =>
      oldDelegate.target != target;
}
