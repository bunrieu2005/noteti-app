// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../canvas/drawing_controller.dart';
import '../../storage/file_actions.dart';
import '../app_settings.dart';
import '../sim_picker.dart';
import '../stamp_picker.dart';
import '../theme/noteti_theme.dart';
import '../tool_specs.dart';
import 'classic_menu_bar.dart';
import 'palette_bar.dart';
import 'retro_box.dart';
import 'tool_column.dart';

/// Bố cục khung retro bao quanh canvas:
///
/// ```
/// ┌ title bar ─────────────────────────┐
/// ├ menu bar ──────────── ↶ ↷ ✨ 100% ┤
/// │ cột   │ ┌ canvas (khung chìm) ┐    │
/// │ công  │ │                     │    │
/// │ cụ    │ └─────────────────────┘    │
/// ├ màu · độ dày · bảng màu │ [1][2][+] 🗑 ┤
/// └ status bar: gợi ý theo công cụ ────┘
/// ```
///
/// Mỗi vùng khung nằm trong [RepaintBoundary] riêng: kéo nét trên canvas
/// không làm khung vẽ lại, và ngược lại.
class ClassicFrame extends StatelessWidget {
  const ClassicFrame({
    super.key,
    required this.controller,
    required this.settings,
    required this.files,
    required this.viewport,
    required this.onMenuAction,
  });

  final DrawingController controller;
  final AppSettings settings;
  final FileActions files;
  final Widget viewport;
  final VoidCallback onMenuAction;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    return SafeArea(
      child: DecoratedBox(
        decoration: BoxDecoration(color: t.frame),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RepaintBoundary(child: _TitleBar(files: files)),
            RepaintBoundary(
              child: ClassicMenuBar(
                controller: controller,
                settings: settings,
                files: files,
                onAction: onMenuAction,
              ),
            ),
            Expanded(
              child: RetroBar(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RepaintBoundary(
                      child: ToolColumn(
                        controller: controller,
                        onStampLibrary: () => openStampLibrary(context, files),
                        onSimulator: () => openSimPicker(context, files),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: SunkenFrame(child: viewport),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            RepaintBoundary(
              child: PaletteBar(controller: controller, files: files),
            ),
            RepaintBoundary(child: _StatusBar(controller: controller)),
          ],
        ),
      ),
    );
  }
}

/// Title bar: icon trái tim + bút và tên app, phần còn lại là sọc ngang
/// trang trí. Không có nút cửa sổ.
class _TitleBar extends StatelessWidget {
  const _TitleBar({required this.files});

  final FileActions files;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    return Container(
      height: 30,
      color: t.frame,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 20,
            child: Stack(
              children: [
                Icon(Icons.favorite, size: 18, color: t.accent),
                Icon(Icons.favorite_border, size: 18, color: t.border),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Icon(Icons.edit, size: 10, color: t.border),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'noteti',
            style: TextStyle(
              color: t.text,
              fontSize: 14,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: CustomPaint(
              size: const Size.fromHeight(13),
              painter: _StripesPainter(t.border.withValues(alpha: 0.3)),
            ),
          ),
          const SizedBox(width: 10),
          // Tên file đang mở (• = có thay đổi chưa lưu).
          ListenableBuilder(
            listenable: files,
            builder: (context, _) => Text(
              files.title,
              style: TextStyle(color: t.mutedText, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// 4 sọc ngang mảnh — họa tiết title bar kiểu cửa sổ cổ điển.
class _StripesPainter extends CustomPainter {
  _StripesPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const count = 4;
    final step = size.height / count;
    for (var i = 0; i < count; i++) {
      // Lệch 0.5px để vạch 1px rơi đúng hàng pixel → sắc nét.
      final y = (i * step + step / 2).floorToDouble() + 0.5;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_StripesPainter oldDelegate) => oldDelegate.color != color;
}

/// Dòng gợi ý thao tác ngắn theo công cụ đang chọn.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.controller});

  final DrawingController controller;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    final style = TextStyle(color: t.mutedText, fontSize: 11.5);
    return RetroBar(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SizedBox(
        height: 24,
        child: ListenableBuilder(
          listenable:
              Listenable.merge(<Listenable>[controller, controller.textEdit]),
          builder: (context, _) {
            final spec = ToolSpec.of(controller.tool);
            return Row(
              children: [
                Icon(Icons.lightbulb_outline, size: 14, color: t.mutedText),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    toolHint(controller),
                    style: style,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${spec.label} · ${controller.width.round()}px',
                  style: style.copyWith(color: t.text),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
