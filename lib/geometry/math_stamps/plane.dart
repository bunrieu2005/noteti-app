import 'dart:math' as math;

import 'figure.dart';

// Nhóm 5: Hình phẳng & Đường Conic. Tọa độ vẽ (y hướng xuống).

const double _pi = math.pi;

/// Đỉnh đa giác đều [n] cạnh bán kính [r], đỉnh đầu ở trên cùng.
List<Vec> _regular(int n, double r) => [
      for (var i = 0; i < n; i++) Vec.polar(-_pi / 2 + 2 * _pi * i / n, r),
    ];

void _labelAll(Fig fig, List<String> names, List<Vec> points) {
  for (var i = 0; i < names.length; i++) {
    fig.label(names[i], points[i]);
  }
}

// ----- Cơ bản

StampFigure segmentMidpoint() {
  final fig = Fig(size: 240);
  const a = Vec(0, 0), b = Vec(6, 0);
  final m = a.mid(b);
  fig
    ..line(a, b)
    ..dot(a)
    ..dot(b)
    ..dot(m)
    ..ticks(a, m, 1)
    ..ticks(m, b, 1);
  for (final (n, p) in [('A', a), ('M', m), ('B', b)]) {
    fig.label(n, p, dir: const Vec(0, 1));
  }
  return fig.build();
}

StampFigure parallelLines() {
  final fig = Fig(size: 240);
  const a1 = Vec(0, 0), a2 = Vec(6, 0);
  const b1 = Vec(0, 2), b2 = Vec(6, 2);
  fig
    ..line(a1, a2)
    ..line(b1, b2)
    ..parallelMark(a1, a2)
    ..parallelMark(b1, b2)
    ..label('a', a2, dir: const Vec(1, 0))
    ..label('b', b2, dir: const Vec(1, 0));
  return fig.build();
}

StampFigure intersectingLines() {
  final fig = Fig(size: 220);
  const o = Vec(0, 0);
  final u = Vec.polar(-0.38), v = Vec.polar(0.62);
  fig
    ..line(-u * 3, u * 3)
    ..line(-v * 2.6, v * 2.6)
    ..angleArc(o, u, v * -1, aux: true)
    ..dot(o)
    ..label('O', o, dir: const Vec(0, 1))
    ..label('a', u * 3)
    ..label('b', -v * 2.6);
  return fig.build();
}

StampFigure perpendicularLines() {
  final fig = Fig(size: 200);
  const o = Vec(0, 0);
  fig
    ..line(const Vec(-2.6, 0), const Vec(2.6, 0))
    ..line(const Vec(0, -2.2), const Vec(0, 2.2))
    ..rightAngle(o, const Vec(1, 0), const Vec(0, -1), aux: false, size: 12)
    ..dot(o)
    ..label('O', o, dir: const Vec(-1, 1))
    ..label('a', const Vec(2.6, 0))
    ..label('b', const Vec(0, -2.2));
  return fig.build();
}

StampFigure _angle(double degrees) {
  final fig = Fig(size: 200);
  const o = Vec(0, 0);
  const x = Vec(4, 0);
  final y = Vec.polar(-degrees * _pi / 180, 3.6);
  fig
    ..line(o, x)
    ..line(o, y);
  if (degrees == 90) {
    fig.rightAngle(o, x, y, aux: false, size: 13);
  } else {
    fig.angleArc(o, x, y, radius: 22);
  }
  fig
    ..label('O', o)
    ..label('x', x)
    ..label('y', y);
  return fig.build();
}

StampFigure angleAcute() => _angle(50);
StampFigure angleRight() => _angle(90);
StampFigure angleObtuse() => _angle(130);

StampFigure trianglePlain() {
  final fig = Fig(size: 210);
  final pts = [const Vec(1.3, -3), const Vec(0, 0), const Vec(4.6, 0)];
  fig.polygon(pts);
  _labelAll(fig, ['A', 'B', 'C'], pts);
  return fig.build();
}

/// A trên-trái, B trên-phải, C dưới-phải, D dưới-trái.
List<Vec> _rect(double w, double h) =>
    [const Vec(0, 0), Vec(w, 0), Vec(w, h), Vec(0, h)];

StampFigure squarePlain() {
  final fig = Fig(size: 180);
  final p = _rect(3, 3);
  fig.polygon(p);
  for (var i = 0; i < 4; i++) {
    fig.rightAngle(p[i], p[(i + 1) % 4], p[(i + 3) % 4]);
  }
  for (var i = 0; i < 4; i++) {
    fig.ticks(p[i], p[(i + 1) % 4], 1);
  }
  _labelAll(fig, ['A', 'B', 'C', 'D'], p);
  return fig.build();
}

StampFigure rectanglePlain() {
  final fig = Fig(size: 220);
  final p = _rect(5, 3);
  fig.polygon(p);
  for (var i = 0; i < 4; i++) {
    fig.rightAngle(p[i], p[(i + 1) % 4], p[(i + 3) % 4]);
  }
  _labelAll(fig, ['A', 'B', 'C', 'D'], p);
  return fig.build();
}

StampFigure circlePlain() {
  final fig = Fig(size: 190);
  const o = Vec(0, 0);
  fig
    ..circle(o, 1)
    ..dot(o)
    ..label('O', o, dir: const Vec(0.5, -1));
  return fig.build();
}

StampFigure sector() {
  final fig = Fig(size: 200);
  const o = Vec(0, 0);
  const a0 = -0.35, a1 = -1.95; // A phải-trên, B trái-trên
  final a = Vec.polar(a0, 3), b = Vec.polar(a1, 3);
  fig
    ..line(o, a)
    ..line(o, b)
    ..arc(o, 3, 3, a1, a0 - a1)
    ..angleArc(o, a, b, aux: true)
    ..dot(o)
    ..label('O', o, dir: const Vec(0, 1))
    ..label('A', a)
    ..label('B', b);
  return fig.build();
}

StampFigure pentagonRegular() {
  final fig = Fig(size: 190);
  final p = _regular(5, 1);
  fig.polygon(p);
  for (var i = 0; i < 5; i++) {
    fig.ticks(p[i], p[(i + 1) % 5], 1);
  }
  _labelAll(fig, ['A', 'B', 'C', 'D', 'E'], p);
  return fig.build();
}

// ----- Chi tiết: đường tròn

StampFigure circleDetail() {
  final fig = Fig(size: 220);
  const o = Vec(0, 0);
  const a = Vec(-1, 0), b = Vec(1, 0);
  final c = Vec.polar(_pi - 0.75), d = Vec.polar(0.75); // dây cung dưới
  final h = c.mid(d);
  fig
    ..circle(o, 1)
    ..line(a, b)
    ..line(c, d)
    ..line(o, h, aux: true)
    ..rightAngle(h, o, d)
    ..ticks(c, h, 1)
    ..ticks(h, d, 1)
    ..dot(o)
    ..dot(h, aux: true)
    ..label('O', o, dir: const Vec(0, -1))
    ..label('A', a)
    ..label('B', b)
    ..label('C', c)
    ..label('D', d)
    ..label('H', h, dir: const Vec(-0.3, 1), aux: true)
    ..label('R', o.mid(b), dir: const Vec(0, -1), aux: true);
  return fig.build();
}

StampFigure circleTangents() {
  final fig = Fig(size: 240);
  const o = Vec(0, 0);
  const m = Vec(2.7, 0);
  final phi = math.acos(1 / m.x);
  final a = Vec.polar(-phi), b = Vec.polar(phi);
  fig
    ..circle(o, 1)
    ..line(m, a)
    ..line(m, b)
    ..line(o, a, aux: true)
    ..line(o, b, aux: true)
    ..line(o, m, dashed: true, aux: true)
    ..rightAngle(a, o, m)
    ..rightAngle(b, o, m)
    ..ticks(m, a, 1)
    ..ticks(m, b, 1)
    ..dot(o)
    ..label('O', o, dir: const Vec(-1, 0))
    ..label('M', m)
    ..label('A', a)
    ..label('B', b);
  return fig.build();
}

// ----- Chi tiết: tam giác

StampFigure triangleRight() {
  final fig = Fig(size: 210);
  const a = Vec(0, 0), b = Vec(0, -2.6), c = Vec(3.8, 0);
  // Chân đường cao từ A xuống BC.
  final u = (c - b).unit;
  final h = b + u * (a - b).dot(u);
  fig
    ..polygon([a, b, c])
    ..rightAngle(a, b, c, aux: false)
    ..line(a, h, aux: true)
    ..rightAngle(h, a, c)
    ..label('A', a)
    ..label('B', b)
    ..label('C', c)
    ..label('H', h, aux: true);
  return fig.build();
}

StampFigure triangleIsosceles() {
  final fig = Fig(size: 210);
  const a = Vec(0, -3), b = Vec(-1.7, 0), c = Vec(1.7, 0);
  const h = Vec(0, 0);
  fig
    ..polygon([a, b, c])
    ..ticks(a, b, 1, aux: false)
    ..ticks(a, c, 1, aux: false)
    ..line(a, h, aux: true)
    ..rightAngle(h, a, c)
    ..ticks(b, h, 2)
    ..ticks(h, c, 2)
    ..label('A', a)
    ..label('B', b)
    ..label('C', c)
    ..label('H', h, dir: const Vec(0, 1), aux: true);
  return fig.build();
}

StampFigure triangleEquilateral() {
  final fig = Fig(size: 210);
  final p = _regular(3, 1.8); // A trên, B dưới-phải, C dưới-trái
  final a = p[0], b = p[2], c = p[1];
  const g = Vec(0, 0);
  fig.polygon([a, b, c]);
  for (final (x, y) in [(a, b), (b, c), (c, a)]) {
    fig.ticks(x, y, 1, aux: false);
  }
  for (final (v, x, y) in [(a, b, c), (b, c, a), (c, a, b)]) {
    fig.line(v, x.mid(y), aux: true, dashed: true);
  }
  fig
    ..dot(g, aux: true)
    ..label('A', a)
    ..label('B', b)
    ..label('C', c)
    ..label('G', g, dir: const Vec(0.9, -0.6), aux: true);
  return fig.build();
}

// ----- Chi tiết: tứ giác, lục giác

/// Hai đường chéo AC, BD (đường phụ) cắt nhau tại O.
void _diagonals(Fig fig, List<Vec> p, {bool rightAngle = false}) {
  final o = p[0].mid(p[2]);
  fig
    ..line(p[0], p[2], aux: true)
    ..line(p[1], p[3], aux: true)
    ..dot(o, aux: true)
    ..label('O', o, aux: true);
  if (rightAngle) fig.rightAngle(o, p[1], p[2]);
}

StampFigure parallelogram() {
  final fig = Fig(size: 230);
  // A dưới-trái, B dưới-phải, C trên-phải, D trên-trái.
  final p = [
    const Vec(0, 0),
    const Vec(4, 0),
    const Vec(5.3, -2.4),
    const Vec(1.3, -2.4)
  ];
  fig
    ..polygon(p)
    ..parallelMark(p[0], p[1], aux: true)
    ..parallelMark(p[3], p[2], aux: true)
    ..parallelMark(p[0], p[3], count: 2, aux: true)
    ..parallelMark(p[1], p[2], count: 2, aux: true);
  _diagonals(fig, p);
  _labelAll(fig, ['A', 'B', 'C', 'D'], p);
  return fig.build();
}

StampFigure rhombus() {
  final fig = Fig(size: 220);
  final p = [
    const Vec(-2.2, 0),
    const Vec(0, -1.4),
    const Vec(2.2, 0),
    const Vec(0, 1.4)
  ];
  fig.polygon(p);
  for (var i = 0; i < 4; i++) {
    fig.ticks(p[i], p[(i + 1) % 4], 1, aux: false);
  }
  _diagonals(fig, p, rightAngle: true);
  _labelAll(fig, ['A', 'B', 'C', 'D'], p);
  return fig.build();
}

StampFigure trapezoidIsosceles() {
  final fig = Fig(size: 230);
  // A dưới-trái, B dưới-phải, C trên-phải, D trên-trái; AB ∥ CD.
  final p = [
    const Vec(-2.6, 0),
    const Vec(2.6, 0),
    const Vec(1.4, -2.3),
    const Vec(-1.4, -2.3)
  ];
  final h = Vec(p[3].x, 0);
  fig
    ..polygon(p)
    ..ticks(p[0], p[3], 1, aux: false)
    ..ticks(p[1], p[2], 1, aux: false)
    ..line(p[3], h, aux: true, dashed: true)
    ..rightAngle(h, p[3], p[1])
    ..label('H', h, dir: const Vec(0, 1), aux: true);
  _labelAll(fig, ['A', 'B', 'C', 'D'], p);
  return fig.build();
}

StampFigure trapezoidRight() {
  final fig = Fig(size: 230);
  // Vuông tại A, D: A dưới-trái, B dưới-phải, C trên-phải, D trên-trái.
  final p = [
    const Vec(0, 0),
    const Vec(4.4, 0),
    const Vec(2.7, -2.4),
    const Vec(0, -2.4)
  ];
  final h = Vec(p[2].x, 0);
  fig
    ..polygon(p)
    ..rightAngle(p[0], p[1], p[3], aux: false)
    ..rightAngle(p[3], p[0], p[2], aux: false)
    ..line(p[2], h, aux: true, dashed: true)
    ..rightAngle(h, p[2], p[1])
    ..label('H', h, dir: const Vec(0, 1), aux: true);
  _labelAll(fig, ['A', 'B', 'C', 'D'], p);
  return fig.build();
}

StampFigure hexagonRegular() {
  final fig = Fig(size: 200);
  const o = Vec(0, 0);
  // Cạnh trên nằm ngang: lệch nửa góc.
  final p = [for (var i = 0; i < 6; i++) Vec.polar(_pi + i * _pi / 3, 1)];
  fig.polygon(p);
  for (final v in p) {
    fig.line(o, v, aux: true, thin: true);
  }
  fig
    ..dot(o)
    ..label('O', o, dir: const Vec(0, -1));
  _labelAll(fig, ['A', 'B', 'C', 'D', 'E', 'F'], p);
  return fig.build();
}

// ----- Conic

StampFigure ellipseConic() {
  final fig = Fig(size: 240, pad: 34);
  const a = 2.2, b = 1.3;
  final c = math.sqrt(a * a - b * b);
  const o = Vec(0, 0);
  final f1 = Vec(-c, 0), f2 = Vec(c, 0);
  fig
    ..ellipse(o, a, b)
    ..line(const Vec(-a, 0), const Vec(a, 0), aux: true, dashed: true)
    ..line(const Vec(0, -b), const Vec(0, b), aux: true, dashed: true)
    // Kích thước trục lớn 2a (dưới) và trục bé 2b (phải).
    ..arrow(const Vec(-a, b + 0.42), const Vec(a, b + 0.42),
        aux: true, thin: true, both: true)
    ..line(const Vec(-a, 0.12), const Vec(-a, b + 0.55), aux: true, thin: true)
    ..line(const Vec(a, 0.12), const Vec(a, b + 0.55), aux: true, thin: true)
    ..label('2a', const Vec(0, b + 0.42), dir: const Vec(0, 1), aux: true)
    ..arrow(const Vec(a + 0.85, -b), const Vec(a + 0.85, b),
        aux: true, thin: true, both: true)
    ..line(const Vec(0.12, -b), const Vec(a + 0.98, -b), aux: true, thin: true)
    ..line(const Vec(0.12, b), const Vec(a + 0.98, b), aux: true, thin: true)
    ..label('2b', const Vec(a + 0.85, 0), dir: const Vec(1, 0), aux: true)
    ..dot(f1)
    ..dot(f2)
    ..dot(o)
    ..label('F₁', f1, dir: const Vec(0, -1))
    ..label('F₂', f2, dir: const Vec(0, -1))
    ..label('O', o, dir: const Vec(0.6, -1))
    ..label('A₁', const Vec(-a, 0), dir: const Vec(-1, -0.6))
    ..label('A₂', const Vec(a, 0), dir: const Vec(1, -0.6))
    ..label('B₁', const Vec(0, b), dir: const Vec(-0.8, -1))
    ..label('B₂', const Vec(0, -b), dir: const Vec(-0.8, -1));
  return fig.build();
}

StampFigure hyperbolaConic() {
  final fig = Fig(size: 250);
  const a = 1.0, b = 0.8;
  final c = math.sqrt(a * a + b * b);
  const um = 1.55;
  // Hai nhánh: x = ±a·cosh u, y = b·sinh u.
  for (final s in [1.0, -1.0]) {
    fig.curve((u) => Vec(s * a * _cosh(u), -b * _sinh(u)), -um, um, n: 72);
  }
  const xr = 2.9;
  fig
    // Tiệm cận y = ±(b/a)x.
    ..line(const Vec(-xr, xr * b / a), const Vec(xr, -xr * b / a),
        aux: true, dashed: true)
    ..line(const Vec(-xr, -xr * b / a), const Vec(xr, xr * b / a),
        aux: true, dashed: true)
    // Hình chữ nhật cơ sở.
    ..polygon([
      const Vec(-a, -b),
      const Vec(a, -b),
      const Vec(a, b),
      const Vec(-a, b)
    ], aux: true, thin: true)
    ..arrow(const Vec(-3.1, 0), const Vec(3.2, 0), aux: true, thin: true)
    ..arrow(const Vec(0, 2.3), const Vec(0, -2.4), aux: true, thin: true)
    ..dot(Vec(-c, 0))
    ..dot(Vec(c, 0))
    ..dot(const Vec(-a, 0))
    ..dot(const Vec(a, 0))
    ..label('F₁', Vec(-c, 0), dir: const Vec(-0.4, -1))
    ..label('F₂', Vec(c, 0), dir: const Vec(0.4, -1))
    ..label('A₁', const Vec(-a, 0), dir: const Vec(0.5, 1), scale: 0.85)
    ..label('A₂', const Vec(a, 0), dir: const Vec(-0.5, 1), scale: 0.85)
    ..label('O', const Vec(0, 0), dir: const Vec(-0.6, 1), scale: 0.85)
    ..label('x', const Vec(3.2, 0), dir: const Vec(0.3, 1), aux: true)
    ..label('y', const Vec(0, -2.4), dir: const Vec(-1, 0.2), aux: true);
  return fig.build();
}

StampFigure parabolaConic() {
  final fig = Fig(size: 230);
  const p = 1.0;
  const ym = 2.2;
  fig.curve((t) => Vec(t * t / (2 * p), -t), -ym, ym, n: 64);
  const f = Vec(p / 2, 0);
  fig
    ..line(const Vec(-p / 2, -ym), const Vec(-p / 2, ym),
        aux: true, dashed: true)
    ..arrow(const Vec(-1.2, 0), const Vec(3.0, 0), aux: true, thin: true)
    ..arrow(const Vec(0, 2.4), const Vec(0, -2.5), aux: true, thin: true)
    ..dot(f)
    ..dot(const Vec(0, 0))
    ..label('F', f, dir: const Vec(0.5, -1))
    ..label('O', const Vec(0, 0), dir: const Vec(-0.6, 1), scale: 0.85)
    ..label('Δ: x = −p/2', const Vec(-p / 2, ym),
        dir: const Vec(0.3, 1), aux: true, scale: 0.75)
    ..label('x', const Vec(3.0, 0), dir: const Vec(0.3, 1), aux: true)
    ..label('y', const Vec(0, -2.5), dir: const Vec(-1, 0.2), aux: true);
  return fig.build();
}

double _cosh(double x) => (math.exp(x) + math.exp(-x)) / 2;
double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;
