import 'dart:math' as math;

import 'figure.dart';

// Nhóm "Hình cơ bản": hình phẳng trơn, KHÔNG nhãn, khung ôm sát hình (lề 0)
// → kéo từ góc này sang góc kia trên trang được đúng hình cỡ đó. Ký hiệu
// góc vuông / vạch bằng nhau là đường phụ (ẩn được bằng "Đường phụ").

const double _size = 160;

Fig _fig() => Fig(size: _size, pad: 0);

List<Vec> _regular(int n) => [
      for (var i = 0; i < n; i++)
        Vec.polar(-math.pi / 2 + 2 * math.pi * i / n),
    ];

StampFigure _polygon(List<Vec> p,
    {List<int> rightAngles = const [], List<(int, int)> equal = const []}) {
  final fig = _fig()..polygon(p);
  final n = p.length;
  for (final i in rightAngles) {
    fig.rightAngle(p[i], p[(i + 1) % n], p[(i + n - 1) % n]);
  }
  for (final (a, b) in equal) {
    fig.ticks(p[a], p[b], 1);
  }
  return fig.build();
}

StampFigure basicSquare() =>
    _polygon(const [Vec(0, 0), Vec(1, 0), Vec(1, 1), Vec(0, 1)]);

StampFigure basicRectangle() =>
    _polygon(const [Vec(0, 0), Vec(1.6, 0), Vec(1.6, 1), Vec(0, 1)]);

StampFigure basicCircle() => (_fig()..circle(Vec.zero, 1)).build();

StampFigure basicEllipse() => (_fig()..ellipse(Vec.zero, 1.5, 1)).build();

StampFigure basicTriangle() =>
    _polygon(const [Vec(0.45, 0), Vec(1.4, 1), Vec(0, 1)]);

/// Vuông tại góc dưới-trái.
StampFigure basicRightTriangle() =>
    _polygon(const [Vec(0, 0), Vec(1.4, 1), Vec(0, 1)], rightAngles: [2]);

StampFigure basicIsoscelesTriangle() => _polygon(
      const [Vec(0.5, 0), Vec(1, 1.3), Vec(0, 1.3)],
      equal: [(0, 1), (0, 2)],
    );

StampFigure basicEquilateralTriangle() => _polygon(
      [const Vec(0.5, 0), Vec(1, math.sqrt(3) / 2), Vec(0, math.sqrt(3) / 2)],
      equal: [(0, 1), (1, 2), (2, 0)],
    );

StampFigure basicTrapezoid() =>
    _polygon(const [Vec(0.35, 0), Vec(1.2, 0), Vec(1.6, 1), Vec(0, 1)]);

StampFigure basicIsoscelesTrapezoid() => _polygon(
      const [Vec(0.4, 0), Vec(1.2, 0), Vec(1.6, 1), Vec(0, 1)],
      equal: [(1, 2), (3, 0)],
    );

/// Vuông tại 2 góc bên trái.
StampFigure basicRightTrapezoid() => _polygon(
      const [Vec(0, 0), Vec(1.0, 0), Vec(1.6, 1), Vec(0, 1)],
      rightAngles: [0, 3],
    );

StampFigure basicParallelogram() =>
    _polygon(const [Vec(0.45, 0), Vec(1.65, 0), Vec(1.2, 1), Vec(0, 1)]);

/// Hình thoi dựng đứng (2 đường chéo dọc / ngang).
StampFigure basicRhombus() => _polygon(
      const [Vec(0.6, 0), Vec(1.2, 0.9), Vec(0.6, 1.8), Vec(0, 0.9)],
      equal: [(0, 1), (1, 2), (2, 3), (3, 0)],
    );

StampFigure basicPentagon() => _polygon(_regular(5));

StampFigure basicHexagon() => _polygon(_regular(6));
