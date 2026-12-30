// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../canvas/drawing_controller.dart';
import '../canvas/element_renderer.dart';
import '../canvas/image_cache.dart';
import '../canvas/page_layout.dart';
import '../canvas/pages_painter.dart';
import '../models/page_document.dart';
import '../storage/file_actions.dart';
import 'app_settings.dart';
import 'board_theme.dart';
import 'classic/retro_box.dart';
import 'theme/noteti_theme.dart';

/// Chế độ Tổng quan: lưới thu nhỏ mọi trang (2–4 cột theo bề rộng).
///
/// - Mỗi ô vẽ lại đúng nội dung trang bằng [PageThumbnailPainter] (không tạo
///   ảnh), trang đang chọn có viền nhấn.
/// - Rê chuột vào ô → nút xóa (khi có ≥ 2 trang).
/// - Ô nét đứt cuối lưới → thêm trang.
/// - Bấm một trang → về Chế độ Viết, hiện thẳng trang đó.
class PageOverview extends StatelessWidget {
  const PageOverview({
    super.key,
    required this.controller,
    required this.files,
    required this.theme,
    required this.background,
    required this.showIndices,
  });

  /// Bề rộng ô tối thiểu để chọn số cột.
  static const double minTileWidth = 220;
  static const double spacing = 12;

  final DrawingController controller;
  final FileActions files;
  final NotetiThemeData theme;
  final BoardBackground background;
  final bool showIndices;

  @override
  Widget build(BuildContext context) {
    // Thanh nổi (Floating) đè lên mép trên / dưới → chừa chỗ.
    final floating = theme.layout == NotetiLayout.floating;
    final padding =
        EdgeInsets.fromLTRB(16, floating ? 84 : 16, 16, floating ? 84 : 16);
    return ColoredBox(
      color: theme.board.desk,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) {
            final usable = constraints.maxWidth - padding.horizontal;
            final columns = ((usable + spacing) / (minTileWidth + spacing))
                .floor()
                .clamp(2, 4);
            final count = controller.pageCount;
            return GridView.builder(
              padding: padding,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: spacing,
                crossAxisSpacing: spacing,
                childAspectRatio: PageLayout.pageWidth / PageLayout.pageHeight,
              ),
              itemCount: count + 1,
              itemBuilder: (context, i) => i == count
                  ? _AddPageTile(theme: theme, onTap: controller.addPage)
                  : _PageTile(
                      key: ValueKey<String>(controller.pages[i].id),
                      index: i,
                      controller: controller,
                      files: files,
                      theme: theme,
                      background: background,
                      showIndices: showIndices,
                    ),
            );
          },
        ),
      ),
    );
  }
}

class _PageTile extends StatefulWidget {
  const _PageTile({
    super.key,
    required this.index,
    required this.controller,
    required this.files,
    required this.theme,
    required this.background,
    required this.showIndices,
  });

  final int index;
  final DrawingController controller;
  final FileActions files;
  final NotetiThemeData theme;
  final BoardBackground background;
  final bool showIndices;

  @override
  State<_PageTile> createState() => _PageTileState();
}

class _PageTileState extends State<_PageTile> {
  bool _hover = false;

  /// Vẽ lại ô khi nội dung đổi hoặc khi một ảnh vừa giải mã xong.
  late final Listenable _thumbnailRepaint = Listenable.merge(<Listenable>[
    widget.controller.revision,
    ImageDecodeCache.decoded,
  ]);

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final c = widget.controller;
    final i = widget.index;
    final active = i == c.activePageIndex;
    // Pastel Retro → hồng dâu của nút đang chọn; Minimal → chàm (primary).
    final highlight =
        t.soft?.activeBorder ?? Theme.of(context).colorScheme.primary;
    final canDelete = c.pageCount >= 2;

    return Semantics(
      button: true,
      selected: active,
      label: 'Trang ${i + 1}',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: () => c.goToPage(i),
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(math.min(t.radius, 6)),
                  border: Border.all(
                    color: active
                        ? highlight
                        : _hover
                            ? t.activeBorder
                            : t.border.withValues(alpha: 0.55),
                    width: active ? 3 : t.borderWidth,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(math.min(t.radius, 6)),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: PageThumbnailPainter(
                        page: c.pages[i],
                        palette: t.board,
                        background: widget.background,
                        showIndices: widget.showIndices,
                        repaint: _thumbnailRepaint,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 6,
                top: 6,
                child: _Badge(theme: t, text: 'Trang ${i + 1}', bold: active),
              ),
              if (_hover && canDelete)
                Positioned(
                  right: 6,
                  top: 6,
                  // Nền đặc: nút nằm đè lên nét vẽ của trang.
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: t.button,
                      borderRadius: t.borderRadius,
                    ),
                    child: RetroButton(
                      outlined: true,
                      width: 24,
                      height: 22,
                      tooltip: 'Xóa trang ${i + 1}',
                      onPressed: () => widget.files.deletePage(i),
                      child: const Icon(Icons.delete_outline, size: 15),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.theme, required this.text, required this.bold});

  final NotetiThemeData theme;
  final String text;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: theme.button.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(math.min(theme.radius, 4)),
        border: Border.all(
          color: theme.border.withValues(alpha: 0.6),
          width: math.min(theme.borderWidth, 1),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: theme.text,
          fontSize: 11,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }
}

/// Ô cuối lưới: viền nét đứt + dấu [+] để thêm trang.
class _AddPageTile extends StatelessWidget {
  const _AddPageTile({required this.theme, required this.onTap});

  final NotetiThemeData theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Thêm trang',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: CustomPaint(
            painter: _DashedRectPainter(
              color: theme.activeBorder.withValues(alpha: 0.7),
              width: math.max(1, theme.borderWidth),
              radius: math.min(theme.radius, 6),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add, size: 28, color: theme.mutedText),
                  const SizedBox(height: 4),
                  Text('Thêm trang',
                      style: TextStyle(color: theme.mutedText, fontSize: 12)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRectPainter extends CustomPainter {
  _DashedRectPainter({
    required this.color,
    required this.width,
    required this.radius,
  });

  final Color color;
  final double width;
  final double radius;

  static const double _dash = 6;
  static const double _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += _dash + _gap) {
        canvas.drawPath(metric.extractPath(d, d + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.width != width ||
      oldDelegate.radius != radius;
}

/// Bản xem trước một trang: nền + lưới + mọi phần tử, co theo bề rộng ô.
/// Vẽ lại khi nội dung đổi ([repaint] = revision của controller).
class PageThumbnailPainter extends CustomPainter {
  PageThumbnailPainter({
    required this.page,
    required this.palette,
    required this.background,
    required this.showIndices,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final PageDocument page;
  final BoardPalette palette;
  final BoardBackground background;
  final bool showIndices;

  @override
  void paint(Canvas canvas, Size size) {
    // Trang đã tự dài ra → thu nhỏ cho thấy trọn trang, căn giữa ngang.
    final pageH = PageGrowth.heightOf(page.elements);
    final scale =
        math.min(size.width / PageLayout.pageWidth, size.height / pageH);
    final w = PageLayout.pageWidth * scale;
    final rect = Rect.fromLTWH((size.width - w) / 2, 0, w, pageH * scale);
    PageSheetPainter.paintPage(
      canvas,
      rect,
      scale: scale,
      palette: palette,
      background: background,
      decorate: false,
    );
    canvas
      ..save()
      ..clipRect(rect)
      ..translate(rect.left, 0)
      ..scale(scale);
    ElementRenderer.paintAll(canvas, page.elements, palette,
        showIndices: showIndices);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PageThumbnailPainter oldDelegate) =>
      oldDelegate.page != page ||
      oldDelegate.palette != palette ||
      oldDelegate.background != background ||
      oldDelegate.showIndices != showIndices;
}
