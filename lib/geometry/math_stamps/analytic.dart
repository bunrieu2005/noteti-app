import 'dart:math' as math;

import 'figure.dart';

// Nhóm 4: Tọa độ, Lượng giác, Tập hợp & Giải tích.
//
// Tọa độ toán học (y hướng lên) đổi sang tọa độ vẽ bằng [_m].

const double _pi = math.pi;

/// Điểm (x; y) theo trục toán học → tọa độ vẽ (y hướng xuống).
Vec _m(double x, double y) => Vec(x, -y);

// ----- Trục số

/// Trục số từ 0 tới 10 (mũi tên bên phải), hai mốc a = 3, b = 7.
Fig _numberLine() {
  final fig = Fig(size: 320, pad: 36);
  fig
    ..arrow(_m(0, 0), _m(10, 0))
    ..label('x', _m(10, 0), dir: const Vec(0.2, 1), scale: 0.9);
  return fig;
}

/// Nhãn mốc đặt dưới trục, tránh phần ngoặc (cao ±10 đơn vị thiết kế).
void _mark(Fig fig, String name, double x) =>
    fig.label(name, _m(x, -0.3), dir: const Vec(0, 1));

StampFigure numberLineOpen() {
  final fig = _numberLine()
    ..hatch(_m(0.2, 0), _m(3, 0))
    ..hatch(_m(7, 0), _m(9.2, 0))
    ..bracket(_m(3, 0), opensRight: true, square: false)
    ..bracket(_m(7, 0), opensRight: false, square: false);
  _mark(fig, 'a', 3);
  _mark(fig, 'b', 7);
  return fig.build();
}

StampFigure numberLineClosed() {
  final fig = _numberLine()
    ..hatch(_m(0.2, 0), _m(3, 0))
    ..hatch(_m(7, 0), _m(9.2, 0))
    ..bracket(_m(3, 0), opensRight: true, square: true)
    ..bracket(_m(7, 0), opensRight: false, square: true);
  _mark(fig, 'a', 3);
  _mark(fig, 'b', 7);
  return fig.build();
}

StampFigure numberLineHalfOpen() {
  final fig = _numberLine()
    ..hatch(_m(0.2, 0), _m(3, 0))
    ..hatch(_m(7, 0), _m(9.2, 0))
    ..bracket(_m(3, 0), opensRight: true, square: true)
    ..bracket(_m(7, 0), opensRight: false, square: false);
  _mark(fig, 'a', 3);
  _mark(fig, 'b', 7);
  return fig.build();
}

StampFigure numberLineRay() {
  final fig = _numberLine()
    ..hatch(_m(5, 0), _m(9.2, 0))
    ..bracket(_m(5, 0), opensRight: false, square: true);
  _mark(fig, 'a', 5);
  return fig.build();
}

// ----- Tập hợp

StampFigure venn2() {
  final fig = Fig(size: 240);
  fig
    ..polygon([_m(0, 0), _m(10, 0), _m(10, 6.4), _m(0, 6.4)])
    ..circle(_m(3.9, 3.2), 2.3)
    ..circle(_m(6.1, 3.2), 2.3)
    ..text('U', _m(0.55, 5.85))
    ..text('A', _m(1.7, 5.45))
    ..text('B', _m(8.3, 5.45))
    ..text('A ∩ B', _m(5, 3.2), aux: true, scale: 0.7);
  return fig.build();
}

// ----- Bảng xét dấu / biến thiên

StampFigure signTable() {
  final fig = Fig(size: 300, pad: 10);
  // Cột tiêu đề 0..2, nội dung 2..12; 2 hàng cao 1.
  fig
    ..polygon([_m(0, 0), _m(12, 0), _m(12, -2), _m(0, -2)])
    ..line(_m(2, 0), _m(2, -2))
    ..line(_m(0, -1), _m(12, -1))
    // Vạch dọc qua nghiệm ở hàng f(x).
    ..line(_m(7, -1), _m(7, -1.28), thin: true)
    ..line(_m(7, -1.72), _m(7, -2), thin: true)
    ..text('x', _m(1, -0.5))
    ..text('f(x)', _m(1, -1.5))
    ..text('−∞', _m(2.7, -0.5))
    ..text('x₀', _m(7, -0.5))
    ..text('+∞', _m(11.3, -0.5))
    ..text('+', _m(4.6, -1.5))
    ..text('0', _m(7, -1.5))
    ..text('−', _m(9.4, -1.5));
  return fig.build();
}

StampFigure variationTable() {
  final fig = Fig(size: 320, pad: 10);
  // Hàng x (0..−1), y' (−1..−2), y (−2..−4.4).
  const bottom = -4.4;
  const xs = [2.8, 5.6, 9.0, 11.6];
  fig
    ..polygon([_m(0, 0), _m(12.5, 0), _m(12.5, bottom), _m(0, bottom)])
    ..line(_m(2, 0), _m(2, bottom))
    ..line(_m(0, -1), _m(12.5, -1))
    ..line(_m(0, -2), _m(12.5, -2))
    ..text('x', _m(1, -0.5))
    ..text("y'", _m(1, -1.5))
    ..text('y', _m(1, -3.2))
    ..text('−∞', _m(xs[0], -0.5))
    ..text('x₁', _m(xs[1], -0.5))
    ..text('x₂', _m(xs[2], -0.5))
    ..text('+∞', _m(xs[3], -0.5))
    ..text('+', _m((xs[0] + xs[1]) / 2, -1.5))
    ..text('0', _m(xs[1], -1.5))
    ..text('−', _m((xs[1] + xs[2]) / 2, -1.5))
    ..text('0', _m(xs[2], -1.5))
    ..text('+', _m((xs[2] + xs[3]) / 2, -1.5))
    ..text('−∞', _m(xs[0], -4.0))
    ..text('CĐ', _m(xs[1], -2.4))
    ..text('CT', _m(xs[2], -4.0))
    ..text('+∞', _m(xs[3], -2.4))
    // ↗ ↘ ↗
    ..arrow(_m(xs[0] + 0.55, -3.75), _m(xs[1] - 0.55, -2.65))
    ..arrow(_m(xs[1] + 0.55, -2.65), _m(xs[2] - 0.55, -3.75))
    ..arrow(_m(xs[2] + 0.55, -3.75), _m(xs[3] - 0.55, -2.65));
  return fig.build();
}

// ----- Sơ đồ cây

StampFigure probabilityTree() {
  final fig = Fig(size: 300, pad: 16);
  const root = Vec(0, 3);
  const level1 = {'A': Vec(3.4, 1.3), 'Ā': Vec(3.4, 4.7)};
  const leaves = {
    'A': [('B', Vec(7.2, 0.4)), ('B̄', Vec(7.2, 2.2))],
    'Ā': [('B', Vec(7.2, 3.8)), ('B̄', Vec(7.2, 5.6))],
  };
  // Nhánh dừng cách chữ một chút để không đè chữ.
  void branch(Vec a, Vec b, {double startGap = 0, double endGap = 0.38}) {
    final u = (b - a).unit;
    fig.line(a + u * startGap, b - u * endGap);
  }

  fig.dot(root);
  for (final MapEntry(key: name, value: p) in level1.entries) {
    branch(root, p, startGap: 0.12);
    fig.text(name, p);
    for (final (leaf, q) in leaves[name]!) {
      branch(p, q, startGap: 0.38);
      fig.text(leaf, q);
    }
  }
  return fig.build();
}

// ----- Hệ trục

StampFigure axesSimple() {
  final fig = Fig(size: 200);
  fig
    ..arrow(_m(-1, 0), _m(4, 0))
    ..arrow(_m(0, -1), _m(0, 3.4))
    ..label('x', _m(4, 0), dir: const Vec(0.3, 1))
    ..label('y', _m(0, 3.4), dir: const Vec(-1, 0.3))
    ..label('O', _m(0, 0), dir: const Vec(-1, 1));
  return fig.build();
}

StampFigure axesFull() {
  final fig = Fig(size: 260);
  const xr = 4.6, yr = 3.4;
  // Lưới phụ mờ.
  for (var i = -4; i <= 4; i++) {
    if (i != 0) {
      fig.line(_m(i.toDouble(), -3), _m(i.toDouble(), 3),
          thin: true, aux: true);
    }
  }
  for (var j = -3; j <= 3; j++) {
    if (j != 0) {
      fig.line(_m(-4, j.toDouble()), _m(4, j.toDouble()),
          thin: true, aux: true);
    }
  }
  fig
    ..arrow(_m(-xr, 0), _m(xr, 0))
    ..arrow(_m(0, -yr), _m(0, yr));
  const tick = 0.09;
  for (var i = -4; i <= 4; i++) {
    if (i == 0) continue;
    final x = i.toDouble();
    fig
      ..line(_m(x, -tick), _m(x, tick))
      ..label(i < 0 ? '−${-i}' : '$i', _m(x, -tick),
          dir: const Vec(0, 1), scale: 0.7);
  }
  for (var j = -3; j <= 3; j++) {
    if (j == 0) continue;
    final y = j.toDouble();
    fig
      ..line(_m(-tick, y), _m(tick, y))
      ..label(j < 0 ? '−${-j}' : '$j', _m(-tick, y),
          dir: const Vec(-1, 0), scale: 0.7);
  }
  fig
    ..label('x', _m(xr, 0), dir: const Vec(0.2, -1))
    ..label('y', _m(0, yr), dir: const Vec(1, 0.2))
    ..label('O', _m(0, 0), dir: const Vec(-1, 1), scale: 0.8);
  return fig.build();
}

StampFigure axesOxyz() {
  final fig = Fig(size: 220);
  const o = Vec(0, 0);
  // Ox xiên xuống-trái (hướng về người xem), Oy ngang, Oz đứng.
  final ux = Vec.polar(_pi * 0.75); // (−0.71, 0.71): xuống-trái
  const uy = Vec(1, 0);
  const uz = Vec(0, -1);
  final x = ux * 2.1, y = uy * 3.0, z = uz * 2.6;
  fig
    ..arrow(o, x)
    ..arrow(o, y)
    ..arrow(o, z)
    // Phần âm của trục: nét đứt.
    ..line(o, -x * 0.45, dashed: true, aux: true)
    ..line(o, -y * 0.35, dashed: true, aux: true)
    ..line(o, -z * 0.35, dashed: true, aux: true)
    ..label('x', x, dir: const Vec(-1, 0.3))
    ..label('y', y, dir: const Vec(0.3, 1))
    ..label('z', z, dir: const Vec(-1, -0.2))
    ..label('O', o, dir: const Vec(0.6, 1));
  return fig.build();
}

// ----- Đường tròn lượng giác

StampFigure trigCircle() {
  final fig = Fig(size: 250, pad: 44);
  const o = Vec(0, 0);
  const r = 1.0;
  fig
    ..circle(o, r)
    ..arrow(_m(-1.35, 0), _m(1.4, 0))
    ..arrow(_m(0, -1.35), _m(0, 1.4))
    ..label('cos', _m(1.4, 0), dir: const Vec(0.25, 1), scale: 0.8)
    ..label('sin', _m(0, 1.4), dir: const Vec(1, 0.15), scale: 0.8)
    ..label('O', o, dir: const Vec(-1, 1), scale: 0.85);

  // Góc đặc biệt (bội của π/6 và π/4), nhãn đặt ra ngoài theo bán kính.
  const special = <(int, int, String)>[
    // (tử số, mẫu số, nhãn) của góc = tử·π/mẫu.
    (1, 6, 'π/6'), (1, 4, 'π/4'), (1, 3, 'π/3'), (1, 2, 'π/2'),
    (2, 3, '2π/3'), (3, 4, '3π/4'), (5, 6, '5π/6'), (1, 1, 'π'),
    (-1, 6, '−π/6'), (-1, 4, '−π/4'), (-1, 3, '−π/3'), (-1, 2, '−π/2'),
    (-2, 3, '−2π/3'), (-3, 4, '−3π/4'), (-5, 6, '−5π/6'),
  ];
  for (final (num, den, name) in special) {
    final a = num * _pi / den;
    final u = _m(math.cos(a), math.sin(a));
    final p = u * r;
    // Góc nằm trên trục (π/2, π, −π/2): lệch chéo để chữ không đè trục.
    final onAxis = num.abs() * 2 == den || den == 1;
    final dir = onAxis ? Vec(u.x - u.y * 0.85, u.y + u.x * 0.85) : u;
    fig
      ..line(u * (r - 0.05), u * (r + 0.05))
      ..label(name, p, dir: dir, scale: 0.68);
  }
  // Bán kính tới các góc góc phần tư thứ nhất (đường phụ).
  for (final den in [6, 4, 3]) {
    final a = _pi / den;
    fig
      ..line(o, _m(math.cos(a), math.sin(a)) * r, dashed: true, aux: true)
      ..dot(_m(math.cos(a), math.sin(a)) * r, aux: true);
  }
  // 4 điểm chính A(1;0), B(0;1), A′(−1;0), B′(0;−1): tên đặt phía trong
  // đường tròn, phía ngoài dành cho nhãn góc.
  const main = <(String, double, double, Vec)>[
    ('A', 1, 0, Vec(-1, 0.9)),
    ('B', 0, 1, Vec(0.8, 0.8)),
    ('A′', -1, 0, Vec(1, 0.9)),
    ('B′', 0, -1, Vec(0.8, -0.8)),
  ];
  for (final (name, x, y, dir) in main) {
    final p = _m(x, y);
    fig
      ..dot(p)
      ..label(name, p, dir: dir, scale: 0.8);
  }
  return fig.build();
}

// ----- Vectơ

StampFigure vectorAB() {
  final fig = Fig(size: 210);
  const a = Vec(0, 1.2);
  const b = Vec(4, -0.4);
  final u = (b - a).unit;
  final n = u.perp; // phía dưới-phải đoạn AB
  fig
    ..arrow(a, b)
    ..dot(a)
    ..label('A', a)
    ..label('B', b)
    ..vectorName('a', a.mid(b) - n * 0.42)
    // Độ dài: đường kích thước song song, hai đầu mũi tên.
    ..line(a + n * 0.12, a + n * 0.52, aux: true, thin: true)
    ..line(b + n * 0.12, b + n * 0.52, aux: true, thin: true)
    ..arrow(a + n * 0.42, b + n * 0.42, aux: true, both: true)
    ..text('|AB|', a.mid(b) + n * 0.72, aux: true, scale: 0.8);
  return fig.build();
}

StampFigure vectorSum() {
  final fig = Fig(size: 220);
  const a = Vec(0, 0);
  const b = Vec(3.6, 0);
  const d = Vec(1.3, -2.2);
  final c = b + d - a;
  fig
    ..arrow(a, b)
    ..arrow(a, d)
    ..arrow(a, c)
    ..line(b, c, dashed: true, aux: true)
    ..line(d, c, dashed: true, aux: true)
    ..dot(a)
    ..label('A', a)
    ..label('B', b)
    ..label('C', c)
    ..label('D', d)
    ..vectorName('a', a.mid(b) + const Vec(0, 0.42))
    ..vectorName('b', a.mid(d) + const Vec(-0.42, 0));
  return fig.build();
}
