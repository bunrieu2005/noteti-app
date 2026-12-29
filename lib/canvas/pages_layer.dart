import 'package:flutter/widgets.dart';

import '../models/page_document.dart';
import '../ui/app_settings.dart';
import '../ui/board_theme.dart';
import 'committed_painter.dart';
import 'drawing_controller.dart';
import 'page_layout.dart';
import 'pages_painter.dart';

/// Các trang giấy đang (sắp) nhìn thấy, mỗi trang là một ô riêng:
///
/// ```text
/// Positioned (vị trí theo camera)
/// └─ RepaintBoundary ─ tờ giấy: bóng + nền + lưới + viền ([PageSheetPainter])
/// └─ RepaintBoundary ─ nét đã vẽ của trang ([CommittedPainter])
/// ```
///
/// Cuộn chỉ đổi vị trí [Positioned] → Flutter dời layer sẵn có, KHÔNG vẽ lại
/// lưới hay nét. Chỉ vẽ lại khi zoom (kích thước ô đổi) hoặc nội dung đổi.
///
/// Như `cacheExtent` của ListView: chỉ dựng các trang trong khung nhìn cộng
/// vùng đệm [cacheExtent] × chiều cao khung phía trên và dưới — cuốn vở dài
/// bao nhiêu trang cũng không tốn thêm RAM / layer.
class PagesLayer extends StatelessWidget {
  const PagesLayer({
    super.key,
    required this.controller,
    required this.palette,
    required this.background,
    required this.showIndices,
  });

  /// Vùng đệm dựng sẵn, tính theo số lần chiều cao khung nhìn.
  static const double cacheExtent = 0.5;

  final DrawingController controller;
  final BoardPalette palette;
  final BoardBackground background;
  final bool showIndices;

  @override
  Widget build(BuildContext context) {
    // camera: vị trí / zoom. controller: thêm / xóa / đổi trang đang chọn
    // (chỉ báo khi chỉ số trang thực sự đổi).
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[controller.camera, controller]),
      builder: (context, _) => _build(),
    );
  }

  Widget _build() {
    final cam = controller.camera;
    final size = cam.viewport;
    if (size.isEmpty) return const SizedBox.shrink();

    final visible = cam.visibleWorld(size);
    final extra = visible.height * cacheExtent;
    final area = Rect.fromLTRB(visible.left, visible.top - extra, visible.right,
        visible.bottom + extra);

    final bleed = PageSheetPainter.bleedOf(palette);
    // Kích thước tính thẳng từ tỉ lệ (không trừ 2 tọa độ màn hình) để giống
    // hệt nhau giữa các khung hình → cuộn không làm ô đổi kích thước / vẽ lại.
    final width = PageLayout.pageWidth * cam.scale;
    final layout = controller.layout;
    final pages = controller.pages;
    final active = controller.activePageIndex;

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        for (final i in layout.visiblePages(area))
          if (i < pages.length)
            _positioned(
              pages[i],
              cam.toScreen(layout.origin(i)),
              width,
              layout.height(i) * cam.scale,
              bleed,
              isActive: i == active,
            ),
      ],
    );
  }

  Widget _positioned(
    PageDocument page,
    Offset topLeft,
    double width,
    double height,
    double bleed, {
    required bool isActive,
  }) {
    return Positioned(
      // Khóa theo trang: thêm / xóa trang không làm các trang khác vẽ lại.
      key: ObjectKey(page),
      left: topLeft.dx - bleed,
      top: topLeft.dy - bleed,
      width: width + 2 * bleed,
      height: height + 2 * bleed,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: PageSheetPainter(
                  palette: palette,
                  background: background,
                  bleed: bleed,
                ),
              ),
            ),
          ),
          Positioned(
            left: bleed,
            top: bleed,
            width: width,
            height: height,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: CommittedPainter(
                  controller: controller,
                  page: page,
                  isActive: isActive,
                  palette: palette,
                  showIndices: showIndices,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
