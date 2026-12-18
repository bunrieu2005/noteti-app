/// Hình học của các đối tượng mô phỏng cấu trúc dữ liệu — Dart thuần.
///
/// Khung từng ô, vị trí mũi tên con trỏ, bấm trúng ô / con trỏ và hít
/// (snap) con trỏ vào tâm ô gần nhất.
library;

import '../models/sim/sim_array.dart';
import '../models/sim/sim_element.dart';
import '../models/sim/sim_matrix.dart';

/// Khung chữ nhật (đơn vị trang).
typedef SimBox = ({double x, double y, double width, double height});

/// Khung ô thứ [i] (mảng: chỉ số; bảng: r × cols + c).
SimBox simCellBox(SimElement e, int i) => switch (e) {
      SimArray a => (
          x: a.x + i * a.cell,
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
      _ => (x: e.x, y: e.y, width: 0, height: 0),
    };

/// Số ô của đối tượng (0 nếu không có ô).
int simCellCount(SimElement e) => switch (e) {
      SimArray a => a.length,
      SimMatrix m => m.rows * m.cols,
      _ => 0,
    };

/// Ô dưới điểm (px, py), hoặc null.
int? simCellAt(SimElement e, double px, double py) {
  switch (e) {
    case SimArray a:
      if (py < a.cellTop || py > a.cellBottom) return null;
      if (px < a.x || px > a.x + a.width) return null;
      return ((px - a.x) / a.cell).floor().clamp(0, a.length - 1);
    case SimMatrix m:
      if (px < m.gridLeft || py < m.gridTop) return null;
      if (px > m.x + m.width || py > m.y + m.height) return null;
      final c = ((px - m.gridLeft) / m.cell).floor().clamp(0, m.cols - 1);
      final r = ((py - m.gridTop) / m.cell).floor().clamp(0, m.rows - 1);
      return m.indexOf(r, c);
  }
  return null;
}

/// Ô mà con trỏ kéo tới hoành độ [px] sẽ hít vào (luôn trong 0..n−1).
int snapPointerIndex(SimArray a, double px) =>
    ((px - a.x) / a.cell).floor().clamp(0, a.length - 1);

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
