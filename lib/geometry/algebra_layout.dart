/// Bố cục các đối tượng Đại số — Dart thuần, dùng chung cho vẽ, bấm, sửa.
///
/// Mọi kích thước tính lại từ khung hiện tại: kéo rộng / cao độc lập chỉ
/// dời vị trí; cỡ chữ lấy theo cạnh nhỏ của ô nên chữ không bị méo.
library;

import 'dart:math' as math;

import '../character/character_geometry.dart';
import '../character/character_spec.dart';
import '../models/algebra/algebra_element.dart';
import '../models/algebra/contingency_table.dart';
import '../models/algebra/dice_grid.dart';
import '../models/algebra/function_graph.dart';
import '../models/algebra/number_line.dart';
import '../models/algebra/prob_tree.dart';
import '../models/algebra/slot_box.dart';
import '../models/algebra/urn_model.dart';
import '../models/algebra/variation_table.dart';
import '../models/algebra/venn.dart';
import '../models/character_element.dart';

/// Hình chữ nhật (tọa độ trang).
class Box {
  const Box(this.x, this.y, this.w, this.h);

  factory Box.centered(double cx, double cy, double w, double h) =>
      Box(cx - w / 2, cy - h / 2, w, h);

  final double x;
  final double y;
  final double w;
  final double h;

  double get right => x + w;
  double get bottom => y + h;
  double get cx => x + w / 2;
  double get cy => y + h / 2;

  bool contains(double px, double py) =>
      px >= x && px <= x + w && py >= y && py <= y + h;

  Box deflate(double d) => Box(x + d, y + d, w - 2 * d, h - 2 * d);
}

/// Ô sửa được (bấm đúp): khung + cỡ chữ.
class AlgSlot {
  const AlgSlot(this.id, this.box, this.fontSize);
  final int id;
  final Box box;
  final double fontSize;
}

double _clamp(double v, double lo, double hi) =>
    v < lo ? lo : (v > hi ? hi : v);

// ------------------------------------------------------------- Chung

/// Các ô sửa được của [e] (chỉ ô có [AlgebraElement.slotValue] khác null).
List<AlgSlot> algebraSlots(AlgebraElement e) {
  final all = switch (e) {
    ProbTree t => TreeLayout(t).slots,
    ContingencyTable t => TableLayout(t).slots,
    VennDiagram v => VennLayout(v).slots,
    SlotBox s => SlotBoxLayout(s).slots,
    UrnModel u => UrnLayout(u).slots,
    VariationTable v => VariationLayout(v).slots,
    NumberLineElement n => NumberLineLayout(n).slots,
    CharacterElement c => CharacterLayout(c).slots,
    _ => const <AlgSlot>[],
  };
  return [
    for (final s in all)
      if (e.slotValue(s.id) != null) s,
  ];
}

/// Ô sửa dưới điểm, ưu tiên ô vẽ sau.
AlgSlot? algebraSlotAt(AlgebraElement e, double px, double py) {
  final slots = algebraSlots(e);
  for (var i = slots.length - 1; i >= 0; i--) {
    if (slots[i].box.contains(px, py)) return slots[i];
  }
  return null;
}

AlgSlot? algebraSlotById(AlgebraElement e, int id) {
  for (final s in algebraSlots(e)) {
    if (s.id == id) return s;
  }
  return null;
}

/// Vùng bấm 1 lần dưới điểm (tô / đổi trạng thái), null = không có.
int? algebraRegionAt(AlgebraElement e, double px, double py) => switch (e) {
      ProbTree t => TreeLayout(t).regionAt(px, py),
      ContingencyTable t => TableLayout(t).regionAt(px, py),
      VennDiagram v => VennLayout(v).regionAt(px, py),
      DiceGrid d => DiceLayout(d).regionAt(px, py),
      VariationTable v => VariationLayout(v).regionAt(px, py),
      NumberLineElement n => NumberLineLayout(n).regionAt(px, py),
      _ => null,
    };

/// Đối tượng có "kéo tô" (bấm-kéo quét nhiều ô) thay cho kéo di chuyển
/// khi bấm vào vùng.
bool algebraPaintable(AlgebraElement e) => e is DiceGrid;

// ------------------------------------------------------- Sơ đồ cây

class TreeLayout {
  TreeLayout(this.t) {
    const pad = 8.0;
    footer = t.auto ? _clamp(t.height * 0.12, 20, 40) : 0;
    final leaves = t.first.length * t.childCount;
    rowH = (t.height - 2 * pad - footer) / math.max(1, leaves);
    fontSize = _clamp(math.min(rowH * 0.5, t.width * 0.034), 9, 26);
    nodeW = fontSize * 2.8;
    nodeH = fontSize * 1.6;
    rootX = t.x + pad + fontSize * 0.4;
    x1 = t.x + t.width * 0.34;
    x2 = t.x + t.width * 0.64;
    top = t.y + pad;
  }

  final ProbTree t;
  late final double footer;
  late final double rowH;
  late final double fontSize;
  late final double nodeW;
  late final double nodeH;
  late final double rootX;
  late final double x1;
  late final double x2;
  late final double top;

  double leafY(int i, int j) => top + rowH * (i * t.childCount + j + 0.5);

  double firstY(int i) => (leafY(i, 0) + leafY(i, t.childCount - 1)) / 2;

  double get rootY => (firstY(0) + firstY(t.first.length - 1)) / 2;

  Box nodeBox(int i, [int? j]) => j == null
      ? Box.centered(x1, firstY(i), nodeW, nodeH)
      : Box.centered(x2, leafY(i, j), nodeW, nodeH);

  /// Đoạn cạnh vào nút (i[, j]) — từ mép phải nút cha tới mép trái nút con.
  (double, double, double, double) edge(int i, [int? j]) {
    if (j == null) {
      final b = nodeBox(i);
      return (rootX, rootY, b.x, b.cy);
    }
    final a = nodeBox(i), b = nodeBox(i, j);
    return (a.right, a.cy, b.x, b.cy);
  }

  /// Ô xác suất cạnh lệch ra phía ngoài (cạnh đi lên → phía trên, đi xuống
  /// → phía dưới) cho khỏi đè lên cạnh.
  Box probBox(int i, [int? j]) {
    final (ax, ay, bx, by) = edge(i, j);
    final w = fontSize * 3.8, h = fontSize * 1.4;
    final dx = bx - ax, dy = by - ay;
    final len = math.sqrt(dx * dx + dy * dy);
    final mx = (ax + bx) / 2, my = (ay + by) / 2;
    if (len < 1e-6) return Box.centered(mx, my - h, w, h);
    // Pháp tuyến hướng lên (cạnh đi lên / ngang) hoặc xuống (cạnh đi xuống).
    var nx = dy / len, ny = -dx / len; // hướng lên
    if (dy > rowH * 0.1) {
      nx = -nx;
      ny = -ny;
    }
    final off = nx.abs() * w / 2 + ny.abs() * h / 2 + fontSize * 0.15;
    return Box.centered(mx + nx * off, my + ny * off, w, h);
  }

  /// Ô ghi tích ở cuối lá.
  Box productBox(int i, int j) {
    final left = x2 + nodeW / 2 + fontSize * 0.5;
    return Box(left, leafY(i, j) - nodeH / 2, t.right - 8 - left, nodeH);
  }

  Box get footerBox =>
      Box(t.x + 8, t.bottom - footer, t.width - 16, footer - 4);

  List<AlgSlot> get slots => [
        for (var i = 0; i < t.first.length; i++) ...[
          AlgSlot(
              ProbTree.labelSlot(ProbTree.nodeKey(i)), nodeBox(i), fontSize),
          AlgSlot(ProbTree.probSlot(ProbTree.nodeKey(i)), probBox(i),
              fontSize * 0.9),
          for (var j = 0; j < t.childCount; j++) ...[
            AlgSlot(ProbTree.labelSlot(ProbTree.nodeKey(i, j)), nodeBox(i, j),
                fontSize),
            AlgSlot(ProbTree.probSlot(ProbTree.nodeKey(i, j)), probBox(i, j),
                fontSize * 0.9),
          ],
        ],
      ];

  /// Dải ngang của lá (từ nút tầng 1 sang phải) = đường đi gốc → lá.
  int? regionAt(double px, double py) {
    if (px < x1 - nodeW / 2 || px > t.right || py < top) return null;
    final k = ((py - top) / rowH).floor();
    if (k < 0 || k >= t.first.length * t.childCount) return null;
    return ProbTree.leafKey(k ~/ t.childCount, k % t.childCount);
  }
}

// -------------------------------------------------------- Bảng chéo

class TableLayout {
  TableLayout(this.t) {
    const pad = 4.0;
    unit = (t.width - 2 * pad) / 4.6;
    rowH = (t.height - 2 * pad) / 4;
    left = t.x + pad;
    top = t.y + pad;
    fontSize = _clamp(math.min(rowH * 0.42, unit * 0.24), 9, 28);
  }

  final ContingencyTable t;
  late final double unit;
  late final double rowH;
  late final double left;
  late final double top;
  late final double fontSize;

  /// Cột 0 (tên hàng) rộng 1.6 đơn vị, còn lại 1.
  double colX(int c) => c == 0 ? left : left + unit * (0.6 + c);
  double colW(int c) => c == 0 ? unit * 1.6 : unit;

  Box cell(int r, int c) => Box(colX(c), top + rowH * r, colW(c), rowH);

  List<AlgSlot> get slots => [
        for (var r = 0; r < 4; r++)
          for (var c = 0; c < 4; c++)
            AlgSlot(ContingencyTable.cellId(r, c), cell(r, c), fontSize),
      ];

  int? regionAt(double px, double py) {
    for (var r = 1; r < 4; r++) {
      for (var c = 1; c < 4; c++) {
        if (cell(r, c).contains(px, py)) return ContingencyTable.cellId(r, c);
      }
    }
    return null;
  }
}

// -------------------------------------------------------------- Venn

class VennCircle {
  const VennCircle(this.cx, this.cy, this.r);
  final double cx;
  final double cy;
  final double r;

  bool contains(double px, double py) =>
      (px - cx) * (px - cx) + (py - cy) * (py - cy) <= r * r;
}

class VennLayout {
  VennLayout(this.v) {
    const pad = 6.0;
    omega = Box(v.x + pad, v.y + pad, v.width - 2 * pad, v.height - 2 * pad);
    final probeR = math.min(omega.w, omega.h) / 3;
    fontSize = _clamp(probeR * 0.26, 10, 30);
    final inner = Box(omega.x + fontSize * 0.6, omega.y + fontSize * 1.3,
        omega.w - fontSize * 1.2, omega.h - fontSize * 1.9);
    final cx = inner.cx;
    if (v.sets == 2) {
      final r = math.min(inner.w * 0.92 / 3.2, inner.h * 0.92 / 2);
      circles = [
        VennCircle(cx - 0.6 * r, inner.cy, r),
        VennCircle(cx + 0.6 * r, inner.cy, r),
      ];
    } else {
      final r = math.min(inner.w * 0.92 / 3.1, inner.h * 0.92 / 2.95);
      final cy = inner.cy - 0.125 * r;
      circles = [
        VennCircle(cx - 0.55 * r, cy - 0.35 * r, r),
        VennCircle(cx + 0.55 * r, cy - 0.35 * r, r),
        VennCircle(cx, cy + 0.6 * r, r),
      ];
    }
  }

  final VennDiagram v;
  late final Box omega;
  late final double fontSize;
  late final List<VennCircle> circles;

  Box get universeBox =>
      Box(omega.x + 4, omega.y + 3, fontSize * 2.4, fontSize * 1.4);

  Box labelBox(int k) {
    final c = circles[k];
    final w = fontSize * 2.6, h = fontSize * 1.5;
    return switch (k) {
      0 => Box.centered(c.cx - c.r * 0.8, c.cy - c.r * 0.95, w, h),
      1 => Box.centered(c.cx + c.r * 0.8, c.cy - c.r * 0.95, w, h),
      _ => Box.centered(c.cx + c.r * 0.98, c.cy + c.r * 0.78, w, h),
    };
  }

  List<AlgSlot> get slots => [
        AlgSlot(VennDiagram.universeSlot, universeBox, fontSize),
        for (var k = 0; k < v.sets; k++) AlgSlot(k, labelBox(k), fontSize),
      ];

  /// Mặt nạ miền chứa điểm (0 = ngoài mọi tập), null = ngoài Ω.
  int? regionAt(double px, double py) {
    if (!omega.contains(px, py)) return null;
    var m = 0;
    for (var k = 0; k < v.sets; k++) {
      if (circles[k].contains(px, py)) m |= 1 << k;
    }
    return m;
  }

  /// Điểm đặt tên miền (để vẽ số đếm nếu cần) — tâm hình học gần đúng.
  (double, double) regionAnchor(int mask) {
    var sx = 0.0, sy = 0.0, n = 0;
    const steps = 24;
    for (var i = 0; i < steps; i++) {
      for (var j = 0; j < steps; j++) {
        final px = omega.x + omega.w * (i + 0.5) / steps;
        final py = omega.y + omega.h * (j + 0.5) / steps;
        if (regionAt(px, py) == mask) {
          sx += px;
          sy += py;
          n++;
        }
      }
    }
    return n == 0 ? (omega.cx, omega.cy) : (sx / n, sy / n);
  }
}

// ---------------------------------------------------------- Dãy ô

class SlotBoxLayout {
  SlotBoxLayout(this.s) {
    const padX = 20.0, padY = 6.0;
    cellW = (s.width - 2 * padX) / s.length;
    left = s.x + padX;
    final inner = s.height - 2 * padY;
    labelRow = Box(left, s.y + padY, cellW * s.length, inner * 0.2);
    boxRow = Box(left, labelRow.bottom, labelRow.w, inner * 0.4);
    countRow = Box(left, boxRow.bottom, labelRow.w, inner * 0.2);
    footer = Box(s.x + 8, countRow.bottom, s.width - 16, inner * 0.2);
    fontSize = _clamp(math.min(boxRow.h * 0.42, cellW * 0.32), 9, 30);
  }

  final SlotBox s;
  late final double cellW;
  late final double left;
  late final Box labelRow;
  late final Box boxRow;
  late final Box countRow;
  late final Box footer;
  late final double fontSize;

  Box labelBox(int i) => Box(left + cellW * i, labelRow.y, cellW, labelRow.h);

  Box valueBox(int i) {
    final w = math.min(cellW * 0.84, boxRow.h * 1.2);
    return Box.centered(left + cellW * (i + 0.5), boxRow.cy, w, boxRow.h * 0.9);
  }

  Box countBox(int i) => Box(left + cellW * i, countRow.y, cellW, countRow.h);

  List<AlgSlot> get slots => [
        for (var i = 0; i < s.length; i++) ...[
          AlgSlot(SlotBox.labelSlot(i), labelBox(i), fontSize * 0.75),
          AlgSlot(SlotBox.valueSlot(i), valueBox(i), fontSize),
          AlgSlot(SlotBox.countSlot(i), countBox(i), fontSize * 0.8),
        ],
      ];
}

// ------------------------------------------------------------ Hộp bi

class UrnLayout {
  UrnLayout(this.u) {
    const pad = 8.0;
    final gap = u.two ? u.width * 0.18 : 0.0;
    urnW = (u.width - 2 * pad - gap) / u.urnCount;
    final inner = u.height - 2 * pad;
    titleH = inner * 0.13;
    bodyH = inner * 0.5;
    legendH = inner - titleH - bodyH;
    fontSize = _clamp(math.min(legendH / 3 * 0.55, urnW * 0.09), 9, 24);
    xs = [for (var k = 0; k < u.urnCount; k++) u.x + pad + k * (urnW + gap)];
    top = u.y + pad;
  }

  final UrnModel u;
  late final double urnW;
  late final double titleH;
  late final double bodyH;
  late final double legendH;
  late final double fontSize;
  late final List<double> xs;
  late final double top;

  Box titleBox(int k) => Box(xs[k], top, urnW, titleH);

  /// Thân hộp (chữ U), hơi hẹp hơn cột.
  Box body(int k) => Box(xs[k] + urnW * 0.1, top + titleH, urnW * 0.8, bodyH);

  Box legendRow(int k, int c) =>
      Box(xs[k], top + titleH + bodyH + legendH / 3 * c, urnW, legendH / 3);

  /// Ô số bi: nửa phải hàng chú giải.
  Box countBox(int k, int c) {
    final row = legendRow(k, c);
    return Box(row.x + row.w * 0.55, row.y, row.w * 0.4, row.h);
  }

  /// Mũi tên chuyển bi (2 hộp): đoạn nối giữa 2 thân hộp.
  (double, double, double) get arrow {
    final a = body(0), b = body(1);
    return (a.right + urnW * 0.06, b.x - urnW * 0.06, a.cy);
  }

  Box get transferBox {
    final (x1, x2, y) = arrow;
    final w = math.max(x2 - x1 + urnW * 0.3, fontSize * 5);
    return Box.centered((x1 + x2) / 2, y - fontSize * 1.3, w, fontSize * 1.5);
  }

  List<AlgSlot> get slots => [
        for (var k = 0; k < u.urnCount; k++) ...[
          AlgSlot(UrnModel.titleSlot(k), titleBox(k), fontSize * 1.05),
          for (var c = 0; c < 3; c++)
            AlgSlot(UrnModel.countSlot(k, c), countBox(k, c), fontSize),
        ],
        if (u.two) AlgSlot(UrnModel.transferSlot, transferBox, fontSize * 0.9),
      ];

  /// Tâm & bán kính các bi xếp lưới trong thân hộp [k] ([n] bi).
  List<(double, double)> ballCenters(int k, int n, {required double radius}) {
    if (n <= 0) return const [];
    final b = body(k);
    final innerW = b.w - radius * 2;
    final step = radius * 2.3;
    final cols = math.max(1, (innerW / step).floor() + 1);
    final out = <(double, double)>[];
    for (var i = 0; i < n; i++) {
      final row = i ~/ cols, col = i % cols;
      // Xếp từ đáy lên.
      final cx = b.x + radius * 1.2 + col * step;
      final cy = b.bottom - radius * 1.4 - row * step;
      if (cy < b.y + radius || cx > b.x + radius + innerW + 1) break;
      out.add((cx, cy));
    }
    return out;
  }

  /// Bán kính bi cho [n] bi vừa thân hộp.
  double ballRadius(int n) {
    final b = body(0);
    if (n <= 0) return 0;
    final area = b.w * b.h * 0.55;
    final r = math.sqrt(area / (n * 5.3));
    return _clamp(r, 2.5, math.min(b.w, b.h) / 7);
  }
}

// --------------------------------------------------------- Xúc xắc

class DiceLayout {
  DiceLayout(this.d) {
    const pad = 6.0;
    footer = _clamp(d.height * 0.1, 22, 44);
    cw = (d.width - 2 * pad) / 7;
    ch = (d.height - 2 * pad - footer) / 7;
    left = d.x + pad;
    top = d.y + pad;
    fontSize = _clamp(math.min(ch * 0.32, cw * 0.24), 7, 22);
  }

  final DiceGrid d;
  late final double footer;
  late final double cw;
  late final double ch;
  late final double left;
  late final double top;
  late final double fontSize;

  /// Ô lưới hàng [r], cột [c] (0 = tiêu đề).
  Box grid(int r, int c) => Box(left + cw * c, top + ch * r, cw, ch);

  /// Ô kết quả (mặt i = r + 1, mặt j = c + 1).
  Box cell(int r, int c) => grid(r + 1, c + 1);

  Box get footerBox => Box(d.x + 6, top + ch * 7 + 2, d.width - 12, footer - 4);

  int? regionAt(double px, double py) {
    final c = ((px - left) / cw).floor() - 1;
    final r = ((py - top) / ch).floor() - 1;
    if (r < 0 || r > 5 || c < 0 || c > 5) return null;
    return DiceGrid.cellId(r, c);
  }
}

// ------------------------------------------------------------- Đồ thị

/// Bước vạch "đẹp" (1, 2, 5 × 10ᵏ) sao cho [range] có không quá [target]
/// khoảng.
double niceStep(double range, double target) {
  if (range <= 0 || target <= 0) return 1;
  final raw = range / target;
  final p = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  for (final m in const [1, 2, 5, 10]) {
    if (m * p >= raw) return m * p;
  }
  return 10 * p;
}

class GraphLayout {
  GraphLayout(this.g) {
    const pad = 6.0;
    plot = Box(g.x + pad, g.y + pad, g.width - 2 * pad, g.height - 2 * pad);
    fontSize = _clamp(math.min(g.width, g.height) * 0.036, 9, 18);
    final w = g.window;
    xMin = w.xMin;
    xMax = w.xMax;
    yMin = w.yMin;
    yMax = w.yMax;
    sx = plot.w / (xMax - xMin);
    sy = plot.h / (yMax - yMin);
    xStep = niceStep(xMax - xMin, _clamp(plot.w / (fontSize * 3.2), 2, 14));
    yStep = niceStep(yMax - yMin, _clamp(plot.h / (fontSize * 2.2), 2, 14));
  }

  final FunctionGraph g;
  late final Box plot;
  late final double fontSize;
  late final double xMin, xMax, yMin, yMax;
  late final double sx, sy;
  late final double xStep, yStep;

  double px(double x) => plot.x + (x - xMin) * sx;
  double py(double y) => plot.bottom - (y - yMin) * sy;

  static List<double> _ticks(double lo, double hi, double step) {
    final out = <double>[];
    final first = (lo / step).ceil();
    final last = (hi / step).floor();
    for (var k = first; k <= last && out.length < 200; k++) {
      final v = k * step;
      out.add(v.abs() < step * 1e-9 ? 0 : v);
    }
    return out;
  }

  List<double> get xTicks => _ticks(xMin, xMax, xStep);
  List<double> get yTicks => _ticks(yMin, yMax, yStep);

  /// Trục Ox / Oy có nằm trong khung không.
  bool get hasXAxis => yMin <= 0 && yMax >= 0;
  bool get hasYAxis => xMin <= 0 && xMax >= 0;

  /// Dòng chú thích thứ [k] (góc trên-trái).
  Box legend(int k) => Box(
      plot.x + fontSize * 0.4,
      plot.y + fontSize * 0.3 + k * fontSize * 1.5,
      plot.w * 0.7,
      fontSize * 1.4);
}

// ---------------------------------------------------- Bảng biến thiên

class VariationLayout {
  VariationLayout(this.t) {
    labelW = _clamp(t.width * 0.12, 34, 90);
    final units = t.rows == 3 ? 4.2 : 2.0;
    unit = t.height / units;
    colW = (t.width - labelW) / t.points;
    fontSize = _clamp(math.min(unit * 0.46, colW * 0.3), 9, 26);
  }

  final VariationTable t;
  late final double labelW;
  late final double unit;
  late final double colW;
  late final double fontSize;

  double rowY(int r) => t.y + unit * r;
  double rowH(int r) => r == 2 ? unit * 2.2 : unit;
  Box row(int r) => Box(t.x, rowY(r), t.width, rowH(r));
  Box labelBox(int r) => Box(t.x, rowY(r), labelW, rowH(r));

  double px(int i) => t.x + labelW + colW * (i + 0.5);

  Box xBox(int i) =>
      Box.centered(px(i), rowY(0) + unit / 2, colW * 0.92, unit * 0.9);

  /// Ô dấu k (chẵn = tại mốc, lẻ = trên khoảng).
  Box signBox(int k) {
    final cy = rowY(1) + unit / 2;
    if (k.isEven) return Box.centered(px(k ~/ 2), cy, colW * 0.4, unit * 0.9);
    final i = k ~/ 2;
    return Box.centered((px(i) + px(i + 1)) / 2, cy, colW * 0.55, unit * 0.9);
  }

  double get yBoxH => fontSize * 1.5;

  double _levelY(YLevel l) {
    final top = rowY(2), h = rowH(2);
    return switch (l) {
      YLevel.top => top + 3 + yBoxH / 2,
      YLevel.bottom => top + h - 3 - yBoxH / 2,
      YLevel.middle => top + h / 2,
    };
  }

  /// Ô giá trị y (bên phải nếu mốc ||).
  Box yBox(int i) {
    final brk = t.isBreak(i);
    final w = brk ? colW * 0.46 : colW * 0.9;
    final cx = brk ? px(i) + colW * 0.25 : px(i);
    return Box.centered(cx, _levelY(t.levelRight(i)), w, yBoxH);
  }

  /// Ô giới hạn trái tại mốc ||.
  Box yLeftBox(int i) => Box.centered(
      px(i) - colW * 0.25, _levelY(t.levelLeft(i)), colW * 0.46, yBoxH);

  /// Mũi tên trên khoảng k: (x1, y1, x2, y2), null nếu không vẽ.
  (double, double, double, double)? arrow(int k) {
    final dir = t.arrowOf(k);
    if (dir == null) return null;
    final a = yBox(k);
    final b = t.isBreak(k + 1) ? yLeftBox(k + 1) : yBox(k + 1);
    final gap = fontSize * 0.25;
    double ya(Box box, bool start) {
      if (dir == 0) return box.cy;
      final goingUp = dir == 1;
      // Đầu mũi tên lên: rời mép trên ô dưới, tới mép dưới ô trên.
      if (start) return goingUp ? box.y - gap : box.bottom + gap;
      return goingUp ? box.bottom + gap : box.y - gap;
    }

    final x1 = dir == 0 ? a.right : a.cx + math.min(a.w * 0.25, fontSize);
    final x2 = dir == 0 ? b.x : b.cx - math.min(b.w * 0.25, fontSize);
    return (x1, ya(a, true), x2, ya(b, false));
  }

  List<AlgSlot> get slots => [
        for (var r = 0; r < t.rows; r++)
          AlgSlot(
              VariationTable.labelSlot(r), labelBox(r).deflate(2), fontSize),
        for (var i = 0; i < t.points; i++)
          AlgSlot(VariationTable.xSlot(i), xBox(i), fontSize),
        if (t.rows == 3)
          for (var i = 0; i < t.points; i++) ...[
            AlgSlot(VariationTable.ySlot(i), yBox(i), fontSize),
            if (t.isBreak(i))
              AlgSlot(VariationTable.yLeftSlot(i), yLeftBox(i), fontSize),
          ],
      ];

  /// Vùng bấm: ô dấu trong hàng 2 (gần mốc → ô tại mốc, còn lại → khoảng).
  int? regionAt(double qx, double qy) {
    final r = row(1);
    if (!r.contains(qx, qy) || qx < t.x + labelW) return null;
    final u = (qx - px(0)) / colW;
    final i = u.round();
    if ((u - i).abs() < 0.2 && i >= 0 && i < t.points) {
      return VariationTable.signRegion(2 * i);
    }
    final k = u.floor();
    if (k < 0 || k >= t.points - 1) return null;
    return VariationTable.signRegion(2 * k + 1);
  }
}

// ------------------------------------------------------------- Trục số

class NumberLineLayout {
  NumberLineLayout(this.n) {
    const pad = 10.0;
    x0 = n.x + pad;
    x1 = n.right - pad;
    segW = (x1 - x0) / (n.points + 1);
    lineY = n.y + n.height * 0.42;
    fontSize = _clamp(math.min(n.height * 0.2, segW * 0.32), 10, 26);
  }

  final NumberLineElement n;
  late final double x0;
  late final double x1;
  late final double segW;
  late final double lineY;
  late final double fontSize;

  double px(int i) => x0 + segW * (i + 1);

  Box labelBox(int i) =>
      Box.centered(px(i), lineY + fontSize * 1.45, segW * 0.9, fontSize * 1.5);

  /// Đoạn k: (trái, phải) theo hoành độ trang.
  (double, double) segment(int k) => (
        k == 0 ? x0 : px(k - 1),
        k == n.points ? x1 - fontSize * 0.7 : px(k),
      );

  List<AlgSlot> get slots => [
        for (var i = 0; i < n.points; i++) AlgSlot(i, labelBox(i), fontSize),
      ];

  int? regionAt(double qx, double qy) {
    if (qy < n.y || qy > n.bottom || qx < x0 || qx > x1) return null;
    final u = (qx - x0) / segW;
    final r = u.round();
    if ((u - r).abs() < 0.22 && r >= 1 && r <= n.points) {
      return NumberLineElement.pointRegion(r - 1);
    }
    final k = u.floor().clamp(0, n.points);
    return NumberLineElement.segmentRegion(k);
  }
}

// ----------------------------------------------------------- Nhân vật

class CharacterLayout {
  CharacterLayout(this.c) {
    final ch = c.characterHeight;
    character = Box(c.characterX, c.bottom - ch, c.characterWidth, ch);
    scale = math.min(character.w / CharacterGeometry.width,
        character.h / CharacterGeometry.height);
    originX = character.cx - CharacterGeometry.width / 2 * scale;
    originY = character.bottom - CharacterGeometry.height * scale;
  }

  final CharacterElement c;

  /// Vùng nhân vật (không tính bong bóng).
  late final Box character;

  /// Đơn vị trang trên 1 đơn vị thiết kế, và gốc khung thiết kế.
  late final double scale;
  late final double originX;
  late final double originY;

  /// Đổi một khung trong không gian thiết kế sang tọa độ trang (tính cả lật).
  Box design((double, double, double, double) r) {
    final (x, y, w, h) = r;
    final dx = c.spec.flip ? CharacterGeometry.width - x - w : x;
    return Box(originX + dx * scale, originY + y * scale, w * scale, h * scale);
  }

  /// Thân bong bóng (phần trên khung, chừa chỗ cho đuôi).
  Box get bubble {
    final ux = character.w / CharacterGeometry.width;
    final uy = character.h / CharacterGeometry.height;
    return Box(character.x + c.bubbleLeft * ux, c.y, c.bubbleWidth * ux,
        c.bubbleHeight * uy);
  }

  /// Vùng chữ trong bong bóng.
  Box get bubbleText {
    final b = bubble;
    final px = CharacterGeometry.bubblePadX * scale;
    final py = CharacterGeometry.bubblePadY * scale;
    return Box(b.x + px, b.y + py, b.w - 2 * px, b.h - 2 * py);
  }

  /// Cỡ chữ chuẩn (chữ quá dài thì bộ vẽ thu nhỏ thêm).
  double get bubbleFontSize => CharacterGeometry.bubbleFont * scale;

  List<AlgSlot> get slots => [
        if (c.hasBubble)
          AlgSlot(CharacterElement.bubbleSlot, bubbleText, bubbleFontSize),
        if (c.spec.prop == Prop.memeBoard)
          AlgSlot(CharacterElement.memeSlot, design(CharacterGeometry.memeText),
              _memeFont),
      ];

  double get _memeFont =>
      _clamp(CharacterGeometry.memeText.$4 * scale * 0.42, 7, 40);
}
