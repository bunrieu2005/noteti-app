import 'dart:math' as math;

import 'figure.dart';

/// Vectơ 3D: x sang phải, y hướng ra sau (vào trong trang), z hướng lên.
class V3 {
  const V3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double k) => V3(x * k, y * k, z * k);
  V3 operator /(double k) => V3(x / k, y / k, z / k);

  double dot(V3 o) => x * o.x + y * o.y + z * o.z;
  V3 cross(V3 o) => V3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get length => math.sqrt(dot(this));

  V3 lerp(V3 o, double t) => this + (o - this) * t;
  V3 mid(V3 o) => lerp(o, 0.5);

  /// Trọng tâm các điểm.
  static V3 centroid(Iterable<V3> points) {
    var s = const V3(0, 0, 0);
    var n = 0;
    for (final p in points) {
      s = s + p;
      n++;
    }
    return n == 0 ? s : s / n.toDouble();
  }
}

/// Phép chiếu song song xiên kiểu sách giáo khoa: trục sâu (y) vẽ xiên lên
/// phải góc [angle], rút ngắn còn [k]. Người xem nhìn từ phía trước, bên
/// phải, hơi cao → thấy mặt trước, mặt trên và mặt phải.
class Oblique {
  const Oblique({this.k = 0.5, this.angle = math.pi / 4});

  final double k;
  final double angle;

  /// Tọa độ màn hình (y hướng xuống).
  Vec project(V3 p) =>
      Vec(p.x + k * p.y * math.cos(angle), -p.z - k * p.y * math.sin(angle));

  /// Hướng từ vật về phía người xem. Mọi điểm trên đường thẳng song song
  /// hướng này có cùng hình chiếu.
  V3 get towardViewer => V3(k * math.cos(angle), -1, k * math.sin(angle));
}

/// Khối đa diện LỒI với các điểm đặt tên: tự xác định mặt thấy / khuất để
/// vẽ cạnh khuất bằng nét đứt — đúng quy ước hình học không gian.
///
/// [points] có thể chứa thêm điểm phụ (trung điểm M, chân đường cao H...)
/// không thuộc mặt nào.
class Solid {
  Solid(Map<String, V3> points, this.faces, {this.view = const Oblique()})
      : points = Map<String, V3>.of(points) {
    final vertices = <V3>[
      for (final f in faces)
        for (final n in f) this[n],
    ];
    final c = V3.centroid(vertices);
    for (final f in faces) {
      final p = [for (final n in f) this[n]];
      var normal = (p[1] - p[0]).cross(p[2] - p[0]);
      if (normal.dot(V3.centroid(p) - c) < 0) normal = normal * -1;
      _normals.add(normal);
      _visible.add(normal.dot(view.towardViewer) > 1e-9);
    }
  }

  final Map<String, V3> points;
  final List<List<String>> faces;
  final Oblique view;
  final List<V3> _normals = <V3>[];
  final List<bool> _visible = <bool>[];

  V3 operator [](String name) =>
      points[name] ?? (throw ArgumentError('Không có điểm "$name"'));

  /// Thêm / đặt lại một điểm phụ.
  void operator []=(String name, V3 p) => points[name] = p;

  Vec at(String name) => view.project(this[name]);

  bool faceVisible(int i) => _visible[i];

  /// Các cạnh của khối (mỗi cạnh một lần), kèm cờ thấy được: cạnh thấy khi
  /// ít nhất một mặt kề nó quay về phía người xem.
  List<(String, String, bool)> get edges {
    final seen = <String, int>{};
    final result = <(String, String, bool)>[];
    for (var f = 0; f < faces.length; f++) {
      final face = faces[f];
      for (var i = 0; i < face.length; i++) {
        final a = face[i];
        final b = face[(i + 1) % face.length];
        final key = a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';
        final idx = seen[key];
        if (idx == null) {
          seen[key] = result.length;
          result.add((a, b, _visible[f]));
        } else if (_visible[f]) {
          final (x, y, _) = result[idx];
          result[idx] = (x, y, true);
        }
      }
    }
    return result;
  }

  /// Đoạn PQ nằm trên một mặt thấy được → nét liền; còn lại (trong lòng
  /// khối, trên mặt khuất) → nét đứt.
  bool segmentVisible(V3 p, V3 q) {
    for (var f = 0; f < faces.length; f++) {
      if (!_visible[f]) continue;
      if (_onFace(f, p) && _onFace(f, q)) return true;
    }
    return false;
  }

  bool _onFace(int f, V3 p) {
    final face = [for (final n in faces[f]) this[n]];
    final n = _normals[f];
    final scale = n.length;
    if (scale == 0) return false;
    const eps = 1e-6;
    if ((n.dot(p - face[0]) / scale).abs() > eps) return false;
    // Trong đa giác lồi: cùng phía với trọng tâm mặt qua mọi cạnh.
    final fc = V3.centroid(face);
    for (var i = 0; i < face.length; i++) {
      final a = face[i];
      final b = face[(i + 1) % face.length];
      final side = (b - a).cross(p - a).dot(n);
      final ref = (b - a).cross(fc - a).dot(n);
      if (side * ref < -eps * scale * scale) return false;
    }
    return true;
  }

  // ----- Vẽ vào [Fig]

  /// Vẽ mọi cạnh: thấy → liền, khuất → đứt.
  void drawEdges(Fig fig) {
    for (final (a, b, visible) in edges) {
      fig.line(at(a), at(b), dashed: !visible);
    }
  }

  /// Đoạn nối 2 điểm đặt tên; nét liền / đứt tự xác định.
  void segment(Fig fig, String a, String b, {bool aux = true}) {
    fig.line(at(a), at(b), dashed: !segmentVisible(this[a], this[b]), aux: aux);
  }

  /// Ký hiệu góc vuông tại [v] giữa v→[a] và v→[b]; nét đứt khi cả hai
  /// cạnh của góc đều khuất.
  void rightAngle(Fig fig, String v, String a, String b, {bool aux = true}) {
    final hidden =
        !segmentVisible(this[v], this[a]) && !segmentVisible(this[v], this[b]);
    fig.rightAngle(at(v), at(a), at(b), aux: aux, dashed: hidden);
  }

  /// Nhãn cho các điểm (tên hiển thị = tên điểm, đổi ' thành ′).
  void labels(Fig fig, Iterable<String> names, {bool aux = false}) {
    for (final n in names) {
      fig.label(prime(n), at(n), aux: aux);
    }
  }

  /// "A'" → "A′" (dấu phẩy trên chuẩn).
  static String prime(String name) => name.replaceAll("'", '′');
}
