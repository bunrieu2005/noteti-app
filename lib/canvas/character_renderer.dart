import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../character/character_geometry.dart';
import '../geometry/algebra_layout.dart';
import '../models/character_element.dart';
import '../models/text_node.dart';
import 'character_assets.dart';
import 'character_painter.dart';
import 'element_renderer.dart';

/// Vẽ [CharacterElement] trên trang: bong bóng thoại (nếu có) + nhân vật.
/// Nhân vật giữ màu riêng, không đổi theo theme (như sticker dán vở).
abstract final class CharacterRenderer {
  static const Color _paper = Color(0xFFFFFFFF);

  static void paint(Canvas canvas, CharacterElement e, {int? hiddenSlot}) {
    final l = CharacterLayout(e);
    if (e.hasBubble) {
      _bubble(canvas, e, l, hiddenSlot == CharacterElement.bubbleSlot);
    }
    final spec = hiddenSlot == CharacterElement.memeSlot
        ? e.spec.copyWith(memeText: '')
        : e.spec;
    final box = l.character;
    CharacterPainter.paint(
      canvas,
      spec,
      Rect.fromLTWH(box.x, box.y, box.w, box.h),
      image: CharacterAssets.instance.imageFor(e.spec),
    );
  }

  static void _bubble(
      Canvas canvas, CharacterElement e, CharacterLayout l, bool hideText) {
    final b = l.bubble;
    final body = Rect.fromLTWH(b.x, b.y, b.w, b.h);
    final sw = math.max(1.0, CharacterPainter.line * l.scale * 0.8);
    // Đuôi chỉ xuống đỉnh đầu nhân vật.
    final head = l.design((50, 8, 0, 0));
    final right = e.bubbleRight;
    // Gốc đuôi bám theo nhân vật, không trôi khi bong bóng giãn.
    final baseA = l.character.x + l.character.w * (right ? 0.46 : 0.411);
    final baseB = l.character.x + l.character.w * (right ? 0.589 : 0.54);
    final tip = Offset(
      head.x + (right ? 1 : -1) * l.character.w * 0.08,
      math.max(body.bottom + sw * 2, head.y - l.character.h * 0.02),
    );
    final tail = Path()
      ..moveTo(baseA, body.bottom - sw)
      ..quadraticBezierTo(
          (baseA + tip.dx) / 2, (body.bottom + tip.dy) / 2, tip.dx, tip.dy)
      ..quadraticBezierTo(
          (baseB + tip.dx) / 2, body.bottom, baseB, body.bottom - sw)
      ..close();
    final rr = RRect.fromRectAndRadius(
        body, Radius.circular(CharacterGeometry.bubbleHeight * 0.42 * l.scale));
    final shape = Path.combine(PathOperation.union, Path()..addRRect(rr), tail);
    canvas
      ..drawPath(shape.shift(Offset(sw * 0.4, sw * 0.8)),
          Paint()..color = const Color(0x22000000))
      ..drawPath(shape, Paint()..color = _paper)
      ..drawPath(
          shape,
          Paint()
            ..color = CharacterPainter.outline
            ..style = PaintingStyle.stroke
            ..strokeWidth = sw
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true);
    final text = e.bubble ?? '';
    if (hideText) return;
    final t = l.bubbleText;
    final empty = text.trim().isEmpty;
    // Bong bóng trống: dấu "…" mờ gợi ý gõ chữ.
    final shown = empty ? '…' : text;
    final fs = bubbleTextSize(e);
    final width = math.max(1.0, t.w);
    final color = CharacterPainter.outline.withValues(alpha: empty ? 0.35 : 1);
    var tp = _painter(shown, fs, e.bubbleFont, color: color)
      ..layout(maxWidth: width);
    if (tp.height > t.h + _slack * fs) {
      // Thu nhỏ hết mức vẫn chưa vừa → cắt bớt dòng.
      final lines = (t.h / (fs * CharacterGeometry.bubbleLineHeight)).floor();
      tp.dispose();
      tp = _painter(shown, fs, e.bubbleFont,
          color: color, maxLines: math.max(1, lines))
        ..layout(maxWidth: width);
    }
    tp
      ..paint(canvas, Offset(t.cx - tp.width / 2, t.cy - tp.height / 2))
      ..dispose();
  }

  static TextStyle bubbleStyle(double fontSize, TextFont font,
      {Color color = CharacterPainter.outline}) {
    final (family, fallback) = ElementRenderer.fontFamilyOf(font);
    return TextStyle(
      fontSize: fontSize,
      color: color,
      fontFamily: family,
      fontFamilyFallback: fallback,
      fontWeight: FontWeight.w600,
      height: CharacterGeometry.bubbleLineHeight,
    );
  }

  static TextPainter _painter(String s, double fontSize, TextFont font,
          {Color color = CharacterPainter.outline, int? maxLines}) =>
      TextPainter(
        text:
            TextSpan(text: s, style: bubbleStyle(fontSize, font, color: color)),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: maxLines,
        ellipsis: maxLines == null ? null : '…',
      );

  /// Phần chữ được lấn vào lề (× cỡ chữ): chiều cao dòng bị làm tròn.
  static const double _slack = 0.3;

  /// Cỡ chữ trong bong bóng: chuẩn, thu nhỏ dần nếu chữ vẫn chưa vừa.
  static double bubbleTextSize(CharacterElement e) {
    final l = CharacterLayout(e);
    final t = l.bubbleText;
    final text = e.bubble ?? '';
    var fs = l.bubbleFontSize;
    final least = fs * 0.6;
    while (fs > least) {
      final tp = _painter(text, fs, e.bubbleFont)
        ..layout(maxWidth: math.max(1, t.w));
      final fits = tp.height <= t.h + _slack * fs;
      tp.dispose();
      if (fits) break;
      fs *= 0.94;
    }
    return math.max(fs, least);
  }

  /// Bong bóng giãn theo [text]: rộng ra tới khi chữ còn 2 dòng, hết cỡ
  /// ngang mới cao thêm, dừng ở giới hạn. Nhân vật đứng yên; khung không
  /// rộng quá [maxFrame].
  static CharacterElement fitBubble(
      CharacterElement e, String text, TextFont font, double maxFrame) {
    const minW = CharacterGeometry.bubbleWidth;
    const minH = CharacterGeometry.bubbleHeight;
    // Đo phóng to 10 lần cho khớp mọi mức zoom.
    const k = 10.0;
    const pad = 2 * CharacterGeometry.bubblePadX + 1;
    final maxW = e.maxBubbleWidth(maxFrame);
    final tp = _painter(text, CharacterGeometry.bubbleFont * k, font);
    var w = minW;
    while (true) {
      tp.layout(maxWidth: (w - pad) * k);
      final fits = tp.computeLineMetrics().length <= 2 &&
          tp.minIntrinsicWidth <= (w - pad) * k;
      if (fits || w >= maxW) break;
      w = math.min(maxW, w + 8);
    }
    final h = (tp.height / k + 2 * CharacterGeometry.bubblePadY)
        .clamp(minH, CharacterGeometry.bubbleMaxHeight);
    tp.dispose();
    return e.withBubbleLayout(text, font, w, h);
  }
}
