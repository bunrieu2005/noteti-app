import 'package:flutter/widgets.dart';

import '../ui/app_settings.dart';
import '../ui/board_theme.dart';
import 'active_painter.dart';
import 'drawing_controller.dart';
import 'input_router.dart';
import 'pages_layer.dart';

/// Canvas nhiều lớp:
/// mặt bàn · các trang ([PagesLayer] — mỗi trang 2 RepaintBoundary riêng cho
/// giấy và nét đã xong) · nét/hình đang vẽ (động, RepaintBoundary riêng).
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
          ColoredBox(color: palette.desk),
          RepaintBoundary(
            child: PagesLayer(
              controller: controller,
              palette: palette,
              background: background,
              showIndices: showIndices,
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
