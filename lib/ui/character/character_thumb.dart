import 'package:flutter/widgets.dart';

import '../../canvas/character_painter.dart';
import '../../character/character_spec.dart';

/// Vùng nhân vật hiện trên thẻ hình (không gian thiết kế 100 × 115).
enum ThumbFocus {
  full(Rect.fromLTWH(-3, -4, 106, 121)),
  head(Rect.fromLTWH(10, 0, 80, 63)),
  hair(Rect.fromLTWH(5, -1, 90, 80)),
  top(Rect.fromLTWH(12, 48, 76, 43), headless: true),
  bottom(Rect.fromLTWH(15, 69, 70, 47), headless: true),
  feet(Rect.fromLTWH(24, 87, 52, 30), headless: true),
  prop(Rect.fromLTWH(5, 38, 92, 72));

  const ThumbFocus(this.crop, {this.headless = false});

  final Rect crop;

  /// Bỏ đầu để thấy trọn áo / quần.
  final bool headless;
}

/// Hình thu nhỏ của [spec], vẽ thẳng bằng [CharacterPainter] — không tạo
/// ảnh trung gian. [RepaintBoundary] giữ lớp vẽ nên cuộn lưới không vẽ lại.
class CharacterThumb extends StatelessWidget {
  const CharacterThumb(this.spec, {super.key, this.focus = ThumbFocus.full});

  final CharacterSpec spec;
  final ThumbFocus focus;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _ThumbPainter(spec, focus),
        ),
      );
}

class _ThumbPainter extends CustomPainter {
  const _ThumbPainter(this.spec, this.focus);

  final CharacterSpec spec;
  final ThumbFocus focus;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    CharacterPainter.paintCrop(canvas, spec, focus.crop, size,
        headless: focus.headless);
  }

  @override
  bool shouldRepaint(_ThumbPainter old) =>
      old.spec != spec || old.focus != focus;
}
