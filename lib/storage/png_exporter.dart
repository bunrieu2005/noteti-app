import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../canvas/element_renderer.dart';
import '../canvas/image_cache.dart';
import '../canvas/page_layout.dart';
import '../canvas/pages_painter.dart';
import '../geometry/element_transform.dart';
import '../models/element.dart';
import '../models/image_element.dart';
import '../ui/app_settings.dart';
import '../ui/board_theme.dart';

enum ExportArea {
  /// Cả khung trang (mặc định) — 2560 × 1552 px.
  page,

  /// Khung bao các nét của trang + lề, cắt trong khung trang.
  content,
}

/// Xuất một trang ra PNG bằng PictureRecorder thuần Flutter (không cần package).
abstract final class PngExporter {
  static const double padding = 32;
  static const double pixelRatio = 2;

  /// Trả về byte PNG, hoặc null nếu không có gì để xuất
  /// (chỉ xảy ra với [ExportArea.content] khi trang trống).
  ///
  /// [elements] theo tọa độ trong trang.
  static Future<Uint8List?> export({
    required List<CanvasElement> elements,
    required BoardPalette palette,
    required BoardBackground background,
    required bool showIndices,
    ExportArea area = ExportArea.page,
  }) async {
    // Trang đã tự dài ra (nội dung lố mép dưới) → xuất cả phần dài thêm.
    final pageRect = Rect.fromLTWH(
        0, 0, PageLayout.pageWidth, PageGrowth.heightOf(elements));
    final Rect region;
    if (area == ExportArea.content) {
      final content = contentBounds(elements);
      if (content == null) return null;
      region = content.inflate(padding).intersect(pageRect);
      if (region.isEmpty) return null;
    } else {
      region = pageRect;
    }

    final width = (region.width * pixelRatio).ceil();
    final height = (region.height * pixelRatio).ceil();
    if (width <= 0 || height <= 0) return null;

    final visible = <CanvasElement>[
      for (final e in elements)
        if (_overlaps(e, region)) e,
    ];
    // Ảnh phải giải mã xong trước khi ghi hình (painter chỉ lấy đồng bộ).
    await Future.wait([
      for (final e in visible)
        if (e is ImageElement) ImageDecodeCache.load(e),
    ]);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(pixelRatio)
      ..translate(-region.left, -region.top)
      ..clipRect(region);

    // Nền + lưới khớp góc trang, giống hệt trên màn hình (không bóng/viền).
    PageSheetPainter.paintPage(
      canvas,
      pageRect,
      scale: 1,
      palette: palette,
      background: background,
      clip: region,
      decorate: false,
    );
    // Ảnh dưới cùng, rồi nét / hình / Array / chữ — như trên màn hình.
    ElementRenderer.paintAll(canvas, visible, palette,
        showIndices: showIndices);

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  static bool _overlaps(CanvasElement e, Rect region) {
    final b = e.bounds;
    return !(b.right < region.left ||
        b.left > region.right ||
        b.bottom < region.top ||
        b.top > region.bottom);
  }

  /// Khung bao toàn bộ nội dung (tọa độ trang), null nếu trang trống.
  static Rect? contentBounds(List<CanvasElement> elements) {
    final b = unionBounds(elements);
    if (b == null) return null;
    return Rect.fromLTRB(
        b.left, b.top, math.max(b.right, b.left), math.max(b.bottom, b.top));
  }
}
