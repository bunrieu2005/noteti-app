/// Hình học của các đối tượng mô phỏng cấu trúc dữ liệu — Dart thuần.
///
/// Khung từng ô, vị trí mũi tên con trỏ, bấm trúng ô / con trỏ và hít
/// (snap) con trỏ vào tâm ô gần nhất.
library;

import 'dart:math' as math;

import '../models/sim/sim_array.dart';
import '../models/sim/sim_element.dart';
import '../models/sim/sim_graph.dart';
import '../models/sim/sim_linked_list.dart';
import '../models/sim/sim_matrix.dart';
import '../models/sim/sim_stack_queue.dart';
import '../models/sim/sim_var.dart';

/// Khung chữ nhật (đơn vị trang).
typedef SimBox = ({double x, double y, double width, double height});

/// Khung ô thứ [i] (mảng: chỉ số; bảng: r × cols + c; ngăn xếp: 0 = đáy;
/// hàng đợi: 0 = front; danh sách: phần data của node [i]).
SimBox simCellBox(SimElement e, int i) => switch (e) {
      SimArray a => (
          x: a.cellLeft + i * a.cell,
          y: a.cellTop,
          width: a.cell,
          height: a.cell
        ),
      SimMatrix m => (
          x: m.gridLeft + (i % m.cols) * m.cell,
          y: m.gridTop + (i ~/ m.cols) * m.cell,
          width: m.cell,
          height: m.cell
        ),
      SimStack st => (
          x: st.tubeLeft,
          y: st.tubeBottom - (i + 1) * st.slotHeight,
          width: st.slotWidth,
          height: st.slotHeight
        ),
      SimQueue q => (
          x: q.tubeLeft + i * q.slotWidth,
          y: q.tubeTop,
          width: q.slotWidth,
          height: q.slotHeight
        ),
      SimLinkedList l => (
          x: l.slot(i).left,
          y: l.slot(i).top,
          width: l.dataWidth,
          height: l.nodeHeight
        ),
      SimGraph g => (
          x: g.center(i).x - g.radius,
          y: g.center(i).y - g.radius,
          width: 2 * g.radius,
          height: 2 * g.radius
        ),
      SimVar v => (x: v.boxLeft, y: v.y, width: v.boxWidth, height: v.cell),
      _ => (x: e.x, y: e.y, width: 0, height: 0),
    };

/// Khung cả node [i] của danh sách (data + ô con trỏ).
SimBox listNodeBox(SimLinkedList l, int i) {
  final s = l.slot(i);
  return (x: s.left, y: s.top, width: l.nodeWidth, height: l.nodeHeight);
}

/// Số ô của đối tượng (0 nếu không có ô).
int simCellCount(SimElement e) => e.cellValues.length;

/// Ô dưới điểm (px, py), hoặc null.
int? simCellAt(SimElement e, double px, double py) {
  switch (e) {
    case SimArray a:
      if (py < a.cellTop || py > a.cellBottom) return null;
      if (px < a.cellLeft || px > a.cellRight) return null;
      return ((px - a.cellLeft) / a.cell).floor().clamp(0, a.length - 1);
    case SimMatrix m:
      if (px < m.gridLeft || py < m.gridTop) return null;
      if (px > m.x + m.width || py > m.y + m.height) return null;
      final c = ((px - m.gridLeft) / m.cell).floor().clamp(0, m.cols - 1);
      final r = ((py - m.gridTop) / m.cell).floor().clamp(0, m.rows - 1);
      return m.indexOf(r, c);
    case SimLinkedList l:
      for (var i = 0; i < l.length; i++) {
        if (_inside(listNodeBox(l, i), px, py)) return i;
      }
    case SimGraph g:
      return vertexAt(g, px, py);
    case SimStack() || SimQueue() || SimVar():
      for (var i = 0; i < simCellCount(e); i++) {
        if (_inside(simCellBox(e, i), px, py)) return i;
      }
  }
  return null;
}

bool _inside(SimBox b, double px, double py) =>
    px >= b.x && px <= b.x + b.width && py >= b.y && py <= b.y + b.height;

/// Ô mà con trỏ kéo tới hoành độ [px] sẽ hít vào (luôn trong 0..n−1).
int snapPointerIndex(SimArray a, double px) =>
    ((px - a.cellLeft) / a.cell).floor().clamp(0, a.length - 1);

/// Hình học một con trỏ: mũi tên từ ([x], [tailY]) tới ([x], [tipY]); nhãn
/// đặt tâm tại ([x], [labelY]).
typedef PointerShape = ({double x, double tipY, double tailY, double labelY});

/// Vị trí con trỏ [p] của mảng [a]. Nhiều con trỏ cùng ô, cùng phía → dàn
/// ngang quanh tâm ô để không đè nhau.
PointerShape pointerShape(SimArray a, SimPointer p) {
  final same = [
    for (final q in a.pointers)
      if (q.index == p.index && q.above == p.above) q.label,
  ];
  final k = same.indexOf(p.label);
  final spread = a.cell * 0.38;
  final x = a.cellCenterX(p.index) + (k - (same.length - 1) / 2) * spread;
  final band = a.pointerBand;
  if (p.above) {
    final top = a.y;
    return (
      x: x,
      tipY: top + band * 0.94,
      tailY: top + band * 0.5,
      labelY: top + band * 0.26,
    );
  }
  final top = a.cellBottom;
  return (
    x: x,
    tipY: top + band * 0.06,
    tailY: top + band * 0.5,
    labelY: top + band * 0.74,
  );
}

/// Con trỏ dưới điểm (px, py) (vùng mũi tên + nhãn), hoặc null.
/// Con trỏ thêm sau nằm trên → được ưu tiên.
String? pointerAt(SimArray a, double px, double py, {double tolerance = 0}) {
  final halfW = a.cell * 0.2 + tolerance;
  for (final p in a.pointers.reversed) {
    final s = pointerShape(a, p);
    final top = p.above ? a.y : a.cellBottom;
    if ((px - s.x).abs() <= halfW &&
        py >= top - tolerance &&
        py <= top + a.pointerBand + tolerance) {
      return p.label;
    }
  }
  return null;
}

// ---------------------------------------------------------------------------
// Cây / đồ thị.

/// Đỉnh dưới điểm (px, py) (trong bán kính + [tolerance]), hoặc null. Đỉnh
/// thêm sau nằm trên → được ưu tiên.
int? vertexAt(SimGraph g, double px, double py, {double tolerance = 0}) {
  final r = g.radius + tolerance;
  for (var i = g.vertices.length - 1; i >= 0; i--) {
    final c = g.center(i);
    final dx = px - c.x, dy = py - c.y;
    if (dx * dx + dy * dy <= r * r) return i;
  }
  return null;
}

/// Đoạn vẽ cạnh: từ ([x1], [y1]) tới ([x2], [y2]) (đã cắt ở mép đỉnh);
/// nhãn trọng số đặt tâm tại ([labelX], [labelY]).
typedef EdgeShape = ({
  double x1,
  double y1,
  double x2,
  double y2,
  double labelX,
  double labelY,
});

/// Hình học cạnh [k]. Đồ thị có hướng mà có cả cạnh ngược chiều → hai cạnh
/// tách song song sang hai bên để không đè nhau.
EdgeShape edgeShape(SimGraph g, int k) {
  final e = g.edges[k];
  final a = g.center(e.from), b = g.center(e.to);
  var dx = b.x - a.x, dy = b.y - a.y;
  final len = math.sqrt(dx * dx + dy * dy);
  if (len < 1e-6) {
    return (x1: a.x, y1: a.y, x2: b.x, y2: b.y, labelX: a.x, labelY: a.y);
  }
  dx /= len;
  dy /= len;
  // Pháp tuyến (bên trái hướng đi).
  final nx = -dy, ny = dx;
  final twin =
      g.directed && g.edges.any((o) => o.from == e.to && o.to == e.from);
  final shift = twin ? g.radius * 0.45 : 0.0;
  final r = g.radius;
  // Lệch song song → cắt ở mép đường tròn theo dây cung.
  final along = math.sqrt(math.max(0.0, r * r - shift * shift));
  final x1 = a.x + dx * along + nx * shift;
  final y1 = a.y + dy * along + ny * shift;
  final x2 = b.x - dx * along + nx * shift;
  final y2 = b.y - dy * along + ny * shift;
  final off = twin ? g.cell * 0.3 : g.cell * 0.22;
  return (
    x1: x1,
    y1: y1,
    x2: x2,
    y2: y2,
    labelX: (x1 + x2) / 2 + nx * off,
    labelY: (y1 + y2) / 2 + ny * off,
  );
}

/// Cạnh gần điểm (px, py) nhất trong khoảng [tolerance] (hoặc trúng nhãn
/// trọng số), hoặc null.
int? edgeAt(SimGraph g, double px, double py, {double? tolerance}) {
  final tol = tolerance ?? g.cell * 0.15;
  int? best;
  var bestD = double.infinity;
  for (var k = 0; k < g.edges.length; k++) {
    final s = edgeShape(g, k);
    var d = _segmentDistance(px, py, s.x1, s.y1, s.x2, s.y2);
    if (g.weighted) {
      final lx = px - s.labelX, ly = py - s.labelY;
      if (lx.abs() <= g.cell * 0.3 && ly.abs() <= g.cell * 0.22) d = 0;
    }
    if (d <= tol && d < bestD) {
      bestD = d;
      best = k;
    }
  }
  return best;
}

double _segmentDistance(
    double px, double py, double x1, double y1, double x2, double y2) {
  final dx = x2 - x1, dy = y2 - y1;
  final l2 = dx * dx + dy * dy;
  var t = l2 == 0 ? 0.0 : ((px - x1) * dx + (py - y1) * dy) / l2;
  t = t.clamp(0.0, 1.0);
  final cx = x1 + t * dx - px, cy = y1 + t * dy - py;
  return math.sqrt(cx * cx + cy * cy);
}

/// Vị trí tỉ lệ (fx, fy) cho tâm đỉnh tại điểm (px, py), kẹp sao cho cả
/// hình tròn nằm trong khung.
({double fx, double fy}) graphFraction(SimGraph g, double px, double py) {
  final r = g.radius;
  final mx = g.width > 2 * r ? r / g.width : 0.5;
  final my = g.height > 2 * r ? r / g.height : 0.5;
  return (
    fx: ((px - g.x) / g.width).clamp(mx, 1 - mx).toDouble(),
    fy: ((py - g.y) / g.height).clamp(my, 1 - my).toDouble(),
  );
}

/// Chỗ trống để thêm đỉnh mới: điểm trên lưới 5×4 xa các đỉnh hiện có nhất.
({double fx, double fy}) freeVertexSpot(SimGraph g) {
  var best = (fx: 0.5, fy: 0.5);
  var bestD = -1.0;
  for (var r = 0; r < 4; r++) {
    for (var c = 0; c < 5; c++) {
      final fx = 0.1 + c * 0.2, fy = 0.125 + r * 0.25;
      var d = double.infinity;
      for (final v in g.vertices) {
        final ddx = (v.fx - fx) * g.width, ddy = (v.fy - fy) * g.height;
        d = math.min(d, ddx * ddx + ddy * ddy);
      }
      if (d > bestD) {
        bestD = d;
        best = (fx: fx, fy: fy);
      }
    }
  }
  return best;
}
