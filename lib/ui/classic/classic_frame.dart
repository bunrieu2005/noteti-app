// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../canvas/drawing_controller.dart';
import '../../storage/file_actions.dart';
import '../app_settings.dart';
import '../math_picker.dart';
import '../theme/noteti_theme.dart';
import 'classic_menu_bar.dart';
import 'palette_bar.dart';
import 'retro_box.dart';
import 'tool_column.dart';

/// Bố cục khung retro bao quanh canvas:
///
/// ```
/// ┌ menu bar ───── tên file* ── ↶ ↷ ✨ 100% ┐
/// │ cột   │                            │
/// │ công  │          canvas            │
/// │ cụ    │                            │
/// └ màu · độ dày · bảng màu │ [1][2][+] 🗑 ┘
/// ```
///
/// Không có title bar / status bar riêng (cửa sổ hệ điều hành đã có tiêu đề
/// "noteti") → canvas chiếm trọn chiều dọc còn lại.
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
                        files: files,
                        onMathLibrary: () => openMathLibrary(context, files),
                      ),
                    ),
                    Expanded(
                      // Canvas liền mạch với khung: ranh giới chỉ là 1 đường
                      // kẻ của mỗi thanh; lớp vẽ riêng để nét không làm khung
                      // vẽ lại.
                      child: RepaintBoundary(child: viewport),
                    ),
                  ],
                ),
              ),
            ),
            RepaintBoundary(
              child: PaletteBar(controller: controller, files: files),
            ),
          ],
        ),
      ),
    );
  }
}
