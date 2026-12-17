import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../ui/board_theme.dart';
import 'drawing_controller.dart';
import 'element_renderer.dart';
import 'page_layout.dart';

/// Lớp động: nét đang vẽ (hoặc hình nắn xem trước), hình đang kéo và
/// vòng tròn con trỏ tẩy.
///
/// Lớp trống (lúc cuộn bình thường) thì camera đổi KHÔNG làm nó vẽ lại.
class ActivePainter extends CustomPainter {
  ActivePainter({required this.controller, required this.palette})
      : super(
          repaint: Listenable.merge(<Listenable>[
            controller.active,
            _CameraWhileActive(controller),
          ]),
        );

  final DrawingController controller;
  final BoardPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final active = controller.active;
    final cam = controller.camera;
    final origin = PageLayout.origin(controller.activePageIndex);
    canvas
      ..save()
      ..translate(cam.offset.dx, cam.offset.dy)
      ..scale(cam.scale)
      ..translate(origin.dx, origin.dy);

    // Vòng tẩy vẽ cả ngoài trang; nét / hình thì cắt theo khung trang.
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
    canvas.clipRect(PageLayout.localPageRect);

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
    canvas.restore();

    final selection = active.selection;
    if (selection != null) {
      _paintSelection(canvas, cam.toScreenRect(selection.shift(origin)));
    }
  }

  /// Khung ảnh đang chọn theo pixel màn hình (mảnh đều ở mọi mức zoom):
  /// viền nét đứt + 4 nút vuông ở góc.
  void _paintSelection(Canvas canvas, Rect r) {
    const dash = 5.0;
    const gap = 4.0;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = palette.eraserRing.withValues(alpha: 1);
    final path = Path()..addRect(r);
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, d + dash), line);
      }
    }
    const half = 4.5;
    final fill = Paint()..color = palette.background;
    for (final c in [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft]) {
      final handle =
          Rect.fromCenter(center: c, width: 2 * half, height: 2 * half);
      canvas
        ..drawRect(handle, fill)
        ..drawRect(handle, line);
    }
  }

  @override
  bool shouldRepaint(ActivePainter oldDelegate) =>
      oldDelegate.controller != controller || oldDelegate.palette != palette;
}

/// Chuyển tiếp thay đổi camera CHỈ khi lớp động đang có gì để vẽ.
class _CameraWhileActive implements Listenable {
  _CameraWhileActive(this.controller);

  final DrawingController controller;
  final Map<VoidCallback, VoidCallback> _wrapped =
      <VoidCallback, VoidCallback>{};

  @override
  void addListener(VoidCallback listener) {
    void wrapped() {
      if (!controller.active.isEmpty) listener();
    }

    _wrapped[listener] = wrapped;
    controller.camera.addListener(wrapped);
  }

  @override
  void removeListener(VoidCallback listener) {
    final wrapped = _wrapped.remove(listener);
    if (wrapped != null) controller.camera.removeListener(wrapped);
  }
}
