import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'stroke_icons.dart';

/// Icon cục tẩy tối giản, vẽ bằng CustomPainter (theo màu của IconTheme).
class EraserIcon extends StatelessWidget {
  const EraserIcon({super.key, this.size});

  final double? size;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    return CustomPaint(
      size: Size.square(s),
      painter: _EraserPainter(theme.color ?? const Color(0xFF000000)),
    );
  }
}

class _EraserPainter extends CustomPainter {
  _EraserPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Vẽ trong hệ 24×24 rồi co giãn theo kích thước thật.
    canvas.scale(size.width / 24, size.height / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = StrokeIcon.strokeWidth * 24 / size.width
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;

    canvas
      ..save()
      ..translate(13, 10.5)
      ..rotate(-math.pi / 4);
    // Thân tẩy.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 17, height: 9),
        const Radius.circular(2),
      ),
      line,
    );
    // Đầu tẩy (phần chạm giấy) tô đặc.
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(
        -8.5, -4.5, -2.5, 4.5,
        topLeft: const Radius.circular(2),
        bottomLeft: const Radius.circular(2),
      ),
      fill,
    );
    canvas.restore();

    // Vạch mặt giấy.
    canvas.drawLine(const Offset(9, 20.5), const Offset(20, 20.5), line);
  }

  @override
  bool shouldRepaint(_EraserPainter oldDelegate) => oldDelegate.color != color;
}
