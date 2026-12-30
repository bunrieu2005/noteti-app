// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../canvas/drawing_controller.dart';
import '../storage/file_actions.dart';
import '../storage/png_exporter.dart';
import 'app_settings.dart';
import 'line_style_popover.dart';
import 'pen_options.dart';
import 'programming_panel.dart';
import 'stroke_icons.dart';
import 'math_picker.dart';
import 'theme/noteti_theme.dart';
import 'theme/themes.dart';
import 'tool_specs.dart';

/// Thanh công cụ nổi (bố cục Floating):
/// công cụ · màu/độ dày · Undo/Redo · nền · Theme.
class Toolbar extends StatelessWidget {
  const Toolbar({
    super.key,
    required this.controller,
    required this.settings,
    required this.files,
  });

  final DrawingController controller;
  final AppSettings settings;
  final FileActions files;

  static const Map<BoardBackground, (IconData, String)> backgrounds = {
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
        final theme = settings.theme;
        final (bgIcon, bgLabel) = backgrounds[settings.background]!;

        Widget tool(DrawingTool t) {
          final spec = ToolSpec.of(t);
          return _ToolButton(
            icon: spec.icon(),
            tooltip: spec.tooltip,
            selected: c.tool == t,
            onPressed: () => c.tool = t,
          );
        }

        return Material(
          elevation: 3,
          color: scheme.surface,
          borderRadius: theme.borderRadius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            // Màn hình hẹp → cuộn ngang thay vì tràn.
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _FileMenu(files: files),
                  const _Separator(),
                  // Vẽ & viết.
                  tool(DrawingTool.pen),
                  tool(DrawingTool.eraser),
                  tool(DrawingTool.text),
                  // Khối lập trình: Code + Mô phỏng + … (bảng nổi bên dưới).
                  Builder(
                    builder: (context) => _ToolButton(
                      icon: const Icon(Icons.terminal),
                      tooltip: 'Lập trình — khối code (K), mô phỏng cấu trúc '
                          'dữ liệu (D)…',
                      selected: c.tool == DrawingTool.code,
                      onPressed: () => openProgrammingPanel(
                        context,
                        controller: c,
                        files: files,
                      ),
                    ),
                  ),
                  const _Separator(),
                  // Đường (menu kiểu nét) & Hình học.
                  Builder(
                    builder: (context) => _ToolButton(
                      icon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ToolSpec.of(DrawingTool.line)
                              .icon(lineStyle: c.lineStyle),
                          const Positioned(
                              right: -4, bottom: -4, child: CornerTriangle()),
                        ],
                      ),
                      tooltip: 'Đường — ${c.lineStyle.label} (L) · bấm để '
                          'đổi kiểu · Shift: bắt góc 15°',
                      selected: c.tool == DrawingTool.line,
                      onPressed: () {
                        c.tool = DrawingTool.line;
                        openLineStylePopover(context, c);
                      },
                    ),
                  ),
                  _ToolButton(
                    icon: ToolSpec.of(DrawingTool.shape).icon(),
                    tooltip: ToolSpec.of(DrawingTool.shape).tooltip,
                    selected: c.tool == DrawingTool.shape,
                    onPressed: () => openMathLibrary(context, files),
                  ),
                  ListenableBuilder(
                    listenable: files.characterStudio,
                    builder: (context, _) => _ToolButton(
                      icon: const StrokeIcon(StrokeGlyph.character, size: 22),
                      tooltip: 'Nhân vật (C) — chibi Nò / Tí: kéo thả vào '
                          'trang, bong bóng thoại, trang trí góc bảng',
                      selected: files.characterStudio.isOpen,
                      onPressed: files.characterStudio.toggle,
                    ),
                  ),
                  const _Separator(),
                  // Điều hướng.
                  tool(DrawingTool.select),
                  tool(DrawingTool.hand),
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
                  PenOptions(controller: c, theme: theme),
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
                  _ThemePicker(settings: settings),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

enum _FileCommand {
  newBoard,
  open,
  save,
  saveAs,
  insertImage,
  addPage,
  deletePage,
  exportPage,
  exportContent,
}

/// Menu File: tên file đang mở ở đầu, rồi các lệnh kèm phím tắt.
class _FileMenu extends StatelessWidget {
  const _FileMenu({required this.files});

  final FileActions files;

  static const List<(_FileCommand, IconData, String, String)> _items = [
    (_FileCommand.newBoard, Icons.note_add_outlined, 'Bảng mới', 'Ctrl+N'),
    (_FileCommand.open, Icons.folder_open_outlined, 'Mở…', 'Ctrl+O'),
    (_FileCommand.save, Icons.save_outlined, 'Lưu', 'Ctrl+S'),
    (_FileCommand.saveAs, Icons.save_as_outlined, 'Lưu thành…', 'Ctrl+Shift+S'),
    (
      _FileCommand.insertImage,
      Icons.add_photo_alternate_outlined,
      'Chèn ảnh…',
      ''
    ),
    (_FileCommand.addPage, Icons.add, 'Thêm trang', ''),
    (_FileCommand.deletePage, Icons.delete_outline, 'Xóa trang hiện tại', ''),
    (
      _FileCommand.exportPage,
      Icons.image_outlined,
      'Xuất PNG — trang hiện tại',
      'Ctrl+Shift+E'
    ),
    (
      _FileCommand.exportContent,
      Icons.crop_free,
      'Xuất PNG — vùng có nét của trang',
      ''
    ),
  ];

  void _run(_FileCommand c) {
    switch (c) {
      case _FileCommand.newBoard:
        files.newBoard();
      case _FileCommand.open:
        files.open();
      case _FileCommand.save:
        files.save();
      case _FileCommand.saveAs:
        files.saveAs();
      case _FileCommand.insertImage:
        files.insertImageFile();
      case _FileCommand.addPage:
        files.controller.addPage();
      case _FileCommand.deletePage:
        files.deleteActivePage();
      case _FileCommand.exportPage:
        files.exportPng(ExportArea.page);
      case _FileCommand.exportContent:
        files.exportPng(ExportArea.content);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall;
    return PopupMenuButton<_FileCommand>(
      tooltip: 'File',
      icon: const Icon(Icons.folder_outlined),
      onSelected: _run,
      itemBuilder: (context) => [
        PopupMenuItem<_FileCommand>(
          enabled: false,
          height: 32,
          child: Text(files.title, style: muted),
        ),
        const PopupMenuDivider(),
        for (final (cmd, icon, label, keys) in _items)
          PopupMenuItem<_FileCommand>(
            value: cmd,
            enabled: cmd != _FileCommand.deletePage ||
                files.controller.pageCount >= 2,
            child: Row(
              children: [
                Icon(icon, size: 18),
                const SizedBox(width: 12),
                Expanded(child: Text(label)),
                const SizedBox(width: 16),
                Text(keys, style: muted),
              ],
            ),
          ),
      ],
    );
  }
}

/// Nút chọn theme: danh sách lấy từ [NotetiThemes.all].
class _ThemePicker extends StatelessWidget {
  const _ThemePicker({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<NotetiThemeData>(
      tooltip: 'Theme',
      icon: const Icon(Icons.palette_outlined),
      initialValue: settings.theme,
      onSelected: (t) => settings.theme = t,
      itemBuilder: (context) => [
        for (final t in NotetiThemes.all)
          CheckedPopupMenuItem<NotetiThemeData>(
            value: t,
            checked: identical(t, settings.theme),
            child: Text(t.name),
          ),
      ],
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
