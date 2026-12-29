// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../canvas/drawing_controller.dart';
import '../models/shape.dart';
import 'eraser_icon.dart';

/// Mô tả một công cụ vẽ — dùng chung cho thanh nổi và cột công cụ retro.
class ToolSpec {
  const ToolSpec(this.tool, this.label, this.tooltip);

  final DrawingTool tool;

  /// Nhãn ngắn dưới icon (cột công cụ).
  final String label;

  /// Tooltip đầy đủ, kèm phím tắt.
  final String tooltip;

  /// Icon công cụ; [lineStyle] cho công cụ Đường (mặc định: nét liền).
  Widget icon({double? size, LineStyle lineStyle = LineStyle.line}) =>
      switch (tool) {
        DrawingTool.select => Transform.rotate(
            angle: -math.pi / 2,
            child: Icon(Icons.near_me_outlined, size: size),
          ),
        DrawingTool.hand => Icon(Icons.pan_tool_outlined, size: size),
        DrawingTool.pen => Icon(Icons.edit, size: size),
        DrawingTool.eraser => EraserIcon(size: size),
        DrawingTool.line => LineStyleIcon(lineStyle, size: size),
        DrawingTool.shape => Icon(Icons.functions, size: size),
        DrawingTool.text => Icon(Icons.title, size: size),
        DrawingTool.code => Icon(Icons.code, size: size),
      };

  static const Map<DrawingTool, ToolSpec> _specs = <DrawingTool, ToolSpec>{
    DrawingTool.select: ToolSpec(
        DrawingTool.select,
        'Chọn',
        'Chọn chữ / code / ảnh / hình học (V) — kéo để di chuyển, kéo góc để đổi cỡ, '
            'Delete để xóa'),
    DrawingTool.pen: ToolSpec(DrawingTool.pen, 'Bút', 'Bút (P)'),
    DrawingTool.eraser: ToolSpec(DrawingTool.eraser, 'Tẩy', 'Tẩy theo nét (E)'),
    DrawingTool.text: ToolSpec(
        DrawingTool.text, 'Chữ', 'Văn bản (T) — bấm để gõ, kéo để di chuyển'),
    DrawingTool.code: ToolSpec(DrawingTool.code, 'Code',
        'Khối code C / C++ / Python (K) — bấm để gõ, Ctrl+V dán code'),
    DrawingTool.line: ToolSpec(DrawingTool.line, 'Đường',
        'Đường (L) — thẳng, nét đứt, mũi tên (A)… · Shift: bắt góc 15°'),
    DrawingTool.shape: ToolSpec(
        DrawingTool.shape,
        'Toán',
        'Toán (M) — Đại số: xác suất & tổ hợp, đồ thị, bảng biến thiên… · '
            'Hình học: hình cơ bản kéo vẽ, chóp, lăng trụ, tọa độ…'),
    DrawingTool.hand:
        ToolSpec(DrawingTool.hand, 'Kéo', 'Kéo bảng (H, giữ Space)'),
  };

  static ToolSpec of(DrawingTool tool) => _specs[tool]!;

  /// Thứ tự trong cột công cụ của bố cục khung.
  static const List<DrawingTool> columnOrder = <DrawingTool>[
    DrawingTool.select,
    DrawingTool.pen,
    DrawingTool.eraser,
    DrawingTool.text,
    DrawingTool.code,
    DrawingTool.line,
    DrawingTool.shape,
    DrawingTool.hand,
  ];
}

/// Gợi ý thao tác ngắn theo công cụ đang chọn (status bar).
String toolHint(DrawingController c) {
  if (c.overview) {
    return 'Tổng quan — bấm một trang để mở · Esc hoặc nút Tổng quan để quay lại viết';
  }
  if (c.isEditingCode) {
    return 'Đang gõ code — Tab: 4 dấu cách · Enter giữ thụt lề · Esc hoặc bấm ra ngoài để xong';
  }
  if (c.isEditingText) {
    return 'Đang gõ chữ — Esc hoặc bấm ra ngoài để xong';
  }
  final smart = c.smartShape;
  return switch (c.tool) {
    DrawingTool.pen => smart
        ? 'Giữ yên cuối nét để nắn hình · Kẻ vạch dọc qua khung chữ nhật để tạo Array'
        : 'Vẽ tự do · Bật Nắn nét (S) để tự nắn hình và tạo Array',
    DrawingTool.eraser =>
      'Quét qua nét để xóa cả nét (chữ & ảnh không bị tẩy — chọn rồi Delete) · Đầu tẩy của bút luôn là tẩy',
    DrawingTool.text =>
      'Bấm để gõ chữ · Kéo chữ có sẵn để di chuyển · Bấm đúp ô Array để nhập giá trị',
    DrawingTool.code =>
      'Bấm để gõ code · Ctrl+V dán code (tự nhận C / C++ / Python) · Bấm đúp khối code để sửa',
    DrawingTool.line =>
      '${c.lineStyle.label}: kéo để vẽ, vẽ liên tiếp được nhiều nét · Giữ Shift '
          'bắt góc 0°, 30°, 45°, 60°, 90°… · Bấm lại nút Đường để đổi kiểu',
    DrawingTool.shape => c.drawStamp == null
        ? 'Chọn hình trong bảng Toán → Hình học (M)'
        : '${c.drawStamp!.name}: kéo từ góc này sang góc kia để vẽ · Shift: '
            'tỉ lệ chuẩn · Bấm 1 cái: cỡ mặc định · Kéo tay nắm hình vừa vẽ để '
            'chỉnh',
    DrawingTool.select =>
      'Bấm vào chữ / code / ảnh / hình học để chọn · Kéo để di chuyển · Kéo góc để đổi cỡ · Delete để xóa · M: thư viện hình học',
    DrawingTool.hand =>
      'Kéo để di chuyển bảng · Hoặc giữ Space / chuột giữa · Ctrl + cuộn để zoom',
  };
}

/// Icon kiểu đường: nét liền / đứt, mũi tên 1 hoặc 2 đầu — vẽ chéo lên.
class LineStyleIcon extends StatelessWidget {
  const LineStyleIcon(this.style, {super.key, this.size});

  final LineStyle style;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final s = size ?? IconTheme.of(context).size ?? 24;
    final color = IconTheme.of(context).color ?? const Color(0xFF000000);
    return SizedBox.square(
      dimension: s,
      child: CustomPaint(painter: _LineStylePainter(style, color)),
    );
  }
}

class _LineStylePainter extends CustomPainter {
  _LineStylePainter(this.style, this.color);

  final LineStyle style;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final a = Offset(s * 0.18, s * 0.82);
    final b = Offset(s * 0.82, s * 0.18);
    final w = math.max(1.5, s * 0.085);
    final paint = Paint()
      ..color = color
      ..strokeWidth = w
      ..style = PaintingStyle.stroke
      ..strokeCap = style.isDashed ? StrokeCap.butt : StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final u = (b - a) / (b - a).distance;
    final head = s * 0.26;
    // Thân lùi khỏi đầu nhọn để không lòi ra.
    final end = style.kind == ShapeKind.arrow ? b - u * (w * 0.8) : b;
    final start = style.startArrow ? a + u * (w * 0.8) : a;
    if (style.isDashed) {
      final len = (end - start).distance;
      final dash = s * 0.16, gap = s * 0.1;
      for (var d = 0.0; d < len; d += dash + gap) {
        canvas.drawLine(
            start + u * d, start + u * math.min(d + dash, len), paint);
      }
    } else {
      canvas.drawLine(start, end, paint);
    }
    void arrowHead(Offset tip, Offset dir) {
      final n = Offset(-dir.dy, dir.dx);
      final base = tip - dir * head;
      canvas.drawPath(
        Path()
          ..moveTo(base.dx + n.dx * head * 0.5, base.dy + n.dy * head * 0.5)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(base.dx - n.dx * head * 0.5, base.dy - n.dy * head * 0.5),
        paint..strokeCap = StrokeCap.round,
      );
    }

    if (style.kind == ShapeKind.arrow) arrowHead(b, u);
    if (style.startArrow) arrowHead(a, -u);
  }

  @override
  bool shouldRepaint(_LineStylePainter old) =>
      old.style != style || old.color != color;
}
