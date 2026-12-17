import 'package:flutter/widgets.dart';

import '../ui/app_settings.dart';
import '../ui/board_theme.dart';
import 'active_painter.dart';
import 'committed_painter.dart';
import 'drawing_controller.dart';
import 'grid_painter.dart';
import 'input_router.dart';

/// Canvas 3 lớp, mỗi lớp nằm trong RepaintBoundary riêng:
/// lưới nền · phần tử đã xong (tĩnh) · nét/hình đang vẽ (động).
class DrawingCanvas extends StatelessWidget {
  const DrawingCanvas({
    super.key,
    required this.controller,
    required this.palette,
    required this.background,
    required this.showIndices,
  });

  final DrawingController controller;
  final BoardPalette palette;
  final BoardBackground background;
  final bool showIndices;

  @override
  Widget build(BuildContext context) {
    return InputRouter(
      controller: controller,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: GridPainter(
                camera: controller.camera,
                background: background,
                color: palette.grid,
              ),
            ),
          ),
          RepaintBoundary(
            child: CustomPaint(
              painter: CommittedPainter(
                controller: controller,
                palette: palette,
                showIndices: showIndices,
              ),
            ),
          ),
          RepaintBoundary(
            child: CustomPaint(
              painter: ActivePainter(controller: controller, palette: palette),
            ),
          ),
        ],
      ),
    );
  }
}
