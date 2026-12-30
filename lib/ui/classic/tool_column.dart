// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../canvas/drawing_controller.dart';
import '../../storage/file_actions.dart';
import '../line_style_popover.dart';
import '../programming_panel.dart';
import '../stroke_icons.dart';
import '../theme/noteti_theme.dart';
import '../tool_specs.dart';
import 'retro_box.dart';

/// Cột công cụ dọc bên trái: mỗi công cụ là một ô liền nền, icon nét ở
/// trên, nhãn ngắn ở dưới. Công cụ đang chọn tô nền màu nhấn.
///
/// 3 nhóm: [Bút, Tẩy, Chữ, Lập trình] — [Đường, Toán] — [Chọn, Kéo].
/// - "Đường": menu nổi chọn kiểu (thẳng, nét đứt, mũi tên…); icon đổi
///   theo kiểu đang chọn.
/// - "Toán": bảng 2 nhánh Đại số (xác suất, đồ thị…) & Hình học (hình cơ
///   bản kéo vẽ trực tiếp, mẫu chi tiết).
class ToolColumn extends StatelessWidget {
  const ToolColumn({
    super.key,
    required this.controller,
    required this.files,
    required this.onMathLibrary,
  });

  static const double cellWidth = 64;
  static const double cellHeight = 48;

  final DrawingController controller;

  /// Mở bảng "Toán" (Đại số & Hình học).
  final VoidCallback onMathLibrary;

  /// Cho bảng Khối lập trình (chèn mô phỏng...).
  final FileActions files;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    Widget gap(Widget child) =>
        Padding(padding: const EdgeInsets.only(bottom: 4), child: child);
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
              // Vẽ & viết.
              gap(_cell(DrawingTool.pen)),
              gap(_cell(DrawingTool.eraser)),
              gap(_cell(DrawingTool.text)),
              gap(_ProgrammingCell(controller: controller, files: files)),
              _GroupDivider(color: t.border),
              // Đường & hình.
              gap(_LineCell(controller: controller)),
              gap(_ToolCell(
                spec: ToolSpec.of(DrawingTool.shape),
                selected: controller.tool == DrawingTool.shape,
                tooltip: controller.drawStamp != null &&
                        controller.tool == DrawingTool.shape
                    ? 'Toán (M) — đang vẽ: ${controller.drawStamp!.name}'
                    : ToolSpec.of(DrawingTool.shape).tooltip,
                onPressed: onMathLibrary,
              )),
              gap(_CharacterCell(files: files)),
              _GroupDivider(color: t.border),
              // Điều hướng.
              gap(_cell(DrawingTool.select)),
              gap(_cell(DrawingTool.hand)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(DrawingTool tool) => _ToolCell(
        spec: ToolSpec.of(tool),
        selected: controller.tool == tool,
        onPressed: () => controller.tool = tool,
      );
}

/// Ô công cụ: icon trên, nhãn dưới; [corner] = tam giác nhỏ góc dưới-phải
/// (nút có menu).
class _ToolCell extends StatelessWidget {
  const _ToolCell({
    required this.spec,
    required this.selected,
    required this.onPressed,
    this.icon,
    this.tooltip,
    this.corner = false,
  });

  final ToolSpec spec;
  final bool selected;
  final VoidCallback onPressed;
  final Widget? icon;
  final String? tooltip;
  final bool corner;

  @override
  Widget build(BuildContext context) {
    final glyph = StrokeIcon.glyphOf(spec.tool);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon ?? (glyph != null ? StrokeIcon(glyph) : spec.icon(size: 20)),
        const SizedBox(height: 3),
        Text(
          spec.label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.fade,
        ),
      ],
    );
    return RetroButton(
      width: ToolColumn.cellWidth,
      height: ToolColumn.cellHeight,
      tooltip: tooltip ?? spec.tooltip,
      selected: selected,
      onPressed: onPressed,
      child: corner
          ? SizedBox(
              width: ToolColumn.cellWidth,
              height: ToolColumn.cellHeight,
              child: Stack(
                children: [
                  Center(child: content),
                  const Positioned(
                      right: 4, bottom: 4, child: CornerTriangle()),
                ],
              ),
            )
          : content,
    );
  }
}

/// Ô "Đường": bấm → chọn công cụ Đường + mở menu kiểu nét bên phải. Icon
/// theo kiểu đang chọn; vẽ liên tiếp không cần mở lại menu.
class _LineCell extends StatelessWidget {
  const _LineCell({required this.controller});

  final DrawingController controller;

  @override
  Widget build(BuildContext context) {
    final style = controller.lineStyle;
    final spec = ToolSpec.of(DrawingTool.line);
    return _ToolCell(
      spec: spec,
      icon: spec.icon(size: 20, lineStyle: style),
      corner: true,
      tooltip: 'Đường — ${style.label} (L) · bấm để đổi kiểu: thẳng, nét '
          'đứt, mũi tên (A)… · Shift: bắt góc 15°',
      selected: controller.tool == DrawingTool.line,
      onPressed: () {
        controller.tool = DrawingTool.line;
        openLineStylePopover(context, controller);
      },
    );
  }
}

/// Ô "Lập trình": bấm → bảng Khối lập trình nổi bên phải. Sáng lên khi đang
/// dùng công cụ Code.
class _ProgrammingCell extends StatelessWidget {
  const _ProgrammingCell({required this.controller, required this.files});

  final DrawingController controller;
  final FileActions files;

  @override
  Widget build(BuildContext context) {
    return RetroButton(
      width: ToolColumn.cellWidth,
      height: ToolColumn.cellHeight,
      tooltip: 'Lập trình — khối code (K), mô phỏng cấu trúc dữ liệu (D)…',
      selected: controller.tool == DrawingTool.code,
      onPressed: () => openProgrammingPanel(
        context,
        controller: controller,
        files: files,
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StrokeIcon(StrokeGlyph.terminal),
          SizedBox(height: 3),
          Text('Lập trình',
              maxLines: 1, softWrap: false, overflow: TextOverflow.fade),
        ],
      ),
    );
  }
}

/// Ô "Nhân vật": mở / đóng bảng Nhân vật (không modal) cạnh phải bảng.
class _CharacterCell extends StatelessWidget {
  const _CharacterCell({required this.files});

  final FileActions files;

  @override
  Widget build(BuildContext context) {
    final studio = files.characterStudio;
    return ListenableBuilder(
      listenable: studio,
      builder: (context, _) => RetroButton(
        width: ToolColumn.cellWidth,
        height: ToolColumn.cellHeight,
        tooltip: 'Nhân vật (C) — chibi Nò / Tí: kéo thả vào trang, bong '
            'bóng thoại, trang trí góc bảng',
        selected: studio.isOpen,
        onPressed: studio.toggle,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StrokeIcon(StrokeGlyph.character),
            SizedBox(height: 3),
            Text('Nhân vật',
                maxLines: 1, softWrap: false, overflow: TextOverflow.fade),
          ],
        ),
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
      color: color,
    );
  }
}
