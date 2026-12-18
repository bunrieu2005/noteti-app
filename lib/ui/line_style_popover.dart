// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../canvas/drawing_controller.dart';
import '../models/shape.dart';
import 'classic/retro_box.dart';
import 'theme/noteti_theme.dart';
import 'tool_specs.dart';

/// Mở menu nổi chọn kiểu đường ngay cạnh nút [anchorContext] (bên phải nếu
/// nút ở cột công cụ trái, bên dưới nếu ở thanh nổi phía trên). Chọn một
/// kiểu → công cụ Đường với kiểu đó; Esc / bấm ra ngoài → đóng, giữ kiểu cũ.
Future<void> openLineStylePopover(
    BuildContext anchorContext, DrawingController controller) async {
  final box = anchorContext.findRenderObject() as RenderBox?;
  if (box == null || !box.hasSize) return;
  final anchor = box.localToGlobal(Offset.zero) & box.size;
  final style = await showGeneralDialog<LineStyle>(
    context: anchorContext,
    barrierDismissible: true,
    barrierLabel: 'Đóng chọn kiểu đường',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 100),
    pageBuilder: (context, _, __) => CustomSingleChildLayout(
      delegate: _PopoverPosition(anchor),
      child: LineStylePanel(current: controller.lineStyle),
    ),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
  if (style != null) controller.useLine(style);
}

class _PopoverPosition extends SingleChildLayoutDelegate {
  _PopoverPosition(this.anchor);

  static const double _gap = 6;

  final Rect anchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.loose(Size(
        math.max(0, constraints.maxWidth - 2 * _gap),
        math.max(0, constraints.maxHeight - 2 * _gap),
      ));

  @override
  Offset getPositionForChild(Size size, Size child) {
    double fit(double v, double extent, double total) =>
        v.clamp(_gap, math.max(_gap, total - extent - _gap)).toDouble();
    final toRight = anchor.center.dx < size.width / 3 &&
        anchor.right + _gap + child.width <= size.width;
    if (toRight) {
      return Offset(
          anchor.right + _gap, fit(anchor.top, child.height, size.height));
    }
    return Offset(
      fit(anchor.left, child.width, size.width),
      fit(anchor.bottom + _gap, child.height, size.height),
    );
  }

  @override
  bool shouldRelayout(_PopoverPosition old) => old.anchor != anchor;
}

/// Bảng chọn kiểu đường: 3 hàng chính + hàng gọn [Mũi tên nét đứt]
/// [Mũi tên 2 đầu]. Trả kiểu đã chọn qua `Navigator.pop`.
class LineStylePanel extends StatelessWidget {
  const LineStylePanel({super.key, required this.current});

  static const double width = 216;

  final LineStyle current;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    void pick(LineStyle s) => Navigator.of(context).pop(s);

    Widget row(LineStyle s) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: RetroButton(
            width: width - 12,
            height: 34,
            selected: current == s,
            tooltip: s.hint.isEmpty ? s.label : '${s.label} — ${s.hint}',
            onPressed: () => pick(s),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                LineStyleIcon(s, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(s.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
        );

    Widget compact(LineStyle s, String label) => RetroButton(
          width: (width - 12 - 4) / 2,
          height: 34,
          selected: current == s,
          tooltip: s.label,
          onPressed: () => pick(s),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              LineStyleIcon(s, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11)),
              ),
            ],
          ),
        );

    return Material(
      color: t.frame,
      shape: RoundedRectangleBorder(
          side: t.borderSide, borderRadius: t.borderRadius),
      elevation: t.radius == 0 ? 0 : 6,
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 0, 2, 5),
                child: Text('Kiểu đường · Shift: bắt góc 15°',
                    style: TextStyle(
                        fontSize: 11,
                        color: t.mutedText,
                        fontWeight: FontWeight.bold)),
              ),
              row(LineStyle.line),
              row(LineStyle.dashed),
              row(LineStyle.arrow),
              Row(
                children: [
                  compact(LineStyle.dashedArrow, 'Mũi tên đứt'),
                  const SizedBox(width: 4),
                  compact(LineStyle.doubleArrow, '2 đầu'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tam giác nhỏ ở góc dưới-phải nút — báo nút có menu chọn kiểu.
class CornerTriangle extends StatelessWidget {
  const CornerTriangle({super.key, this.size = 6});

  final double size;

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color ?? const Color(0xFF000000);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _TrianglePainter(color)),
    );
  }
}

class _TrianglePainter extends CustomPainter {
  _TrianglePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
        Path()
          ..moveTo(size.width, 0)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close(),
        Paint()..color = color,
      );

  @override
  bool shouldRepaint(_TrianglePainter old) => old.color != color;
}
