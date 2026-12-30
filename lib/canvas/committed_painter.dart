import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../models/page_document.dart';
import '../ui/board_theme.dart';
import 'character_assets.dart';
import 'drawing_controller.dart';
import 'element_renderer.dart';
import 'image_cache.dart';
import 'page_layout.dart';

/// Các phần tử đã hoàn tất của MỘT trang, vẽ theo tọa độ trang × tỉ lệ
/// (= bề rộng ô / [PageLayout.pageWidth]) và cắt gọn trong khung trang.
///
/// Vẽ lại khi:
/// - kích thước đổi (zoom) — do RenderCustomPaint tự xử lý;
/// - nội dung trang đổi: chỉ trang đang chọn mới có thể đổi nội dung, nên chỉ
///   nó lắng nghe [DrawingController.revision] / [DrawingController.textEdit];
/// - theme / hiện chỉ số đổi ([shouldRepaint]).
///
/// Cuộn trang KHÔNG gọi [paint]: ô trang nằm trong RepaintBoundary riêng, cuộn
/// chỉ dời vị trí layer.
class CommittedPainter extends CustomPainter {
  CommittedPainter({
    required this.controller,
    required this.page,
    required this.isActive,
    required this.palette,
    required this.showIndices,
  }) : super(
          // Ảnh giải mã xong (hiếm, 1 lần / ảnh) → vẽ lại để thay ô chờ;
          // ảnh PNG nhân vật nạp xong cũng vậy.
          repaint: isActive
              ? Listenable.merge(<Listenable>[
                  controller.revision,
                  controller.textEdit,
                  ImageDecodeCache.decoded,
                  CharacterAssets.instance,
                ])
              : Listenable.merge(<Listenable>[
                  ImageDecodeCache.decoded,
                  CharacterAssets.instance,
                ]),
        );

  final DrawingController controller;
  final PageDocument page;
  final bool isActive;
  final BoardPalette palette;
  final bool showIndices;

  @override
  void paint(Canvas canvas, Size size) {
    // Phần đang sửa do ô nhập hiển thị → ẩn khỏi lớp tĩnh (chỉ trang đang chọn).
    final session = isActive ? controller.textEdit.value : null;

    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(size.width / PageLayout.pageWidth);
    // Ảnh ở lớp dưới cùng, rồi nét / hình / Array / chữ.
    ElementRenderer.paintAll(
      canvas,
      page.elements,
      palette,
      showIndices: showIndices,
      hiddenIndex: session?.index,
      cellArrayIndex:
          session?.arrayIndex ?? session?.simIndex ?? session?.algebraIndex,
      hiddenCell: session?.cell,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(CommittedPainter oldDelegate) =>
      oldDelegate.controller != controller ||
      !identical(oldDelegate.page, page) ||
      oldDelegate.palette != palette ||
      oldDelegate.showIndices != showIndices;
  // Đổi trang đang chọn không cần vẽ lại: phiên gõ chữ luôn được xác nhận
  // (textEdit → null, trang cũ tự vẽ lại) trước khi đổi trang.
}
