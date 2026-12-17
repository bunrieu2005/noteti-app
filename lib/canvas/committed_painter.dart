import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../geometry/bounds.dart';
import '../ui/board_theme.dart';
import 'drawing_controller.dart';
import 'element_renderer.dart';

/// Lớp tĩnh: các phần tử đã hoàn tất. Vẽ lại khi danh sách / camera đổi.
class CommittedPainter extends CustomPainter {
  CommittedPainter({
    required this.controller,
    required this.palette,
    required this.showIndices,
  }) : super(
          repaint: Listenable.merge(<Listenable>[
            controller.revision,
            controller.camera,
            controller.textEdit,
          ]),
        );

  final DrawingController controller;
  final BoardPalette palette;
  final bool showIndices;

  @override
  void paint(Canvas canvas, Size size) {
    final cam = controller.camera;
    final topLeft = cam.toWorld(Offset.zero);
    final bottomRight = cam.toWorld(Offset(size.width, size.height));
    final viewport =
        Bounds(topLeft.dx, topLeft.dy, bottomRight.dx, bottomRight.dy);

    // Phần đang sửa do ô nhập hiển thị → ẩn khỏi lớp tĩnh.
    final session = controller.textEdit.value;
    final hiddenText = session?.index;
    final editingArray = session?.arrayIndex;

    canvas
      ..save()
      ..translate(cam.offset.dx, cam.offset.dy)
      ..scale(cam.scale);
    final elements = controller.elements;
    for (var i = 0; i < elements.length; i++) {
      final e = elements[i];
      if (i == hiddenText || !e.bounds.overlaps(viewport)) continue;
      ElementRenderer.paintElement(
        canvas,
        e,
        palette,
        showIndices: showIndices,
        hiddenCell: i == editingArray ? session?.cell : null,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CommittedPainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.palette != palette ||
      oldDelegate.showIndices != showIndices;
}
