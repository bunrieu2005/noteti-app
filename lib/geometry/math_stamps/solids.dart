import 'dart:math' as math;

import 'figure.dart';
import 'solid3d.dart';

// Nhóm 1–3: hình chóp & tứ diện, lăng trụ & hình hộp, khối tròn xoay.
//
// Đa diện dựng bằng tọa độ 3D thật rồi chiếu xiên ([Oblique]); nét thấy /
// khuất do [Solid] tự tính. Khối tròn xoay dựng trực tiếp trên mặt phẳng
// bằng elip (đáy dẹt tỉ lệ [_flat]).

const double _pi = math.pi;

/// Tỉ lệ bán trục đứng / bán trục ngang của đường tròn đáy khi vẽ phối cảnh.
const double _flat = 0.3;

// ============================================================ Đa diện

/// Hình chóp đỉnh [apex] trên đáy đa giác lồi [base] (tên theo thứ tự vòng).
Solid _pyramid(Map<String, V3> points, List<String> base, String apex) {
  return Solid(points, [
    base,
    for (var i = 0; i < base.length; i++)
      [apex, base[i], base[(i + 1) % base.length]],
  ]);
}

/// Hình lăng trụ / chóp cụt: đáy dưới [bottom], đáy trên [top] (cùng thứ tự).
Solid _prism(Map<String, V3> points, List<String> bottom, List<String> top) {
  final n = bottom.length;
  return Solid(points, [
    bottom,
    top,
    for (var i = 0; i < n; i++)
      [bottom[i], bottom[(i + 1) % n], top[(i + 1) % n], top[i]],
  ]);
}

// ----- Đáy dùng chung

/// Đáy tam giác "thường": A trái-sau, B trước, C phải-sau (AC khuất).
const Map<String, V3> _tri = {
  'A': V3(0, 1.5, 0),
  'B': V3(0.8, 0, 0),
  'C': V3(1.75, 1.2, 0),
};

/// Đáy tam giác đều tâm O, đỉnh B ở phía trước.
Map<String, V3> _equilateral(double r, {double z = 0, String suffix = ''}) => {
      'A$suffix': V3(r * math.cos(5 * _pi / 6), r * math.sin(5 * _pi / 6), z),
      'B$suffix': V3(0, -r, z),
      'C$suffix': V3(r * math.cos(_pi / 6), r * math.sin(_pi / 6), z),
    };

/// Đáy hình vuông cạnh 2[h] tâm O: A trước-trái, B trước-phải, C sau-phải,
/// D sau-trái (D khuất).
Map<String, V3> _square(double h, {double z = 0, String suffix = ''}) => {
      'A$suffix': V3(-h, -h, z),
      'B$suffix': V3(h, -h, z),
      'C$suffix': V3(h, h, z),
      'D$suffix': V3(-h, h, z),
    };

const List<String> _abc = ['A', 'B', 'C'];
const List<String> _abcd = ['A', 'B', 'C', 'D'];

// ----- Nhóm 1: Hình chóp & Tứ diện

StampFigure tetraPlain() {
  final fig = Fig();
  final s = _pyramid({
    'B': _tri['A']!,
    'C': _tri['B']!,
    'D': _tri['C']!,
    'A': const V3(0.85, 0.85, 1.75),
  }, [
    'B',
    'C',
    'D'
  ], 'A');
  s.drawEdges(fig);
  s.labels(fig, ['A', 'B', 'C', 'D']);
  return fig.build();
}

StampFigure pyramid3Plain() {
  final fig = Fig();
  final s = _pyramid({..._tri, 'S': const V3(0.8, 0.85, 1.9)}, _abc, 'S');
  s.drawEdges(fig);
  s.labels(fig, ['S', ..._abc]);
  return fig.build();
}

StampFigure pyramid4Plain() {
  final fig = Fig();
  final s = _pyramid({
    'A': const V3(0, 0, 0),
    'B': const V3(1.6, 0, 0),
    'C': const V3(1.6, 1.4, 0),
    'D': const V3(0, 1.4, 0),
    'S': const V3(0.8, 0.7, 1.9),
  }, _abcd, 'S');
  s.drawEdges(fig);
  s.labels(fig, ['S', ..._abcd]);
  return fig.build();
}

StampFigure pyramid3Height() {
  final fig = Fig();
  const h = V3(0.8, 0.85, 0);
  final s =
      _pyramid({..._tri, 'S': h + const V3(0, 0, 1.9), 'H': h}, _abc, 'S');
  s.drawEdges(fig);
  s.segment(fig, 'S', 'H');
  s.segment(fig, 'H', 'B');
  s.rightAngle(fig, 'H', 'S', 'B');
  fig.dot(s.at('H'), aux: true);
  s.labels(fig, ['S', ..._abc]);
  s.labels(fig, ['H'], aux: true);
  return fig.build();
}

StampFigure pyramid3Regular() {
  final fig = Fig();
  final base = _equilateral(1.05);
  final h = V3.centroid(base.values);
  final m = base['B']!.mid(base['C']!);
  final s = _pyramid(
      {...base, 'S': h + const V3(0, 0, 1.9), 'H': h, 'M': m}, _abc, 'S');
  s.drawEdges(fig);
  s.segment(fig, 'A', 'M');
  s.segment(fig, 'S', 'M');
  s.segment(fig, 'S', 'H');
  s.rightAngle(fig, 'H', 'S', 'M');
  s.rightAngle(fig, 'M', 'S', 'C');
  fig.ticks(s.at('B'), s.at('M'), 1);
  fig.ticks(s.at('M'), s.at('C'), 1);
  fig.dot(s.at('H'), aux: true);
  fig.dot(s.at('M'), aux: true);
  s.labels(fig, ['S', ..._abc]);
  s.labels(fig, ['H', 'M'], aux: true);
  return fig.build();
}

StampFigure tetraRightAtO() {
  final fig = Fig();
  // O ở góc trước; OA sang trái, OB ra sau, OC lên trên.
  final s = Solid({
    'O': const V3(0, 0, 0),
    'A': const V3(-1.6, 0, 0),
    'B': const V3(0, 2.4, 0),
    'C': const V3(0, 0, 1.6),
  }, [
    ['O', 'A', 'B'],
    ['O', 'B', 'C'],
    ['O', 'C', 'A'],
    ['A', 'B', 'C'],
  ]);
  s.drawEdges(fig);
  s.rightAngle(fig, 'O', 'A', 'B');
  s.rightAngle(fig, 'O', 'B', 'C');
  s.rightAngle(fig, 'O', 'C', 'A');
  s.labels(fig, ['O', 'A', 'B', 'C']);
  return fig.build();
}

StampFigure pyramid4Parallelogram() {
  final fig = Fig();
  const a = V3(0, 0, 0);
  const c = V3(2.1, 1.3, 0);
  final o = a.mid(c);
  final s = _pyramid({
    'A': a,
    'B': const V3(1.5, 0, 0),
    'C': c,
    'D': const V3(0.6, 1.3, 0),
    'S': const V3(0.75, 0.55, 1.9),
    'O': o,
  }, _abcd, 'S');
  s.drawEdges(fig);
  s.segment(fig, 'A', 'C');
  s.segment(fig, 'B', 'D');
  s.segment(fig, 'S', 'O');
  fig.dot(s.at('O'), aux: true);
  s.labels(fig, ['S', ..._abcd]);
  s.labels(fig, ['O'], aux: true);
  return fig.build();
}

StampFigure pyramid4Regular() {
  final fig = Fig();
  final base = _square(0.85);
  final m = base['B']!.mid(base['C']!);
  final s = _pyramid({
    ...base,
    'S': const V3(0, 0, 1.9),
    'O': const V3(0, 0, 0),
    'M': m,
  }, _abcd, 'S');
  s.drawEdges(fig);
  s.segment(fig, 'A', 'C');
  s.segment(fig, 'B', 'D');
  s.segment(fig, 'S', 'O');
  s.segment(fig, 'O', 'M');
  s.segment(fig, 'S', 'M');
  s.rightAngle(fig, 'O', 'S', 'M');
  fig.dot(s.at('O'), aux: true);
  fig.dot(s.at('M'), aux: true);
  s.labels(fig, ['S', ..._abcd]);
  s.labels(fig, ['O', 'M'], aux: true);
  return fig.build();
}

StampFigure pyramid3SaPerp() {
  final fig = Fig();
  final s =
      _pyramid({..._tri, 'S': _tri['A']! + const V3(0, 0, 1.8)}, _abc, 'S');
  s.drawEdges(fig);
  s.rightAngle(fig, 'A', 'S', 'B');
  s.rightAngle(fig, 'A', 'S', 'C');
  s.labels(fig, ['S', ..._abc]);
  return fig.build();
}

Fig _pyramid4SaPerp(Map<String, V3> base) {
  final fig = Fig();
  final s =
      _pyramid({...base, 'S': base['A']! + const V3(0, 0, 1.8)}, _abcd, 'S');
  s.drawEdges(fig);
  s.rightAngle(fig, 'A', 'S', 'B');
  s.rightAngle(fig, 'A', 'S', 'D');
  s.labels(fig, ['S', ..._abcd]);
  return fig;
}

StampFigure pyramid4SaPerpSquare() {
  final fig = _pyramid4SaPerp(const {
    'A': V3(0, 0, 0),
    'B': V3(1.5, 0, 0),
    'C': V3(1.5, 1.5, 0),
    'D': V3(0, 1.5, 0),
  });
  return fig.build();
}

StampFigure pyramid4SaPerpRect() {
  final fig = _pyramid4SaPerp(const {
    'A': V3(0, 0, 0),
    'B': V3(2.1, 0, 0),
    'C': V3(2.1, 1.3, 0),
    'D': V3(0, 1.3, 0),
  });
  return fig.build();
}

StampFigure pyramid4SaPerpTrapezoid() {
  // Hình thang vuông tại A, B: AD ∥ BC, AB ⊥ AD, AD = 2BC.
  const base = {
    'A': V3(0, 0, 0),
    'B': V3(1.4, 0, 0),
    'C': V3(1.4, 1.05, 0),
    'D': V3(0, 2.1, 0),
  };
  final fig = Fig();
  final s =
      _pyramid({...base, 'S': base['A']! + const V3(0, 0, 1.8)}, _abcd, 'S');
  s.drawEdges(fig);
  s.rightAngle(fig, 'A', 'S', 'B');
  s.rightAngle(fig, 'A', 'S', 'D');
  s.rightAngle(fig, 'A', 'B', 'D');
  s.rightAngle(fig, 'B', 'A', 'C');
  s.labels(fig, ['S', ..._abcd]);
  return fig.build();
}

StampFigure frustum3() {
  final fig = Fig();
  final bottom = _equilateral(1.15);
  final top = _equilateral(0.6, z: 1.25, suffix: "'");
  final s = _prism(
      {...bottom, ...top, 'O': const V3(0, 0, 0), "O'": const V3(0, 0, 1.25)},
      _abc,
      const ["A'", "B'", "C'"]);
  s.drawEdges(fig);
  s.segment(fig, 'O', "O'");
  fig.dot(s.at('O'), aux: true);
  fig.dot(s.at("O'"), aux: true);
  s.labels(fig, [..._abc, "A'", "B'", "C'"]);
  s.labels(fig, ['O', "O'"], aux: true);
  return fig.build();
}

StampFigure frustum4() {
  final fig = Fig();
  final bottom = _square(0.95);
  final top = _square(0.48, z: 1.25, suffix: "'");
  final s = _prism(
      {...bottom, ...top, 'O': const V3(0, 0, 0), "O'": const V3(0, 0, 1.25)},
      _abcd,
      const ["A'", "B'", "C'", "D'"]);
  s.drawEdges(fig);
  s.segment(fig, 'O', "O'");
  fig.dot(s.at('O'), aux: true);
  fig.dot(s.at("O'"), aux: true);
  s.labels(fig, [..._abcd, "A'", "B'", "C'", "D'"]);
  s.labels(fig, ['O', "O'"], aux: true);
  return fig.build();
}

// ----- Nhóm 2: Lăng trụ & Hình hộp

const Map<String, V3> _prismBase = {
  'A': V3(0, 1.4, 0),
  'B': V3(0.85, 0, 0),
  'C': V3(1.95, 1.1, 0),
};

Map<String, V3> _lifted(Map<String, V3> base, V3 shift) => {
      for (final MapEntry(:key, :value) in base.entries) "$key'": value + shift,
    };

const List<String> _abcTop = ["A'", "B'", "C'"];
const List<String> _abcdTop = ["A'", "B'", "C'", "D'"];

StampFigure prism3Plain() {
  final fig = Fig();
  final s = _prism({..._prismBase, ..._lifted(_prismBase, const V3(0, 0, 1.7))},
      _abc, _abcTop);
  s.drawEdges(fig);
  s.labels(fig, [..._abc, ..._abcTop]);
  return fig.build();
}

StampFigure prism3Right() {
  final fig = Fig();
  final s = _prism({..._prismBase, ..._lifted(_prismBase, const V3(0, 0, 1.7))},
      _abc, _abcTop);
  s.drawEdges(fig);
  s.rightAngle(fig, 'A', "A'", 'B');
  s.rightAngle(fig, 'B', "B'", 'C');
  s.rightAngle(fig, 'C', "C'", 'B');
  s.labels(fig, [..._abc, ..._abcTop]);
  return fig.build();
}

StampFigure prism3Oblique() {
  final fig = Fig();
  const shift = V3(0.45, -0.25, 1.6);
  final h = _prismBase['A']! + const V3(0.45, -0.25, 0);
  final s = _prism(
      {..._prismBase, ..._lifted(_prismBase, shift), 'H': h}, _abc, _abcTop);
  s.drawEdges(fig);
  s.segment(fig, "A'", 'H');
  s.segment(fig, 'A', 'H');
  s.rightAngle(fig, 'H', "A'", 'A');
  fig.dot(s.at('H'), aux: true);
  s.labels(fig, [..._abc, ..._abcTop]);
  s.labels(fig, ['H'], aux: true);
  return fig.build();
}

Solid _box(double a, double b, double c) {
  final base = {
    'A': const V3(0, 0, 0),
    'B': V3(a, 0, 0),
    'C': V3(a, b, 0),
    'D': V3(0, b, 0),
  };
  return _prism({...base, ..._lifted(base, V3(0, 0, c))}, _abcd, _abcdTop);
}

StampFigure boxPlain() {
  final fig = Fig();
  final s = _box(2.1, 1.5, 1.35)..drawEdges(fig);
  s.labels(fig, [..._abcd, ..._abcdTop]);
  return fig.build();
}

StampFigure cubePlain() {
  final fig = Fig();
  final s = _box(1.6, 1.6, 1.6)..drawEdges(fig);
  s.labels(fig, [..._abcd, ..._abcdTop]);
  return fig.build();
}

StampFigure boxDiagonals() {
  final fig = Fig();
  final s = _box(2.1, 1.5, 1.35)..drawEdges(fig);
  s.segment(fig, 'A', "C'");
  s.segment(fig, 'B', "D'");
  s.labels(fig, [..._abcd, ..._abcdTop]);
  return fig.build();
}

StampFigure cubeFaceDiagonals() {
  final fig = Fig();
  final s = _box(1.6, 1.6, 1.6)..drawEdges(fig);
  s.segment(fig, "A'", "C'");
  s.segment(fig, 'A', "B'");
  for (final (a, b) in [('A', 'B'), ('B', 'C'), ('B', "B'")]) {
    fig.ticks(s.at(a), s.at(b), 1);
  }
  s.labels(fig, [..._abcd, ..._abcdTop]);
  return fig.build();
}

// ============================================================ Tròn xoay
//
// Tọa độ phẳng, y hướng xuống. Elip đáy: điểm(t) = tâm + (r·cos t,
// r·_flat·sin t); nửa t ∈ (0, π) là nửa TRƯỚC (thấy), (π, 2π) là nửa SAU.

/// Đáy elip có phần thấy là cung từ [visibleFrom] dài [visibleSweep].
void _base(Fig fig, Vec c, double r,
    {double visibleFrom = 0, double visibleSweep = _pi}) {
  final ry = r * _flat;
  fig
    ..arc(c, r, ry, visibleFrom, visibleSweep)
    ..arc(c, r, ry, visibleFrom + visibleSweep, 2 * _pi - visibleSweep,
        dashed: true);
}

Vec _onEllipse(Vec c, double r, double t) =>
    Vec(c.x + r * math.cos(t), c.y + r * _flat * math.sin(t));

/// Hình nón đỉnh S cao [h], đáy bán kính [r]: đường sinh biên tiếp xúc
/// elip đáy tại t = −α và π + α (α = asin(r·_flat / h)).
({Vec s, Vec o, double alpha}) _cone(Fig fig, double r, double h) {
  const o = Vec(0, 0);
  final s = Vec(0, -h);
  final alpha = math.asin(r * _flat / h);
  _base(fig, o, r, visibleFrom: -alpha, visibleSweep: _pi + 2 * alpha);
  fig
    ..line(s, _onEllipse(o, r, -alpha))
    ..line(s, _onEllipse(o, r, _pi + alpha));
  return (s: s, o: o, alpha: alpha);
}

StampFigure conePlain() {
  final fig = Fig();
  final c = _cone(fig, 1, 1.7);
  fig
    ..dot(c.o)
    ..label('S', c.s)
    ..label('O', c.o, dir: const Vec(-0.3, 1));
  return fig.build();
}

StampFigure coneDetail() {
  final fig = Fig();
  const r = 1.0;
  final c = _cone(fig, r, 1.7);
  // A ở nửa trước của đáy: đường sinh SA nằm trên mặt thấy, tách khỏi biên.
  final a = _onEllipse(c.o, r, 0.8);
  fig
    ..line(c.s, c.o, dashed: true, aux: true)
    ..line(c.o, a, dashed: true, aux: true)
    ..line(c.s, a, aux: true)
    ..rightAngle(c.o, c.s, a, dashed: true)
    ..dot(c.o)
    ..label('S', c.s)
    ..label('O', c.o, dir: const Vec(-0.6, 0.8))
    ..label('A', a, dir: const Vec(0.4, 1))
    ..label('h', c.s.mid(c.o), dir: const Vec(-1, 0), aux: true)
    ..label('r', c.o.mid(a), dir: const Vec(0, 1), aux: true)
    ..label('l', c.s.mid(a), dir: const Vec(1, -0.2), aux: true);
  return fig.build();
}

StampFigure frustumCone() {
  final fig = Fig();
  const r2 = 1.0, r1 = 0.55, h = 1.3;
  const o = Vec(0, 0);
  const o1 = Vec(0, -h);
  // Đường sinh biên: tiếp tuyến chung — cùng tham số t với nón đầy đủ.
  const apexH = h * r2 / (r2 - r1);
  final alpha = math.asin(r2 * _flat / apexH);
  _base(fig, o, r2, visibleFrom: -alpha, visibleSweep: _pi + 2 * alpha);
  fig.ellipse(o1, r1, r1 * _flat);
  for (final t in [-alpha, _pi + alpha]) {
    fig.line(_onEllipse(o1, r1, t), _onEllipse(o, r2, t));
  }
  final a = _onEllipse(o, r2, 0);
  final a1 = _onEllipse(o1, r1, 0);
  fig
    ..line(o, o1, dashed: true, aux: true)
    ..line(o, a, dashed: true, aux: true)
    ..line(o1, a1, aux: true)
    ..dot(o)
    ..dot(o1)
    ..label('O', o, dir: const Vec(-0.6, 0.8))
    ..label('O′', o1, dir: const Vec(-0.6, -0.8))
    ..label('h', o.mid(o1), dir: const Vec(-1, 0), aux: true)
    ..label('r₁', o1.mid(a1), dir: const Vec(0, -1), aux: true)
    ..label('r₂', o.mid(a), dir: const Vec(0, 1), aux: true);
  return fig.build();
}

/// Hình trụ bán kính [r], cao [h]: đáy trên thấy trọn, đáy dưới khuất nửa sau.
({Vec o, Vec o1}) _cylinder(Fig fig, double r, double h) {
  const o = Vec(0, 0);
  final o1 = Vec(0, -h);
  _base(fig, o, r);
  fig
    ..ellipse(o1, r, r * _flat)
    ..line(Vec(-r, 0), Vec(-r, -h))
    ..line(Vec(r, 0), Vec(r, -h));
  return (o: o, o1: o1);
}

StampFigure cylinderPlain() {
  final fig = Fig();
  final c = _cylinder(fig, 1, 1.8);
  fig
    ..dot(c.o)
    ..dot(c.o1)
    ..label('O', c.o, dir: const Vec(-0.6, 0.8))
    ..label('O′', c.o1, dir: const Vec(-0.6, -0.8));
  return fig.build();
}

StampFigure cylinderDetail() {
  final fig = Fig();
  const r = 1.0, h = 1.8;
  final c = _cylinder(fig, r, h);
  final a1 = _onEllipse(c.o1, r, 0);
  // Thiết diện qua trục: hình chữ nhật dựng trên một đường kính xiên.
  const t0 = _pi + 0.75;
  final p = _onEllipse(c.o, r, t0);
  final q = _onEllipse(c.o, r, t0 - _pi);
  final p1 = p + const Vec(0, -h);
  final q1 = q + const Vec(0, -h);
  fig
    ..polygon([p, q, q1, p1], dashed: true, aux: true)
    ..line(c.o, c.o1, dashed: true, aux: true)
    ..line(c.o1, a1, aux: true)
    ..dot(c.o)
    ..dot(c.o1)
    ..label('O', c.o, dir: const Vec(-0.2, 1))
    ..label('O′', c.o1, dir: const Vec(-0.2, -1))
    ..label('h', c.o.mid(c.o1), dir: const Vec(-1, 0), aux: true)
    ..label('r', c.o1.mid(a1), dir: const Vec(0, -1), aux: true);
  return fig.build();
}

StampFigure spherePlain() {
  final fig = Fig();
  const o = Vec(0, 0);
  fig.circle(o, 1);
  _base(fig, o, 1);
  fig
    ..dot(o)
    ..label('O', o, dir: const Vec(0.4, -1));
  return fig.build();
}

StampFigure hemisphere() {
  final fig = Fig();
  const o = Vec(0, 0);
  fig.arc(o, 1, 1, _pi, _pi); // vòm trên
  _base(fig, o, 1);
  fig
    ..line(o, const Vec(1, 0), dashed: true, aux: true)
    ..dot(o)
    ..label('O', o, dir: const Vec(-0.3, 1))
    ..label('R', const Vec(0.5, 0), dir: const Vec(0, -1), aux: true);
  return fig.build();
}

StampFigure sphereDetail() {
  final fig = Fig();
  const o = Vec(0, 0);
  fig.circle(o, 1);
  _base(fig, o, 1);
  final a = _onEllipse(o, 1, 0.45);
  fig
    ..line(o, a, dashed: true, aux: true)
    ..dot(o)
    ..label('O', o, dir: const Vec(-0.4, -1))
    ..label('R', o.mid(a), dir: const Vec(0.2, -1), aux: true);
  return fig.build();
}

StampFigure sphereSection() {
  final fig = Fig();
  const o = Vec(0, 0);
  const d = 0.48;
  final rr = math.sqrt(1 - d * d);
  const h = Vec(0, -d);
  fig.circle(o, 1);
  _base(fig, h, rr);
  final m = _onEllipse(h, rr, 0);
  fig
    ..line(o, h, dashed: true, aux: true)
    ..line(h, m, dashed: true, aux: true)
    ..line(o, m, dashed: true, aux: true)
    ..rightAngle(h, o, m, dashed: true)
    ..dot(o)
    ..dot(h)
    ..label('O', o, dir: const Vec(-0.3, 1))
    ..label('H', h, dir: const Vec(-0.5, -1))
    ..label('M', m, dir: const Vec(1, 0))
    ..label('d', o.mid(h), dir: const Vec(-1, 0), aux: true)
    ..label('r', h.mid(m), dir: const Vec(0, -1), aux: true)
    ..label('R', o.mid(m), dir: const Vec(0.4, 1), aux: true);
  return fig.build();
}
