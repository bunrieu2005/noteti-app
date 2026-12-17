import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../ui/board_theme.dart';
import 'drawing_controller.dart';
import 'element_renderer.dart';

/// Lớp động: nét đang vẽ (hoặc hình nắn xem trước), hình đang kéo và
/// vòng tròn con trỏ tẩy.
class ActivePainter extends CustomPainter {
  ActivePainter({required this.controller, required this.palette})
      : super(
          repaint: Listenable.merge(
              <Listenable>[controller.active, controller.camera]),
        );

  final DrawingController controller;
  final BoardPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final active = controller.active;
    final cam = controller.camera;
    canvas
      ..save()
      ..translate(cam.offset.dx, cam.offset.dy)
      ..scale(cam.scale);

    final snap = active.snapPreview;
    if (snap != null) {
      // Đang giữ yên: hiện hình đã nắn thay cho nét tay.
      ElementRenderer.paintShape(canvas, snap, palette.ink(snap.color));
    } else {
      ElementRenderer.paintLiveStroke(
        canvas,
        active.points,
        color: palette.ink(active.color),
        width: active.width,
        pressureSensitive: active.pressureSensitive,
      );
    }

    final draft = active.draft;
    if (draft != null) {
      ElementRenderer.paintShape(canvas, draft, palette.ink(draft.color));
    }

    final eraser = active.eraserPosition;
    if (eraser != null) {
      canvas.drawCircle(
        eraser,
        DrawingController.eraserRadius / cam.scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 / cam.scale
          ..color = palette.eraserRing,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ActivePainter oldDelegate) =>
      oldDelegate.controller != controller || oldDelegate.palette != palette;
}
