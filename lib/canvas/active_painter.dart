import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../ui/board_theme.dart';
import 'drawing_controller.dart';
import 'element_renderer.dart';
import 'stamp_renderer.dart';
import 'page_layout.dart';

/// Lớp động: nét đang vẽ (hoặc hình nắn xem trước), hình đang kéo và
/// vòng tròn con trỏ tẩy.
///
/// Lớp trống (lúc cuộn bình thường) thì camera đổi KHÔNG làm nó vẽ lại.
class ActivePainter extends CustomPainter {
  ActivePainter({
    required this.controller,
    required this.palette,
    required this.selectionColor,
  }) : super(
          repaint: Listenable.merge(<Listenable>[
            controller.active,
            _CameraWhileActive(controller),
          ]),
        );

  final DrawingController controller;
  final BoardPalette palette;

  /// Màu nhấn của theme cho khung chọn chữ / ảnh.
  final Color selectionColor;

  @override
  void paint(Canvas canvas, Size size) {
    final active = controller.active;
    final cam = controller.camera;
    final origin = controller.layout.origin(controller.activePageIndex);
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
    // Cắt theo khung trang, nhưng cho vẽ lố mép dưới: thả bút là trang
    // tự dài ra chứa nét đó.
    canvas.clipRect(
        const Rect.fromLTWH(0, 0, PageLayout.pageWidth, PageGrowth.maxHeight));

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
    final stampDraft = active.stampDraft;
    if (stampDraft != null) {
      StampRenderer.paint(canvas, stampDraft, palette.ink(stampDraft.color));
    }
    canvas.restore();

    final selection = active.selection;
    if (selection != null) {
      _paintSelection(canvas, cam.toScreenRect(selection.shift(origin)),
          style: active.selectionStyle);
    }
    // Ô đang chọn trong mảng / bảng mô phỏng: viền liền đậm màu nhấn.
    final focusPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = selectionColor;
    final focus = active.cellFocus;
    if (focus != null) {
      final r = cam.toScreenRect(focus.shift(origin));
      if (active.roundFocus) {
        canvas.drawOval(r.inflate(2), focusPaint);
      } else {
        canvas.drawRect(r.deflate(1), focusPaint);
      }
    }
    // Cạnh đồ thị đang chọn: vẽ đè nét đậm màu nhấn.
    final edge = active.edgeFocus;
    if (edge != null) {
      canvas.drawLine(cam.toScreen(edge.$1 + origin),
          cam.toScreen(edge.$2 + origin), focusPaint..strokeWidth = 4);
    }
  }

  /// Khung chọn theo pixel màn hình (mảnh đều ở mọi mức zoom): viền nét
  /// đứt + tay nắm — ảnh: 4 góc; chữ: góc dưới-phải (cỡ chữ) và vạch giữa
  /// cạnh phải (bề ngang khung).
  void _paintSelection(Canvas canvas, Rect r, {required SelectionStyle style}) {
    final isText = style == SelectionStyle.text;
    const dash = 5.0;
    const gap = 4.0;
    // Chữ: khung lùi ra một chút để không đè lên nét chữ.
    if (isText) r = r.inflate(3);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = selectionColor;
    final path = Path()..addRect(r);
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, d + dash), line);
      }
    }
    const half = 4.5;
    final fill = Paint()..color = palette.background;
    Rect square(Offset c) =>
        Rect.fromCenter(center: c, width: 2 * half, height: 2 * half);
    // Tay nắm giữa cạnh: thanh dẹt theo hướng cạnh (dọc / ngang).
    Rect bar(Offset c, {required bool vertical}) => Rect.fromCenter(
        center: c,
        width: vertical ? 2 * half - 2 : 18,
        height: vertical ? 18 : 2 * half - 2);
    final corners = [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft];
    final handles = switch (style) {
      SelectionStyle.text => [
          bar(r.centerRight, vertical: true),
          square(r.bottomRight),
        ],
      SelectionStyle.image => [for (final c in corners) square(c)],
      SelectionStyle.sim => [square(r.bottomRight)],
      SelectionStyle.frame => <Rect>[],
      SelectionStyle.stamp => [
          bar(r.centerLeft, vertical: true),
          bar(r.centerRight, vertical: true),
          bar(r.topCenter, vertical: false),
          bar(r.bottomCenter, vertical: false),
          for (final c in corners) square(c),
        ],
    };
    for (final handle in handles) {
      canvas
        ..drawRect(handle, fill)
        ..drawRect(handle, line);
    }
  }

  @override
  bool shouldRepaint(ActivePainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.palette != palette ||
      oldDelegate.selectionColor != selectionColor;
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
