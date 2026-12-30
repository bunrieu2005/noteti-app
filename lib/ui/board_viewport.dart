// ignore_for_file: deprecated_member_use
import 'package:flutter/services.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

import '../canvas/drawing_canvas.dart';
import '../canvas/drawing_controller.dart';
import '../canvas/page_scroller.dart';
import '../canvas/text_editor_overlay.dart';
import '../character/character_spec.dart';
import '../geometry/math_stamps/catalog.dart';
import '../models/shape.dart';
import '../storage/file_actions.dart';
import '../storage/png_exporter.dart';
import 'selection_toolbar.dart';
import 'sim_picker.dart';
import 'math_picker.dart';
import 'app_settings.dart';
import 'character/character_corner.dart';
import 'character/character_panel.dart';
import 'page_overview.dart';
import 'theme/noteti_theme.dart';
import 'zoom_indicator.dart';

/// Vùng bảng: canvas + ô nhập chữ + phím tắt, chung một hệ tọa độ.
///
/// Canvas và ô nhập chữ nằm trong cùng một [Stack] nên dù viewport bị đặt
/// lọt trong khung retro (lệch khỏi góc màn hình), tọa độ chuột
/// (`localPosition`) và vị trí ô nhập vẫn khớp nhau.
class BoardViewport extends StatelessWidget {
  const BoardViewport({
    super.key,
    required this.controller,
    required this.settings,
    required this.files,
    required this.focusNode,
    required this.theme,
  });

  final DrawingController controller;
  final AppSettings settings;
  final FileActions files;
  final FocusNode focusNode;
  final NotetiThemeData theme;

  void _setTool(DrawingTool t) => controller.tool = t;

  void _drawBasic(String id) {
    final def = StampCatalog.byId(id);
    if (def != null) controller.startShapeDraw(def);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.space) {
      return KeyEventResult.ignored;
    }
    controller.spaceHeld = event is! KeyUpEvent;
    return KeyEventResult.handled;
  }

  /// Bấm vào bảng sau khi dùng menu → lấy lại focus để phím tắt chạy.
  void _reclaimFocus(PointerDownEvent _) {
    if (!focusNode.hasFocus && !controller.isEditingText) {
      focusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final cam = c.camera;
    final palette = theme.board;
    return LayoutBuilder(
      builder: (context, constraints) {
        cam.setViewport(constraints.biggest);
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Thả nhân vật (kéo từ bảng Nhân vật / góc bảng) → chèn đúng
              // chỗ thả.
              DragTarget<CharacterSpec>(
                onWillAcceptWithDetails: (_) => !c.overview,
                onAcceptWithDetails: (d) {
                  final box = context.findRenderObject() as RenderBox?;
                  if (box == null) return;
                  files.insertCharacter(d.data,
                      world: cam.toWorld(box.globalToLocal(d.offset)));
                  focusNode.requestFocus();
                },
                builder: (context, _, __) => CallbackShortcuts(
                  bindings: <ShortcutActivator, VoidCallback>{
                    const SingleActivator(LogicalKeyboardKey.keyN,
                        control: true): files.newBoard,
                    const SingleActivator(LogicalKeyboardKey.keyO,
                        control: true): files.open,
                    const SingleActivator(LogicalKeyboardKey.keyS,
                        control: true): files.save,
                    const SingleActivator(LogicalKeyboardKey.keyS,
                        control: true, shift: true): files.saveAs,
                    const SingleActivator(LogicalKeyboardKey.keyE,
                        control: true,
                        shift: true): () => files.exportPng(ExportArea.page),
                    const SingleActivator(LogicalKeyboardKey.keyZ,
                        control: true): c.undo,
                    const SingleActivator(LogicalKeyboardKey.keyY,
                        control: true): c.redo,
                    const SingleActivator(LogicalKeyboardKey.keyZ,
                        control: true, shift: true): c.redo,
                    const SingleActivator(LogicalKeyboardKey.digit0,
                        control: true): () => cam.resetZoom(cam.viewportCenter),
                    const SingleActivator(LogicalKeyboardKey.equal,
                            control: true):
                        () =>
                            cam.zoomAt(cam.viewportCenter, ZoomIndicator.step),
                    const SingleActivator(LogicalKeyboardKey.minus,
                        control:
                            true): () =>
                        cam.zoomAt(cam.viewportCenter, 1 / ZoomIndicator.step),
                    // Bỏ chọn chữ / ảnh, hoặc thoát Tổng quan.
                    const SingleActivator(LogicalKeyboardKey.escape): c.escape,
                    const SingleActivator(LogicalKeyboardKey.pageUp):
                        c.previousPage,
                    const SingleActivator(LogicalKeyboardKey.pageDown):
                        c.nextPage,
                    // Dán: code → khối code, chữ → khối chữ, ảnh → ảnh.
                    const SingleActivator(LogicalKeyboardKey.keyV,
                        control: true): files.paste,
                    const SingleActivator(LogicalKeyboardKey.delete):
                        c.deleteKey,
                    const SingleActivator(LogicalKeyboardKey.backspace):
                        c.deleteKey,
                    const SingleActivator(LogicalKeyboardKey.keyV): () =>
                        _setTool(DrawingTool.select),
                    const SingleActivator(LogicalKeyboardKey.keyH): () =>
                        _setTool(DrawingTool.hand),
                    const SingleActivator(LogicalKeyboardKey.keyP): () =>
                        _setTool(DrawingTool.pen),
                    const SingleActivator(LogicalKeyboardKey.keyE): () =>
                        _setTool(DrawingTool.eraser),
                    // R / O: kéo vẽ hình chữ nhật / elip (Shift: vuông / tròn).
                    const SingleActivator(LogicalKeyboardKey.keyR): () =>
                        _drawBasic('basic-rectangle'),
                    const SingleActivator(LogicalKeyboardKey.keyO): () =>
                        _drawBasic('basic-ellipse'),
                    const SingleActivator(LogicalKeyboardKey.keyL): () =>
                        _setTool(DrawingTool.line),
                    const SingleActivator(LogicalKeyboardKey.keyA): () =>
                        controller.useLine(LineStyle.arrow),
                    const SingleActivator(LogicalKeyboardKey.keyT): () =>
                        _setTool(DrawingTool.text),
                    const SingleActivator(LogicalKeyboardKey.keyK): () =>
                        _setTool(DrawingTool.code),
                    const SingleActivator(LogicalKeyboardKey.keyG):
                        settings.cycleBackground,
                    const SingleActivator(LogicalKeyboardKey.keyS): () =>
                        c.smartShape = !c.smartShape,
                    const SingleActivator(LogicalKeyboardKey.keyI):
                        settings.toggleIndices,
                    const SingleActivator(LogicalKeyboardKey.keyM): () =>
                        openMathLibrary(context, files),
                    const SingleActivator(LogicalKeyboardKey.keyD): () =>
                        openSimPicker(context, files),
                    const SingleActivator(LogicalKeyboardKey.keyC):
                        files.characterStudio.toggle,
                  },
                  child: Focus(
                    focusNode: focusNode,
                    autofocus: true,
                    onKeyEvent: _onKey,
                    child: Listener(
                      behavior: HitTestBehavior.translucent,
                      onPointerDown: _reclaimFocus,
                      // Tổng quan phủ lên; canvas vẫn giữ trạng thái (Offstage:
                      // không vẽ, không nhận chuột) để quay lại đúng chỗ.
                      child: ListenableBuilder(
                        listenable: c,
                        builder: (context, canvas) => Stack(
                          fit: StackFit.expand,
                          children: [
                            Offstage(offstage: c.overview, child: canvas),
                            if (c.overview)
                              PageOverview(
                                controller: c,
                                files: files,
                                theme: theme,
                                background: settings.background,
                                showIndices: settings.showIndices,
                              ),
                          ],
                        ),
                        child: PageScroller(
                          controller: c,
                          child: DrawingCanvas(
                            controller: c,
                            palette: palette,
                            background: settings.background,
                            showIndices: settings.showIndices,
                            selectionColor:
                                Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Nhân vật trang trí ở góc bảng.
              CharacterCorner(
                  settings: settings,
                  files: files,
                  boardWidth: constraints.maxWidth),
              CharacterCornerTargets(
                  settings: settings,
                  files: files,
                  boardWidth: constraints.maxWidth),
              // Ngoài vùng phím tắt: gõ chữ không kích hoạt đổi công cụ.
              TextEditorOverlay(controller: c, palette: palette),
              // Thanh nổi của chữ / ảnh đang chọn (trên cùng, nhận chuột trước
              // canvas).
              SelectionToolbar(controller: c, files: files),
              // Bảng Nhân vật (không modal): vẫn vẽ / kéo thả vào trang.
              ListenableBuilder(
                listenable: files.characterStudio,
                builder: (context, _) {
                  if (!files.characterStudio.isOpen) {
                    return const SizedBox.shrink();
                  }
                  const m = CharacterCorner.margin;
                  final w = constraints.maxWidth;
                  return Positioned(
                    right: m.right,
                    top: m.top,
                    bottom: m.bottom,
                    width: CharacterPanel.width.clamp(0, w - 2 * m.right),
                    child: CharacterPanel(files: files),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
