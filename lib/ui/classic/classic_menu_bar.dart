// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../canvas/camera.dart';
import '../../canvas/drawing_controller.dart';
import '../../character/character_presets.dart';
import '../../character/corner_character.dart';
import '../../storage/file_actions.dart';
import '../../storage/png_exporter.dart';
import '../app_settings.dart';
import '../sim_picker.dart';
import '../stroke_icons.dart';
import '../math_picker.dart';
import '../theme/noteti_theme.dart';
import '../theme/themes.dart';
import '../zoom_indicator.dart';
import 'retro_box.dart';

/// Menu bar: File (mới/mở/lưu/xuất PNG) · Edit · View · Theme, bên phải là
/// Undo/Redo, Nắn nét và mức zoom.
///
/// [onAction] được gọi sau mỗi lệnh menu để trả focus về bảng (menu lấy
/// focus khi mở).
class ClassicMenuBar extends StatelessWidget {
  const ClassicMenuBar({
    super.key,
    required this.controller,
    required this.settings,
    required this.files,
    required this.onAction,
  });

  final DrawingController controller;
  final AppSettings settings;
  final FileActions files;
  final VoidCallback onAction;

  static const Map<BoardBackground, String> _backgroundNames = {
    BoardBackground.plain: 'Nền trơn',
    BoardBackground.dots: 'Lưới chấm',
    BoardBackground.squares: 'Ô vuông',
  };

  VoidCallback _run(VoidCallback action) => () {
        action();
        onAction();
      };

  static Widget _check(bool on) => Icon(on ? Icons.check : null, size: 16);

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final cam = c.camera;
    // Hàng trên cùng (sát thanh tiêu đề của cửa sổ) → không kẻ viền trên.
    return RetroBar(
      topBorder: false,
      child: ListenableBuilder(
        listenable: Listenable.merge(<Listenable>[controller, settings]),
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 640;
            return Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: MenuBar(
                      children: [
                        SubmenuButton(
                          menuChildren: [
                            MenuItemButton(
                              leadingIcon:
                                  const Icon(Icons.note_add_outlined, size: 16),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.keyN,
                                  control: true),
                              onPressed: _run(files.newBoard),
                              child: const Text('Bảng mới'),
                            ),
                            MenuItemButton(
                              leadingIcon: const Icon(
                                  Icons.folder_open_outlined,
                                  size: 16),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.keyO,
                                  control: true),
                              onPressed: _run(files.open),
                              child: const Text('Mở…'),
                            ),
                            const Divider(height: 6),
                            MenuItemButton(
                              leadingIcon:
                                  const Icon(Icons.save_outlined, size: 16),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.keyS,
                                  control: true),
                              onPressed: _run(files.save),
                              child: const Text('Lưu'),
                            ),
                            MenuItemButton(
                              leadingIcon: _check(false),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.keyS,
                                  control: true,
                                  shift: true),
                              onPressed: _run(files.saveAs),
                              child: const Text('Lưu thành…'),
                            ),
                            const Divider(height: 6),
                            MenuItemButton(
                              leadingIcon: const Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 16),
                              onPressed: _run(files.insertImageFile),
                              child: const Text('Chèn ảnh…'),
                            ),
                            MenuItemButton(
                              leadingIcon: const Icon(
                                  Icons.content_paste_outlined,
                                  size: 16),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.keyV,
                                  control: true),
                              onPressed: _run(files.paste),
                              child: const Text('Dán'),
                            ),
                            MenuItemButton(
                              leadingIcon:
                                  const Icon(Icons.category_outlined, size: 16),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.keyM),
                              onPressed: () async {
                                await openMathLibrary(context, files);
                                onAction();
                              },
                              child: const Text('Toán: Đại số & Hình học…'),
                            ),
                            SubmenuButton(
                              leadingIcon:
                                  const Icon(Icons.data_array, size: 16),
                              menuChildren: [
                                for (final kind in SimKind.values)
                                  MenuItemButton(
                                    leadingIcon: Icon(kind.icon, size: 16),
                                    shortcut: kind == SimKind.array
                                        ? const SingleActivator(
                                            LogicalKeyboardKey.keyD)
                                        : null,
                                    onPressed: () async {
                                      await openSimPicker(context, files,
                                          kind: kind);
                                      onAction();
                                    },
                                    child: Text('${kind.label}…'),
                                  ),
                              ],
                              child: const Text('Mô phỏng cấu trúc dữ liệu'),
                            ),
                            MenuItemButton(
                              leadingIcon: const StrokeIcon(
                                  StrokeGlyph.character,
                                  size: 16),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.keyC),
                              onPressed: _run(files.characterStudio.openNew),
                              child: const Text('Nhân vật…'),
                            ),
                            const Divider(height: 6),
                            MenuItemButton(
                              leadingIcon:
                                  const Icon(Icons.note_add_outlined, size: 16),
                              onPressed: _run(c.addPage),
                              child: const Text('Thêm trang'),
                            ),
                            MenuItemButton(
                              leadingIcon:
                                  const Icon(Icons.delete_outline, size: 16),
                              onPressed: c.pageCount >= 2
                                  ? _run(files.deleteActivePage)
                                  : null,
                              child: const Text('Xóa trang hiện tại'),
                            ),
                            const Divider(height: 6),
                            MenuItemButton(
                              leadingIcon:
                                  const Icon(Icons.image_outlined, size: 16),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.keyE,
                                  control: true,
                                  shift: true),
                              onPressed:
                                  _run(() => files.exportPng(ExportArea.page)),
                              child: const Text('Xuất PNG — trang hiện tại'),
                            ),
                            MenuItemButton(
                              leadingIcon: _check(false),
                              onPressed: _run(
                                  () => files.exportPng(ExportArea.content)),
                              child: const Text(
                                  'Xuất PNG — vùng có nét của trang'),
                            ),
                          ],
                          child: const Text('File'),
                        ),
                        SubmenuButton(
                          menuChildren: [
                            MenuItemButton(
                              leadingIcon: const Icon(Icons.undo, size: 16),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.keyZ,
                                  control: true),
                              onPressed: c.canUndo ? _run(c.undo) : null,
                              child: const Text('Hoàn tác'),
                            ),
                            MenuItemButton(
                              leadingIcon: const Icon(Icons.redo, size: 16),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.keyY,
                                  control: true),
                              onPressed: c.canRedo ? _run(c.redo) : null,
                              child: const Text('Làm lại'),
                            ),
                          ],
                          child: const Text('Edit'),
                        ),
                        SubmenuButton(
                          menuChildren: [
                            for (final b in BoardBackground.values)
                              MenuItemButton(
                                leadingIcon: _check(settings.background == b),
                                onPressed: _run(() => settings.background = b),
                                child: Text(_backgroundNames[b]!),
                              ),
                            const Divider(height: 6),
                            MenuItemButton(
                              leadingIcon: _check(c.smartShape),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.keyS),
                              onPressed:
                                  _run(() => c.smartShape = !c.smartShape),
                              child: const Text('Nắn nét (Smart Shape)'),
                            ),
                            MenuItemButton(
                              leadingIcon: _check(settings.showIndices),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.keyI),
                              onPressed: _run(settings.toggleIndices),
                              child: const Text('Hiện chỉ số Array'),
                            ),
                            MenuItemButton(
                              leadingIcon: _check(c.overview),
                              shortcut: c.overview
                                  ? const SingleActivator(
                                      LogicalKeyboardKey.escape)
                                  : null,
                              onPressed: _run(() => c.overview = !c.overview),
                              child: const Text('Tổng quan trang'),
                            ),
                            MenuItemButton(
                              leadingIcon:
                                  _check(settings.corner?.visible ?? false),
                              onPressed: _run(() {
                                final corner = settings.corner;
                                settings.corner = corner == null
                                    ? const CornerCharacter(
                                        spec: CharacterPresets.signature)
                                    : corner.copyWith(
                                        visible: !corner.visible,
                                        collapsed: false);
                              }),
                              child: const Text('Nhân vật ở góc bảng'),
                            ),
                            const Divider(height: 6),
                            MenuItemButton(
                              leadingIcon: const Icon(Icons.zoom_in, size: 16),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.equal,
                                  control: true),
                              onPressed: _run(() => cam.zoomAt(
                                  cam.viewportCenter, ZoomIndicator.step)),
                              child: const Text('Phóng to'),
                            ),
                            MenuItemButton(
                              leadingIcon: const Icon(Icons.zoom_out, size: 16),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.minus,
                                  control: true),
                              onPressed: _run(() => cam.zoomAt(
                                  cam.viewportCenter, 1 / ZoomIndicator.step)),
                              child: const Text('Thu nhỏ'),
                            ),
                            MenuItemButton(
                              leadingIcon: _check(false),
                              shortcut: const SingleActivator(
                                  LogicalKeyboardKey.digit0,
                                  control: true),
                              onPressed:
                                  _run(() => cam.resetZoom(cam.viewportCenter)),
                              child: const Text('Vừa trang'),
                            ),
                          ],
                          child: const Text('View'),
                        ),
                        SubmenuButton(
                          menuChildren: [
                            for (final theme in NotetiThemes.all)
                              MenuItemButton(
                                leadingIcon:
                                    _check(identical(theme, settings.theme)),
                                onPressed: _run(() => settings.theme = theme),
                                child: Text(theme.name),
                              ),
                          ],
                          child: const Text('Theme'),
                        ),
                      ],
                    ),
                  ),
                ),
                // Tên file đang mở (* = có thay đổi chưa lưu): chữ nhỏ, dịu.
                Expanded(
                  flex: 2,
                  child: ListenableBuilder(
                    listenable: files,
                    builder: (context, _) => Text(
                      files.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          color: NotetiThemeData.of(context).mutedText,
                          fontSize: 11.5),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                RetroButton(
                  width: 28,
                  height: 22,
                  tooltip: 'Hoàn tác (Ctrl+Z)',
                  onPressed: c.canUndo ? c.undo : null,
                  child: const Icon(Icons.undo_rounded, size: 16),
                ),
                const SizedBox(width: 3),
                RetroButton(
                  width: 28,
                  height: 22,
                  tooltip: 'Làm lại (Ctrl+Y)',
                  onPressed: c.canRedo ? c.redo : null,
                  child: const Icon(Icons.redo_rounded, size: 16),
                ),
                const SizedBox(width: 8),
                RetroButton(
                  height: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  tooltip: c.smartShape
                      ? 'Nắn nét: BẬT (S) — vẽ rồi giữ yên để nắn hình'
                      : 'Nắn nét: TẮT (S)',
                  selected: c.smartShape,
                  onPressed: () => c.smartShape = !c.smartShape,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.auto_fix_high_rounded, size: 15),
                      if (!compact) ...[
                        const SizedBox(width: 4),
                        const Text('Nắn nét'),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _ZoomControl(camera: cam, compact: compact),
                const SizedBox(width: 6),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// [−] [100%] [+] — 100% = vừa trang; bấm số để về vừa trang.
class _ZoomControl extends StatelessWidget {
  const _ZoomControl({required this.camera, required this.compact});

  final Camera camera;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final cam = camera;
    // Chỉ dựng lại khi % zoom đổi — không theo từng pixel cuộn.
    return ValueListenableBuilder<int>(
      valueListenable: cam.zoom,
      builder: (context, percent, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!compact)
            RetroButton(
              width: 22,
              height: 22,
              tooltip: 'Thu nhỏ (Ctrl −)',
              onPressed: () =>
                  cam.zoomAt(cam.viewportCenter, 1 / ZoomIndicator.step),
              child: const Icon(Icons.remove_rounded, size: 14),
            ),
          RetroButton(
            width: 50,
            height: 22,
            tooltip: 'Vừa trang (Ctrl+0)',
            onPressed: () => cam.resetZoom(cam.viewportCenter),
            child: Text('$percent%'),
          ),
          if (!compact)
            RetroButton(
              width: 22,
              height: 22,
              tooltip: 'Phóng to (Ctrl +)',
              onPressed: () =>
                  cam.zoomAt(cam.viewportCenter, ZoomIndicator.step),
              child: const Icon(Icons.add_rounded, size: 14),
            ),
        ],
      ),
    );
  }
}
