import '../../geometry/bounds.dart';
import 'sim_element.dart';

/// Đỉnh của đồ thị: nhãn, vị trí theo tỉ lệ trong khung (0..1) và màu
/// (đã thăm, đang xét...).
class SimVertex {
  const SimVertex(this.label, this.fx, this.fy, {this.mark = CellMark.none});

  final String label;

  /// Vị trí tâm theo tỉ lệ bề rộng / chiều cao khung → kéo góc khung thì cả
  /// đồ thị co giãn đều.
  final double fx;
  final double fy;
  final CellMark mark;

  SimVertex copyWith({String? label, double? fx, double? fy, CellMark? mark}) =>
      SimVertex(label ?? this.label, fx ?? this.fx, fy ?? this.fy,
          mark: mark ?? this.mark);

  @override
  bool operator ==(Object other) =>
      other is SimVertex &&
      other.label == label &&
      other.fx == fx &&
      other.fy == fy &&
      other.mark == mark;

  @override
  int get hashCode => Object.hash(label, fx, fy, mark);
}

/// Cạnh nối đỉnh [from] → [to] (chỉ số đỉnh), trọng số [weight] ('' = không).
class SimEdge {
  const SimEdge(this.from, this.to, [this.weight = '']);

  final int from;
  final int to;
  final String weight;

  SimEdge copyWith({int? from, int? to, String? weight}) =>
      SimEdge(from ?? this.from, to ?? this.to, weight ?? this.weight);

  @override
  bool operator ==(Object other) =>
      other is SimEdge &&
      other.from == from &&
      other.to == to &&
      other.weight == weight;

  @override
  int get hashCode => Object.hash(from, to, weight);

  @override
  String toString() => 'SimEdge($from→$to${weight.isEmpty ? '' : ' $weight'})';
}

/// Cây / đồ thị: đỉnh tròn có nhãn đặt tự do trong khung [width] ×
/// [height], cạnh vô hướng hoặc có hướng ([directed]), trọng số tùy chọn
/// ([weighted]). Nhãn tự đánh 0, 1, 2... hoặc A, B, C... ([letters]).
///
/// "Ô" của đồ thị (chọn, tô màu, sửa nhãn) là các đỉnh.
class SimGraph extends SimElement {
  SimGraph({
    required this.x,
    required this.y,
    this.cell = SimElement.defaultCell,
    double? width,
    double? height,
    List<SimVertex> vertices = const <SimVertex>[],
    List<SimEdge> edges = const <SimEdge>[],
    this.directed = false,
    this.weighted = false,
    this.letters = false,
    this.name = '',
  })  : width = width ?? cell * 9,
        height = height ?? cell * 6,
        vertices = List<SimVertex>.unmodifiable(vertices),
        edges = List<SimEdge>.unmodifiable([
          for (final e in edges)
            if (e.from != e.to &&
                e.from >= 0 &&
                e.to >= 0 &&
                e.from < vertices.length &&
                e.to < vertices.length)
              e,
        ]);

  static const int maxVertices = 26;

  @override
  final double x;
  @override
  final double y;
  @override
  final double cell;
  @override
  final double width;
  @override
  final double height;
  final List<SimVertex> vertices;
  final List<SimEdge> edges;
  final bool directed;
  final bool weighted;
  final bool letters;
  @override
  final String name;

  double get radius => cell * 0.42;
  bool get isFull => vertices.length >= maxVertices;

  /// Tâm đỉnh [i] (tọa độ trang).
  ({double x, double y}) center(int i) =>
      (x: x + vertices[i].fx * width, y: y + vertices[i].fy * height);

  @override
  Bounds get bounds => Bounds(x, y, x + width, y + height);

  @override
  List<String> get cellValues => [for (final v in vertices) v.label];

  @override
  List<CellMark> get cellMarks => [for (final v in vertices) v.mark];

  SimGraph copyWith({
    double? x,
    double? y,
    double? cell,
    double? width,
    double? height,
    List<SimVertex>? vertices,
    List<SimEdge>? edges,
    bool? directed,
    bool? weighted,
    bool? letters,
    String? name,
  }) =>
      SimGraph(
        x: x ?? this.x,
        y: y ?? this.y,
        cell: cell ?? this.cell,
        width: width ?? this.width,
        height: height ?? this.height,
        vertices: vertices ?? this.vertices,
        edges: edges ?? this.edges,
        directed: directed ?? this.directed,
        weighted: weighted ?? this.weighted,
        letters: letters ?? this.letters,
        name: name ?? this.name,
      );

  @override
  SimGraph withName(String name) => copyWith(name: SimElement.cleanName(name));

  @override
  SimGraph moveTo(double x, double y) => copyWith(x: x, y: y);

  /// Đổi cỡ: khung, đỉnh và chữ cùng co giãn theo tỉ lệ.
  @override
  SimGraph withCell(double cell) {
    final c = SimElement.clampCell(cell);
    final k = c / this.cell;
    return copyWith(cell: c, width: width * k, height: height * k);
  }

  SimGraph _withVertex(int i, SimVertex v) =>
      copyWith(vertices: List<SimVertex>.of(vertices)..[i] = v);

  @override
  SimGraph withCellValue(int i, String value) =>
      _withVertex(i, vertices[i].copyWith(label: value));

  @override
  SimGraph withCellMark(int i, CellMark mark) =>
      _withVertex(i, vertices[i].copyWith(mark: mark));

  @override
  SimGraph clearCellMarks() => copyWith(vertices: [
        for (final v in vertices) v.copyWith(mark: CellMark.none),
      ]);

  /// Nhãn thứ [i] theo kiểu đánh nhãn: 0, 1, 2... hoặc A, B, ..., Z, AA...
  static String labelFor(int i, {required bool letters}) {
    if (!letters) return '$i';
    var n = i;
    var s = '';
    do {
      s = String.fromCharCode(0x41 + n % 26) + s;
      n = n ~/ 26 - 1;
    } while (n >= 0);
    return s;
  }

  /// Nhãn nhỏ nhất chưa dùng.
  String nextLabel() {
    final used = {for (final v in vertices) v.label};
    for (var i = 0;; i++) {
      final l = labelFor(i, letters: letters);
      if (!used.contains(l)) return l;
    }
  }

  /// Thêm đỉnh tại vị trí tỉ lệ ([fx], [fy]), nhãn tự đánh.
  SimGraph addVertex(double fx, double fy) => isFull
      ? this
      : copyWith(vertices: [
          ...vertices,
          SimVertex(nextLabel(), fx.clamp(0.0, 1.0), fy.clamp(0.0, 1.0)),
        ]);

  /// Xóa đỉnh [i] cùng các cạnh nối với nó.
  SimGraph removeVertex(int i) {
    if (i < 0 || i >= vertices.length) return this;
    int shift(int v) => v > i ? v - 1 : v;
    return copyWith(
      vertices: [...vertices]..removeAt(i),
      edges: [
        for (final e in edges)
          if (e.from != i && e.to != i)
            e.copyWith(from: shift(e.from), to: shift(e.to)),
      ],
    );
  }

  /// Dời đỉnh [i] tới vị trí tỉ lệ ([fx], [fy]).
  SimGraph moveVertex(int i, double fx, double fy) =>
      _withVertex(i, vertices[i].copyWith(fx: fx, fy: fy));

  /// Cạnh nối [a] với [b] (vô hướng: cả 2 chiều), hoặc -1.
  int edgeIndex(int a, int b) {
    for (var k = 0; k < edges.length; k++) {
      final e = edges[k];
      if (e.from == a && e.to == b) return k;
      if (!directed && e.from == b && e.to == a) return k;
    }
    return -1;
  }

  /// Nối [a] → [b]; đã có cạnh đó thì bỏ đi.
  SimGraph toggleEdge(int a, int b) {
    if (a == b || a < 0 || b < 0) return this;
    if (a >= vertices.length || b >= vertices.length) return this;
    final k = edgeIndex(a, b);
    if (k >= 0) return removeEdge(k);
    return copyWith(edges: [...edges, SimEdge(a, b, weighted ? '1' : '')]);
  }

  SimGraph removeEdge(int k) => k < 0 || k >= edges.length
      ? this
      : copyWith(edges: [...edges]..removeAt(k));

  /// Đặt trọng số cạnh [k] (sửa trọng số → bật hiện trọng số).
  SimGraph withWeight(int k, String weight) => copyWith(
        edges: List<SimEdge>.of(edges)..[k] = edges[k].copyWith(weight: weight),
        weighted: true,
      );

  /// Đổi kiểu nhãn và đánh lại nhãn mọi đỉnh theo thứ tự.
  SimGraph withLetters(bool letters) => copyWith(
        letters: letters,
        vertices: [
          for (var i = 0; i < vertices.length; i++)
            vertices[i].copyWith(label: labelFor(i, letters: letters)),
        ],
      );

  /// Bật trọng số: cạnh chưa có trọng số → '1'.
  SimGraph withWeighted(bool weighted) => copyWith(
        weighted: weighted,
        edges: weighted
            ? [
                for (final e in edges)
                  e.weight.isEmpty ? e.copyWith(weight: '1') : e,
              ]
            : edges,
      );

  /// Cây nhị phân đầy đủ 7 đỉnh (0 là gốc).
  factory SimGraph.binaryTree({double x = 0, double y = 0}) => SimGraph(
        x: x,
        y: y,
        vertices: const [
          SimVertex('0', 0.5, 0.13),
          SimVertex('1', 0.25, 0.48),
          SimVertex('2', 0.75, 0.48),
          SimVertex('3', 0.12, 0.85),
          SimVertex('4', 0.38, 0.85),
          SimVertex('5', 0.62, 0.85),
          SimVertex('6', 0.88, 0.85),
        ],
        edges: const [
          SimEdge(0, 1),
          SimEdge(0, 2),
          SimEdge(1, 3),
          SimEdge(1, 4),
          SimEdge(2, 5),
          SimEdge(2, 6),
        ],
      );

  /// Đồ thị mẫu 6 đỉnh A..F có trọng số (BFS / DFS / Dijkstra).
  factory SimGraph.sample({
    double x = 0,
    double y = 0,
    bool directed = false,
  }) =>
      SimGraph(
        x: x,
        y: y,
        directed: directed,
        weighted: true,
        letters: true,
        vertices: const [
          SimVertex('A', 0.1, 0.5),
          SimVertex('B', 0.35, 0.15),
          SimVertex('C', 0.35, 0.85),
          SimVertex('D', 0.65, 0.15),
          SimVertex('E', 0.65, 0.85),
          SimVertex('F', 0.9, 0.5),
        ],
        edges: const [
          SimEdge(0, 1, '4'),
          SimEdge(0, 2, '2'),
          SimEdge(1, 2, '1'),
          SimEdge(1, 3, '5'),
          SimEdge(2, 4, '8'),
          SimEdge(3, 4, '2'),
          SimEdge(3, 5, '6'),
          SimEdge(4, 5, '3'),
        ],
      );
}
