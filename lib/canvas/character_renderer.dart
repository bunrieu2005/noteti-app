import 'dart:math' as math;

import 'package:flutter/painting.dart';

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
    final baseA = body.left + body.width * (right ? 0.5 : 0.36);
    final baseB = body.left + body.width * (right ? 0.64 : 0.5);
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
        body, Radius.circular(math.min(body.height, body.width) * 0.42));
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
    final inner = body.deflate(body.height * 0.12);
    if (text.trim().isEmpty) {
      // Bong bóng trống: dấu "…" mờ gợi ý gõ chữ.
      _text(canvas, '…', inner, l.bubbleFontSize,
          CharacterPainter.outline.withValues(alpha: 0.35));
      return;
    }
    _text(canvas, text, inner, l.bubbleFontSize, CharacterPainter.outline);
  }

  /// Chữ tay tối đa 2 dòng, thu nhỏ cho vừa khung.
  static void _text(
      Canvas canvas, String s, Rect box, double fontSize, Color color) {
    final (family, fallback) = ElementRenderer.fontFamilyOf(TextFont.hand);
    TextPainter build(double fs) => TextPainter(
          text: TextSpan(
            text: s,
            style: TextStyle(
              fontSize: fs,
              color: color,
              fontFamily: family,
              fontFamilyFallback: fallback,
              fontWeight: FontWeight.w600,
              height: 1.1,
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          maxLines: 2,
          ellipsis: '…',
        )..layout(maxWidth: math.max(1, box.width));
    var fs = fontSize;
    var tp = build(fs);
    while (fs > 7 && (tp.height > box.height || tp.didExceedMaxLines)) {
      fs *= 0.9;
      tp = build(fs);
    }
    tp.paint(canvas,
        Offset(box.center.dx - tp.width / 2, box.center.dy - tp.height / 2));
  }
}
