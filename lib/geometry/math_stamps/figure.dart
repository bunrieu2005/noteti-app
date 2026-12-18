import 'dart:math' as math;

/// Vectơ 2D trong hệ tọa độ thiết kế của mẫu hình (trục y hướng xuống).
class Vec {
  const Vec(this.x, this.y);

  /// Điểm trên đường tròn đơn vị theo góc [angle] (radian, y hướng xuống:
  /// góc dương quay theo chiều kim đồng hồ trên màn hình).
  factory Vec.polar(double angle, [double r = 1]) =>
      Vec(r * math.cos(angle), r * math.sin(angle));

  static const Vec zero = Vec(0, 0);

  final double x;
  final double y;

  Vec operator +(Vec o) => Vec(x + o.x, y + o.y);
  Vec operator -(Vec o) => Vec(x - o.x, y - o.y);
  Vec operator -() => Vec(-x, -y);
  Vec operator *(double k) => Vec(x * k, y * k);
  Vec operator /(double k) => Vec(x / k, y / k);

  double dot(Vec o) => x * o.x + y * o.y;
  double cross(Vec o) => x * o.y - y * o.x;
  double get length => math.sqrt(x * x + y * y);
  double get angle => math.atan2(y, x);

  /// Vectơ đơn vị cùng hướng (vectơ 0 → giữ nguyên 0).
  Vec get unit {
    final l = length;
    return l == 0 ? this : this / l;
  }

  /// Quay 90° (trên màn hình y hướng xuống: quay theo chiều kim đồng hồ).
  Vec get perp => Vec(-y, x);

  Vec lerp(Vec o, double t) => Vec(x + (o.x - x) * t, y + (o.y - y) * t);
  Vec mid(Vec o) => lerp(o, 0.5);

  @override
  bool operator ==(Object other) =>
      other is Vec && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Vec(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)})';
}

/// Lớp hiển thị: nét chính luôn vẽ; đường phụ chỉ vẽ khi bật "Đường phụ".
enum StampLayer { main, construction }

/// Kiểu nét: liền (thấy), đứt (khuất), mảnh (lưới mờ).
enum StrokeKind { solid, dashed, thin }

/// Một đường (gấp khúc hoặc cung elip) đã ở tọa độ thiết kế.
sealed class FigPath {
  const FigPath(this.layer, this.kind);

  final StampLayer layer;
  final StrokeKind kind;

  /// Xấp xỉ bằng đường gấp khúc (đặt nhãn, kiểm thử).
  List<Vec> flatten();
}

class FigPolyline extends FigPath {
  const FigPolyline(this.points, super.layer, super.kind,
      {this.closed = false});

  final List<Vec> points;
  final bool closed;

  @override
  List<Vec> flatten() =>
      closed && points.length > 2 ? [...points, points.first] : points;
}

/// Cung elip tâm [center], bán trục [rx], [ry]: điểm(t) = tâm +
/// (rx·cos t, ry·sin t), t chạy từ [start] thêm [sweep] radian.
class FigArc extends FigPath {
  const FigArc(this.center, this.rx, this.ry, this.start, this.sweep,
      super.layer, super.kind);

  final Vec center;
  final double rx;
  final double ry;
  final double start;
  final double sweep;

  bool get isFull => sweep.abs() >= 2 * math.pi - 1e-9;

  Vec pointAt(double t) =>
      Vec(center.x + rx * math.cos(t), center.y + ry * math.sin(t));

  @override
  List<Vec> flatten() {
    final n = math.max(8, (sweep.abs() * math.max(rx, ry) / 3).ceil());
    return [for (var i = 0; i <= n; i++) pointAt(start + sweep * i / n)];
  }
}

/// Đa giác tô đặc (đầu mũi tên).
class FigFill {
  const FigFill(this.polygon, this.layer);

  final List<Vec> polygon;
  final StampLayer layer;
}

/// Chấm tròn đặc đánh dấu điểm.
class FigDot {
  const FigDot(this.center, this.radius, this.layer);

  final Vec center;
  final double radius;
  final StampLayer layer;
}

/// Nhãn chữ (tên đỉnh, độ dài, nội dung ô bảng...).
///
/// - [fixed] = true: tâm chữ đặt đúng tại [anchor] (ô bảng, chữ trong hình).
/// - ngược lại: chữ đặt lệch khỏi [anchor] theo hướng [dir] (nếu có) hoặc
///   hướng trống nhất quanh [anchor] (xem [placeLabels]).
class FigLabel {
  const FigLabel(
    this.text,
    this.anchor, {
    this.dir,
    this.fixed = false,
    this.scale = 1,
    this.layer = StampLayer.main,
  });

  final String text;
  final Vec anchor;
  final Vec? dir;
  final bool fixed;

  /// Hệ số cỡ chữ so với [StampFigure.labelFontSize].
  final double scale;

  /// Nhãn của đường phụ (h, r, H, M...) ẩn cùng đường phụ.
  final StampLayer layer;

  double get fontSize => StampFigure.labelFontSize * scale;

  /// Biến / độ dài (chữ thường như x, h, r, l, a...) in nghiêng như sách.
  bool get italic {
    if (text.isEmpty) return false;
    final c = text.codeUnitAt(0);
    return c >= 0x61 && c <= 0x7A; // a..z
  }
}

/// Mẫu hình đã dựng xong, ở tọa độ thiết kế [width] × [height] (đã gồm lề
/// chừa cho nhãn). Bất biến, dựng một lần cho mỗi mẫu.
class StampFigure {
  const StampFigure({
    required this.width,
    required this.height,
    required this.paths,
    required this.fills,
    required this.dots,
    required this.labels,
  });

  /// Cỡ chữ nhãn chuẩn (đơn vị thiết kế).
  static const double labelFontSize = 15;

  final double width;
  final double height;
  final List<FigPath> paths;
  final List<FigFill> fills;
  final List<FigDot> dots;
  final List<FigLabel> labels;

  double get aspect => width / height;

  /// Có nhãn chữ (để bật/tắt "Nhãn") hay không.
  bool get hasLabels => labels.isNotEmpty;

  /// Có lớp đường phụ (đường cao, ký hiệu góc vuông, vạch bằng nhau…) hay
  /// không.
  bool get hasConstruction =>
      paths.any((p) => p.layer == StampLayer.construction) ||
      fills.any((f) => f.layer == StampLayer.construction) ||
      dots.any((d) => d.layer == StampLayer.construction) ||
      labels.any((l) => l.layer == StampLayer.construction);

  /// Tâm khung bao của phần nét vẽ (không tính lề).
  Vec get center {
    var minX = double.infinity, minY = double.infinity;
    var maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (final p in paths) {
      for (final v in p.flatten()) {
        minX = math.min(minX, v.x);
        maxX = math.max(maxX, v.x);
        minY = math.min(minY, v.y);
        maxY = math.max(maxY, v.y);
      }
    }
    if (minX > maxX) return Vec(width / 2, height / 2);
    return Vec((minX + maxX) / 2, (minY + maxY) / 2);
  }
}

// ------------------------------------------------------------- Bộ dựng

/// Một mục trong bộ dựng: biết điểm dùng để tính khung và cách xuất ra
/// tọa độ thiết kế (sau khi co giãn).
abstract class _Item {
  void collect(void Function(Vec p) add);
  void emit(Vec Function(Vec p) map, _Out out);
}

class _Out {
  final List<FigPath> paths = <FigPath>[];
  final List<FigFill> fills = <FigFill>[];
  final List<FigDot> dots = <FigDot>[];
  final List<FigLabel> labels = <FigLabel>[];

  void line(List<Vec> pts, StampLayer layer, StrokeKind kind,
          {bool closed = false}) =>
      paths.add(FigPolyline(pts, layer, kind, closed: closed));
}

StampLayer _layer(bool aux) => aux ? StampLayer.construction : StampLayer.main;

StrokeKind _kind(bool dashed, bool thin) => thin
    ? StrokeKind.thin
    : dashed
        ? StrokeKind.dashed
        : StrokeKind.solid;

class _PolyItem implements _Item {
  _PolyItem(this.points, this.layer, this.kind, this.closed);

  final List<Vec> points;
  final StampLayer layer;
  final StrokeKind kind;
  final bool closed;

  @override
  void collect(void Function(Vec p) add) => points.forEach(add);

  @override
  void emit(Vec Function(Vec p) map, _Out out) =>
      out.line([for (final p in points) map(p)], layer, kind, closed: closed);
}

class _ArcItem implements _Item {
  _ArcItem(this.arc);

  final FigArc arc;

  @override
  void collect(void Function(Vec p) add) => arc.flatten().forEach(add);

  @override
  void emit(Vec Function(Vec p) map, _Out out) {
    final c = map(arc.center);
    // Co giãn đều → bán trục nhân cùng hệ số.
    final k = (map(arc.center + const Vec(1, 0)) - c).x;
    out.paths.add(FigArc(
        c, arc.rx * k, arc.ry * k, arc.start, arc.sweep, arc.layer, arc.kind));
  }
}

/// Trang trí có kích thước cố định theo đơn vị thiết kế (không co giãn
/// theo hình): ký hiệu góc vuông, vạch bằng nhau, đầu mũi tên, chấm...
class _DecoItem implements _Item {
  _DecoItem(this.anchors, this.build, {this.bounding = true});

  final List<Vec> anchors;
  final void Function(List<Vec> mapped, _Out out) build;

  /// Điểm neo có tính vào khung bao hay không.
  final bool bounding;

  @override
  void collect(void Function(Vec p) add) {
    if (bounding) anchors.forEach(add);
  }

  @override
  void emit(Vec Function(Vec p) map, _Out out) =>
      build([for (final a in anchors) map(a)], out);
}

/// Bộ dựng mẫu hình: nhận tọa độ "thô" tùy ý (y hướng xuống), rồi
/// [build] co giãn đều sao cho cạnh dài nhất của phần nét bằng [size] đơn vị
/// thiết kế và chừa lề [pad] cho nhãn.
///
/// Mọi kích thước trang trí (góc vuông, vạch, mũi tên, chấm, cung góc) tính
/// theo đơn vị thiết kế nên trông đều nhau ở mọi mẫu.
class Fig {
  Fig({this.size = 220, this.pad = 28});

  final double size;
  final double pad;
  final List<_Item> _items = <_Item>[];

  // Kích thước trang trí (đơn vị thiết kế).
  static const double rightAngleSize = 9;
  static const double tickHalf = 5;
  static const double tickGap = 3.5;
  static const double dotRadius = 2.6;
  static const double arrowLength = 10;
  static const double arrowHalfWidth = 3.8;
  static const double angleRadius = 17;

  // ----- Nét

  void line(Vec a, Vec b,
          {bool dashed = false, bool aux = false, bool thin = false}) =>
      poly([a, b], dashed: dashed, aux: aux, thin: thin);

  void poly(List<Vec> points,
      {bool closed = false,
      bool dashed = false,
      bool aux = false,
      bool thin = false}) {
    if (points.length < 2) return;
    _items.add(_PolyItem(
        List.unmodifiable(points), _layer(aux), _kind(dashed, thin), closed));
  }

  void polygon(List<Vec> points,
          {bool dashed = false, bool aux = false, bool thin = false}) =>
      poly(points, closed: true, dashed: dashed, aux: aux, thin: thin);

  /// Cung elip (xem [FigArc]).
  void arc(Vec c, double rx, double ry, double start, double sweep,
          {bool dashed = false, bool aux = false, bool thin = false}) =>
      _items.add(_ArcItem(
          FigArc(c, rx, ry, start, sweep, _layer(aux), _kind(dashed, thin))));

  void ellipse(Vec c, double rx, double ry,
          {bool dashed = false, bool aux = false, bool thin = false}) =>
      arc(c, rx, ry, 0, 2 * math.pi, dashed: dashed, aux: aux, thin: thin);

  void circle(Vec c, double r,
          {bool dashed = false, bool aux = false, bool thin = false}) =>
      ellipse(c, r, r, dashed: dashed, aux: aux, thin: thin);

  /// Đường cong y = f(x) hoặc tham số: lấy mẫu [n] điểm.
  void curve(Vec Function(double t) at, double t0, double t1,
      {int n = 64, bool dashed = false, bool aux = false, bool thin = false}) {
    poly([for (var i = 0; i <= n; i++) at(t0 + (t1 - t0) * i / n)],
        dashed: dashed, aux: aux, thin: thin);
  }

  // ----- Trang trí

  /// Đoạn [a]→[b] có đầu mũi tên tô đặc ở [b] (và ở [a] nếu [both]).
  void arrow(Vec a, Vec b,
      {bool aux = false,
      bool dashed = false,
      bool thin = false,
      bool both = false}) {
    final layer = _layer(aux);
    final kind = _kind(dashed, thin);
    _items.add(_DecoItem([a, b], (m, out) {
      var start = m[0];
      var end = m[1];
      final u = (end - start).unit;
      // Lùi thân mũi tên vào trong đầu nhọn để đầu tròn của nét không lòi ra.
      end = end - u * (arrowLength * 0.6);
      if (both) start = start + u * (arrowLength * 0.6);
      out.line([start, end], layer, kind);
      out.fills.add(FigFill(_head(m[1], u), layer));
      if (both) out.fills.add(FigFill(_head(m[0], -u), layer));
    }));
  }

  static List<Vec> _head(Vec tip, Vec u) {
    final n = u.perp * arrowHalfWidth;
    final base = tip - u * arrowLength;
    return [tip, base + n, base - n];
  }

  void dot(Vec p, {bool aux = false}) {
    final layer = _layer(aux);
    _items.add(_DecoItem(
        [p], (m, out) => out.dots.add(FigDot(m[0], dotRadius, layer))));
  }

  /// Ký hiệu góc vuông tại [v] giữa hai hướng v→[a] và v→[b] (trong hình
  /// chiếu 3D: hình bình hành theo hai hướng đó, đúng như sách giáo khoa).
  void rightAngle(Vec v, Vec a, Vec b,
      {bool aux = true, bool dashed = false, double size = rightAngleSize}) {
    final layer = _layer(aux);
    final kind = _kind(dashed, false);
    _items.add(_DecoItem([v, a, b], (m, out) {
      final ua = (m[1] - m[0]).unit * size;
      final ub = (m[2] - m[0]).unit * size;
      out.line([m[0] + ua, m[0] + ua + ub, m[0] + ub], layer, kind);
    }, bounding: false));
  }

  /// [count] vạch ngắn ở giữa đoạn [a][b] — ký hiệu các đoạn bằng nhau.
  void ticks(Vec a, Vec b, int count, {bool aux = true}) {
    final layer = _layer(aux);
    _items.add(_DecoItem([a, b], (m, out) {
      final u = (m[1] - m[0]).unit;
      final n = u.perp * tickHalf;
      final mid = m[0].mid(m[1]);
      for (var i = 0; i < count; i++) {
        final c = mid + u * ((i - (count - 1) / 2) * tickGap);
        out.line([c - n, c + n], layer, StrokeKind.solid);
      }
    }, bounding: false));
  }

  /// Ký hiệu song song (một hoặc hai mũi ">") ở giữa đoạn [a][b].
  void parallelMark(Vec a, Vec b, {int count = 1, bool aux = true}) {
    final layer = _layer(aux);
    _items.add(_DecoItem([a, b], (m, out) {
      final u = (m[1] - m[0]).unit;
      final n = u.perp * 4.5;
      final mid = m[0].mid(m[1]);
      for (var i = 0; i < count; i++) {
        final tip = mid + u * (i * 5 + 3);
        out.line(
            [tip - u * 5 + n, tip, tip - u * 5 - n], layer, StrokeKind.solid);
      }
    }, bounding: false));
  }

  /// Cung đánh dấu góc tại [v] giữa hai tia v→[a], v→[b] (góc nhỏ hơn
  /// 180°); [count] cung lồng nhau.
  void angleArc(Vec v, Vec a, Vec b,
      {bool aux = false, int count = 1, double radius = angleRadius}) {
    final layer = _layer(aux);
    _items.add(_DecoItem([v, a, b], (m, out) {
      final a0 = (m[1] - m[0]).angle;
      var sweep = (m[2] - m[0]).angle - a0;
      while (sweep > math.pi) {
        sweep -= 2 * math.pi;
      }
      while (sweep <= -math.pi) {
        sweep += 2 * math.pi;
      }
      for (var i = 0; i < count; i++) {
        final r = radius + i * 4;
        out.paths.add(FigArc(m[0], r, r, a0, sweep, layer, StrokeKind.solid));
      }
    }, bounding: false));
  }

  /// Gạch bỏ đoạn [a][b] trên trục số: các vạch xiên phía trên trục.
  void hatch(Vec a, Vec b, {double spacing = 7}) {
    _items.add(_DecoItem([a, b], (m, out) {
      final u = (m[1] - m[0]).unit;
      final len = (m[1] - m[0]).length;
      final up = -u.perp; // phía trên trục (trục nằm ngang, trái → phải)
      for (var d = spacing / 2; d <= len; d += spacing) {
        final p = m[0] + u * d;
        out.line([p, p + up * 9 + u * 6], StampLayer.main, StrokeKind.solid);
      }
    }, bounding: false));
  }

  /// Ngoặc trên trục số tại [p]: [square] = ngoặc vuông (lấy đầu mút),
  /// ngược lại ngoặc tròn (bỏ đầu mút); [opensRight] = phần được giữ nằm
  /// bên phải.
  void bracket(Vec p, {required bool opensRight, required bool square}) {
    _items.add(_DecoItem([p], (m, out) {
      final c = m[0];
      final s = opensRight ? 1.0 : -1.0;
      if (square) {
        out.line([
          c + Vec(5 * s, -10),
          c + const Vec(0, -10),
          c + const Vec(0, 10),
          c + Vec(5 * s, 10),
        ], StampLayer.main, StrokeKind.solid);
      } else {
        // Cung lõm về phía phần được giữ.
        final center = c + Vec(9 * s, 0);
        final start = opensRight ? math.pi * 0.72 : -math.pi * 0.28;
        out.paths.add(FigArc(center, 9, 12, start, math.pi * 0.56,
            StampLayer.main, StrokeKind.solid));
      }
    }, bounding: false));
  }

  /// Mũi tên nhỏ phía trên chữ cố định [text] (tên vectơ a⃗).
  void vectorName(String text, Vec at, {bool aux = false, double scale = 1}) {
    final layer = _layer(aux);
    _items.add(_DecoItem([at], (m, out) {
      final fs = StampFigure.labelFontSize * scale;
      out.labels
          .add(FigLabel(text, m[0], fixed: true, scale: scale, layer: layer));
      final half = math.max(5.0, text.length * fs * 0.3);
      final y = m[0].y - fs * 0.72;
      final a = Vec(m[0].x - half, y);
      final b = Vec(m[0].x + half, y);
      out.line([a, b - const Vec(3, 0)], layer, StrokeKind.solid);
      out.fills.add(
          FigFill([b, b + const Vec(-6, -2.6), b + const Vec(-6, 2.6)], layer));
    }, bounding: false));
  }

  // ----- Nhãn

  /// Nhãn tự đặt lệch khỏi nét tại [at] ([dir]: ép hướng đặt).
  void label(String text, Vec at,
      {Vec? dir, bool aux = false, double scale = 1}) {
    final layer = _layer(aux);
    _items.add(_DecoItem(
      [at],
      (m, out) => out.labels
          .add(FigLabel(text, m[0], dir: dir, scale: scale, layer: layer)),
      bounding: false,
    ));
  }

  /// Chữ đặt cố định, tâm tại [at] (ô bảng, chữ trong hình).
  void text(String text, Vec at, {bool aux = false, double scale = 1}) {
    final layer = _layer(aux);
    _items.add(_DecoItem(
      [at],
      (m, out) => out.labels
          .add(FigLabel(text, m[0], fixed: true, scale: scale, layer: layer)),
      bounding: false,
    ));
  }

  // ----- Dựng

  StampFigure build() {
    var minX = double.infinity, minY = double.infinity;
    var maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    void add(Vec p) {
      minX = math.min(minX, p.x);
      maxX = math.max(maxX, p.x);
      minY = math.min(minY, p.y);
      maxY = math.max(maxY, p.y);
    }

    for (final item in _items) {
      item.collect(add);
    }
    if (minX > maxX) {
      minX = minY = 0;
      maxX = maxY = 1;
    }
    final bw = maxX - minX;
    final bh = maxY - minY;
    final longest = math.max(bw, bh);
    final s = longest <= 0 ? 1.0 : size / longest;
    Vec map(Vec p) => Vec((p.x - minX) * s + pad, (p.y - minY) * s + pad);

    final out = _Out();
    for (final item in _items) {
      item.emit(map, out);
    }
    return StampFigure(
      width: bw * s + 2 * pad,
      height: bh * s + 2 * pad,
      paths: List.unmodifiable(out.paths),
      fills: List.unmodifiable(out.fills),
      dots: List.unmodifiable(out.dots),
      labels: List.unmodifiable(out.labels),
    );
  }
}

// ---------------------------------------------------------- Đặt nhãn

/// Kích thước khung chữ của một nhãn (đơn vị thiết kế).
typedef LabelSize = ({double width, double height});

/// Vị trí góc trên-trái của từng nhãn trong [figure] (cùng thứ tự với
/// [StampFigure.labels]), cho kích thước chữ đo được [sizes].
///
/// Nhãn tự do được đặt theo hướng "trống" nhất quanh điểm neo: lấy mẫu mọi
/// nét trong bán kính ~2 cỡ chữ, tìm khe góc rộng nhất giữa các nét và đặt
/// chữ trên tia phân giác của khe (ưu tiên nhẹ hướng ra ngoài hình), cách
/// điểm neo vừa đủ để khung chữ không chạm điểm đó.
List<Vec> placeLabels(StampFigure figure, List<LabelSize> sizes) {
  assert(sizes.length == figure.labels.length);
  final samples = <Vec>[];
  for (final p in figure.paths) {
    final pts = p.flatten();
    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[i];
      final b = pts[i + 1];
      final n = math.max(1, ((b - a).length / 2.5).ceil());
      for (var k = 0; k < n; k++) {
        samples.add(a.lerp(b, k / n));
      }
    }
    if (pts.isNotEmpty) samples.add(pts.last);
  }
  final center = figure.center;

  final result = List<Vec>.filled(figure.labels.length, Vec.zero);
  final placed = <_Box>[];
  // Chữ cố định và nhãn ép hướng đặt trước; nhãn tự do né cả chúng.
  final order = [
    for (var i = 0; i < figure.labels.length; i++)
      if (figure.labels[i].fixed || figure.labels[i].dir != null) i,
    for (var i = 0; i < figure.labels.length; i++)
      if (!figure.labels[i].fixed && figure.labels[i].dir == null) i,
  ];
  for (final i in order) {
    final l = figure.labels[i];
    final half = Vec(sizes[i].width / 2, sizes[i].height / 2);
    final Vec topLeft;
    if (l.fixed) {
      topLeft = l.anchor - half;
    } else if (l.dir != null) {
      topLeft = _offsetAlong(l, half, l.dir!.unit);
    } else {
      final candidates =
          labelDirections(l.anchor, samples, center, radius: l.fontSize * 1.9);
      bool free(Vec tl) => !placed.any((b) => b.overlaps(tl, half * 2));
      Vec? found;
      for (final d in candidates) {
        final tl = _offsetAlong(l, half, d);
        if (free(tl)) {
          found = tl;
          break;
        }
      }
      // Mọi khe đều đã có nhãn: thử 16 hướng (gần hướng tốt nhất trước),
      // rồi đẩy xa dần.
      if (found == null) {
        final best = candidates.first.angle;
        final dirs = [
          for (var k = 1; k < 16; k++)
            Vec.polar(best + (k.isOdd ? 1 : -1) * ((k + 1) ~/ 2) * math.pi / 8),
        ];
        outer:
        for (final extra in [1.0, 1.8, 2.6]) {
          for (final d in dirs) {
            final tl = _offsetAlong(l, half, d, extra: extra);
            if (free(tl)) {
              found = tl;
              break outer;
            }
          }
        }
      }
      topLeft = found ?? _offsetAlong(l, half, candidates.first);
    }
    result[i] = topLeft;
    placed.add(_Box(topLeft, half * 2));
  }
  return result;
}

/// Khung chữ đã đặt (góc trên-trái + kích thước).
class _Box {
  _Box(this.topLeft, this.size);

  final Vec topLeft;
  final Vec size;

  bool overlaps(Vec tl, Vec sz, {double margin = 1}) =>
      tl.x < topLeft.x + size.x + margin &&
      topLeft.x < tl.x + sz.x + margin &&
      tl.y < topLeft.y + size.y + margin &&
      topLeft.y < tl.y + sz.y + margin;
}

/// Góc trên-trái khung chữ (nửa kích thước [half]) đặt lệch khỏi điểm neo
/// theo hướng đơn vị [dir], vừa đủ để khung không chạm điểm neo ([extra]:
/// hệ số nới khe hở khi phải lùi xa tránh nhãn khác).
Vec _offsetAlong(FigLabel l, Vec half, Vec dir, {double extra = 1}) {
  final support = dir.x.abs() * half.x + dir.y.abs() * half.y;
  final c = l.anchor + dir * (support + l.fontSize * 0.28 * extra);
  return c - half;
}

/// Hướng (vectơ đơn vị) trống nhất quanh [anchor] — xem [labelDirections].
Vec labelDirection(Vec anchor, List<Vec> samples, Vec center,
        {double radius = 28}) =>
    labelDirections(anchor, samples, center, radius: radius).first;

/// Các hướng đặt nhãn quanh [anchor], tốt nhất trước: phân giác của các khe
/// góc giữa những điểm nét [samples] trong bán kính [radius] (khe rộng được
/// thêm 2 hướng lệch để còn đường lui khi trùng nhãn khác). Không có nét nào
/// gần → hướng ra xa [center] trước, rồi 8 hướng chính.
List<Vec> labelDirections(Vec anchor, List<Vec> samples, Vec center,
    {double radius = 28}) {
  final outward = (anchor - center).unit;
  final angles = <double>[];
  final r2 = radius * radius;
  for (final s in samples) {
    final d = s - anchor;
    final l2 = d.dot(d);
    if (l2 < 0.25 || l2 > r2) continue;
    angles.add(d.angle);
  }
  final scored = <(double, Vec)>[];
  if (angles.isEmpty) {
    final first = outward.length == 0 ? const Vec(0, -1) : outward;
    scored.add((10, first));
    for (var k = 0; k < 8; k++) {
      final d = Vec.polar(k * math.pi / 4);
      scored.add((d.dot(first), d));
    }
  } else {
    angles.sort();
    for (var i = 0; i < angles.length; i++) {
      final a = angles[i];
      final b = i + 1 < angles.length ? angles[i + 1] : angles[0] + 2 * math.pi;
      final gap = b - a;
      // Khe quá hẹp: chữ sẽ đè nét.
      if (gap < 0.35) continue;
      void add(double t, double penalty) {
        final d = Vec.polar(a + gap * t);
        // Ưu tiên khe rộng; khe gần bằng nhau → hướng ra ngoài hình.
        scored
            .add((math.min(gap, math.pi) + 0.45 * d.dot(outward) - penalty, d));
      }

      add(0.5, 0);
      if (gap > 1.6) {
        add(0.28, 0.35);
        add(0.72, 0.35);
      }
    }
    if (scored.isEmpty) {
      scored.add((0, outward.length == 0 ? const Vec(0, -1) : outward));
    }
  }
  scored.sort((x, y) => y.$1.compareTo(x.$1));
  return [for (final (_, d) in scored) d];
}
