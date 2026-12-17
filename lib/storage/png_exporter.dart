import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../canvas/camera.dart';
import '../canvas/element_renderer.dart';
import '../canvas/grid_painter.dart';
import '../models/element.dart';
import '../ui/app_settings.dart';
import '../ui/board_theme.dart';

enum ExportArea {
  /// Khung bao trọn mọi phần tử + lề, tỉ lệ 100%.
  content,

  /// Đúng vùng đang nhìn thấy, ở mức zoom hiện tại.
  viewport,
}

/// Xuất bảng ra PNG bằng PictureRecorder thuần Flutter (không cần package).
abstract final class PngExporter {
  static const double padding = 32;
  static const double pixelRatio = 2;

  /// Cạnh ảnh tối đa (px) — bảng quá lớn sẽ tự hạ độ phân giải.
  static const double maxSide = 8192;

  /// Trả về byte PNG, hoặc null nếu không có gì để xuất (bảng trống).
  static Future<Uint8List?> export({
    required List<CanvasElement> elements,
    required Camera camera,
    required BoardPalette palette,
    required BoardBackground background,
    required bool showIndices,
    ExportArea area = ExportArea.content,
  }) async {
    // Vùng cần xuất (tọa độ bảng) và tỉ lệ bảng → điểm logic.
    final Rect world;
    final double scale;
    if (area == ExportArea.viewport) {
      if (camera.viewport.isEmpty) return null;
      final tl = camera.toWorld(Offset.zero);
      final br = camera.toWorld(
          Offset(camera.viewport.width, camera.viewport.height));
      world = Rect.fromPoints(tl, br);
      scale = camera.scale;
    } else {
      final content = contentBounds(elements);
      if (content == null) return null;
      world = content.inflate(padding);
      scale = 1;
    }

    final logical = world.size * scale;
    final ratio = math.min(pixelRatio,
        maxSide / math.max(logical.width, logical.height));
    final width = (logical.width * ratio).ceil();
    final height = (logical.height * ratio).ceil();
    if (width <= 0 || height <= 0) return null;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(ratio);

    // Nền + lưới: camera tạm đặt góc vùng xuất về (0, 0).
    canvas.drawRect(Offset.zero & logical, Paint()..color = palette.background);
    final view = Camera()..setView(-world.topLeft * scale, scale);
    GridPainter(camera: view, background: background, color: palette.grid)
        .paint(canvas, logical);
    view.dispose();

    canvas
      ..translate(-world.left * scale, -world.top * scale)
      ..scale(scale);
    for (final e in elements) {
      final b = e.bounds;
      if (b.right < world.left ||
          b.left > world.right ||
          b.bottom < world.top ||
          b.top > world.bottom) {
        continue;
      }
      ElementRenderer.paintElement(canvas, e, palette,
          showIndices: showIndices);
    }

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

  /// Khung bao toàn bộ nội dung (tọa độ bảng), null nếu bảng trống.
  static Rect? contentBounds(List<CanvasElement> elements) {
    if (elements.isEmpty) return null;
    var l = double.infinity;
    var t = double.infinity;
    var r = double.negativeInfinity;
    var b = double.negativeInfinity;
    for (final e in elements) {
      final eb = e.bounds;
      l = math.min(l, eb.left);
      t = math.min(t, eb.top);
      r = math.max(r, eb.right);
      b = math.max(b, eb.bottom);
    }
    return Rect.fromLTRB(l, t, r, b);
  }
}
