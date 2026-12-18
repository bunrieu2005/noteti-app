// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../canvas/drawing_controller.dart';
import 'eraser_icon.dart';

/// Mô tả một công cụ vẽ — dùng chung cho thanh nổi và cột công cụ retro.
class ToolSpec {
  const ToolSpec(this.tool, this.label, this.tooltip);

  final DrawingTool tool;

  /// Nhãn ngắn dưới icon (cột công cụ).
  final String label;

  /// Tooltip đầy đủ, kèm phím tắt.
  final String tooltip;

  Widget icon({double? size}) => switch (tool) {
        DrawingTool.select => Transform.rotate(
            angle: -math.pi / 2,
            child: Icon(Icons.near_me_outlined, size: size),
          ),
        DrawingTool.hand => Icon(Icons.pan_tool_outlined, size: size),
        DrawingTool.pen => Icon(Icons.edit, size: size),
        DrawingTool.eraser => EraserIcon(size: size),
        DrawingTool.rectangle => Icon(Icons.crop_square, size: size),
        DrawingTool.ellipse => Icon(Icons.circle_outlined, size: size),
        DrawingTool.line => Transform.rotate(
            angle: -math.pi / 4,
            child: Icon(Icons.remove, size: size),
          ),
        DrawingTool.arrow => Icon(Icons.north_east, size: size),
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
    DrawingTool.rectangle: ToolSpec(DrawingTool.rectangle, 'Chữ nhật',
        'Hình chữ nhật (R) — Shift: hình vuông'),
    DrawingTool.ellipse: ToolSpec(
        DrawingTool.ellipse, 'Tròn', 'Hình tròn / elip (O) — Shift: hình tròn'),
    DrawingTool.line: ToolSpec(
        DrawingTool.line, 'Đường', 'Đường thẳng (L) — Shift: bắt góc 45°'),
    DrawingTool.arrow: ToolSpec(
        DrawingTool.arrow, 'Mũi tên', 'Mũi tên (A) — Shift: bắt góc 45°'),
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
    DrawingTool.rectangle,
    DrawingTool.ellipse,
    DrawingTool.line,
    DrawingTool.arrow,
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
    DrawingTool.rectangle => smart
        ? 'Kéo để vẽ, giữ Shift: hình vuông · Kẻ vạch dọc qua khung để tạo Array'
        : 'Kéo để vẽ, giữ Shift: hình vuông',
    DrawingTool.ellipse => 'Kéo để vẽ, giữ Shift: hình tròn',
    DrawingTool.line => smart
        ? 'Giữ Shift để bắt góc 45° · Kẻ vạch dọc qua khung chữ nhật để tạo Array'
        : 'Giữ Shift để bắt góc 45°',
    DrawingTool.arrow => 'Giữ Shift để bắt góc 45°',
    DrawingTool.select =>
      'Bấm vào chữ / code / ảnh / hình học để chọn · Kéo để di chuyển · Kéo góc để đổi cỡ · Delete để xóa · M: thư viện hình học',
    DrawingTool.hand =>
      'Kéo để di chuyển bảng · Hoặc giữ Space / chuột giữa · Ctrl + cuộn để zoom',
  };
}
