/// Sinh dữ liệu ban đầu cho các đối tượng mô phỏng — Dart thuần.
///
/// Giá trị ngẫu nhiên, cây nhị phân từ danh sách theo tầng (kiểu LeetCode:
/// `1, 2, 3, null, 5`), đồ thị từ danh sách cạnh (`A B 4, B C 2`) hoặc
/// ngẫu nhiên (luôn liên thông).
library;

import 'dart:math' as math;

import 'sim_element.dart';
import 'sim_graph.dart';

/// [n] số nguyên ngẫu nhiên trong [min]..[max]. [distinct]: không trùng
/// (khoảng quá hẹp thì cho trùng); [sorted]: sắp tăng dần.
List<String> randomValues(
  int n, {
  int min = 1,
  int max = 99,
  bool sorted = false,
  bool distinct = false,
  math.Random? rng,
}) {
  final r = rng ?? math.Random();
  if (max < min) (min, max) = (max, min);
  final span = max - min + 1;
  final unique = distinct && span >= n;
  final picked = <int>[];
  final used = <int>{};
  while (picked.length < n) {
    final v = min + r.nextInt(span);
    if (unique && !used.add(v)) continue;
    picked.add(v);
  }
  if (sorted) picked.sort();
  return [for (final v in picked) '$v'];
}

/// Sắp tăng dần: theo giá trị số nếu mọi phần tử là số (`2 < 10`), ngược
/// lại theo chữ. Trả về danh sách mới.
List<String> sortedValues(List<String> values) {
  final nums = [for (final v in values) num.tryParse(v)];
  final numeric = nums.every((n) => n != null);
  final idx = [for (var i = 0; i < values.length; i++) i];
  idx.sort((a, b) => numeric
      ? nums[a]!.compareTo(nums[b]!)
      : values[a].compareTo(values[b]));
  return [for (final i in idx) values[i]];
}

/// Cắt / thêm ô trống cho đủ [n] phần tử.
List<String> fitCount(List<String> values, int n) => [
      for (var i = 0; i < n; i++) i < values.length ? values[i] : '',
    ];

/// Token đánh dấu "không có node" trong danh sách theo tầng.
bool isNullToken(String t) =>
    const {'null', 'none', 'nil', '#', '-', '_', 'x'}.contains(t.toLowerCase());

/// Số tầng tối đa của cây (gốc là tầng 0).
const int maxTreeLevels = 5;

/// Cây nhị phân từ danh sách theo tầng kiểu LeetCode (`null` = không có
/// node; con của node trống thì không ghi). Node vượt [maxTreeLevels] tầng
/// hoặc quá [SimGraph.maxVertices] đỉnh bị bỏ.
///
/// Vị trí: tầng d chia đều 2^d chỗ; node ở chỗ k → fx = (k + ½) / 2^d.
SimGraph treeFromLevelOrder(List<String> tokens,
    {double x = 0, double y = 0, bool letters = false}) {
  final labels = <String>[];
  final depth = <int>[];
  final pos = <int>[];
  final edges = <SimEdge>[];
  if (tokens.isNotEmpty && !isNullToken(tokens.first)) {
    labels.add(tokens.first);
    depth.add(0);
    pos.add(0);
    final queue = <int>[0];
    var t = 1;
    while (queue.isNotEmpty && t < tokens.length) {
      final parent = queue.removeAt(0);
      for (var side = 0; side < 2 && t < tokens.length; side++, t++) {
        final tok = tokens[t];
        if (isNullToken(tok)) continue;
        final d = depth[parent] + 1;
        if (d >= maxTreeLevels || labels.length >= SimGraph.maxVertices) {
          continue;
        }
        labels.add(tok);
        depth.add(d);
        pos.add(pos[parent] * 2 + side);
        edges.add(SimEdge(parent, labels.length - 1));
        queue.add(labels.length - 1);
      }
    }
  }
  final levels = depth.isEmpty ? 1 : depth.reduce(math.max) + 1;
  const cell = SimElement.defaultCell;
  final leaves = 1 << (levels - 1);
  return SimGraph(
    x: x,
    y: y,
    width: cell * math.max(4.0, leaves * 1.3),
    height: cell * math.max(2.0, levels * 1.5),
    letters: letters,
    vertices: [
      for (var i = 0; i < labels.length; i++)
        SimVertex(
          labels[i],
          (pos[i] + 0.5) / (1 << depth[i]),
          (depth[i] + 0.5) / levels,
        ),
    ],
    edges: edges,
  );
}

/// Cây nhị phân đầy đủ [n] đỉnh, nhãn 0..n−1 hoặc A, B, C...
SimGraph completeTree(int n, {bool letters = false}) => treeFromLevelOrder(
      [for (var i = 0; i < n; i++) SimGraph.labelFor(i, letters: letters)],
      letters: letters,
    );

/// Chỉ số đỉnh ứng với nhãn [token] (A → 0, B → 1...; "3" → 3), hoặc null.
int? labelIndex(String token, {required bool letters}) {
  final t = token.trim();
  if (t.isEmpty) return null;
  if (letters) {
    if (!RegExp(r'^[A-Za-z]{1,2}$').hasMatch(t)) return null;
    var n = 0;
    for (final c in t.toUpperCase().codeUnits) {
      n = n * 26 + (c - 0x41 + 1);
    }
    return n - 1;
  }
  final v = int.tryParse(t);
  return v != null && v >= 0 ? v : null;
}

/// Đọc danh sách cạnh: mỗi cạnh cách nhau bởi dấu phẩy, chấm phẩy hoặc
/// xuống dòng; trong cạnh: `A B`, `A-B`, `A->B`, `A B 4`, `A-B:4`.
/// Cạnh sai / tự nối / trùng bị bỏ qua.
({List<SimEdge> edges, int vertices}) parseEdgeList(String text,
    {required bool letters, required bool directed}) {
  final edges = <SimEdge>[];
  var maxIndex = -1;
  final seen = <(int, int)>{};
  for (final part in text.split(RegExp(r'[,;\n]'))) {
    final tokens = part
        .trim()
        .split(RegExp(r'\s*(?:->|→|--|-|:|=|\s)\s*'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.length < 2) continue;
    final a = labelIndex(tokens[0], letters: letters);
    final b = labelIndex(tokens[1], letters: letters);
    if (a == null || b == null || a == b) continue;
    if (a >= SimGraph.maxVertices || b >= SimGraph.maxVertices) continue;
    final key = directed || a < b ? (a, b) : (b, a);
    if (!seen.add(key)) continue;
    edges.add(SimEdge(a, b, tokens.length > 2 ? tokens[2] : ''));
    maxIndex = math.max(maxIndex, math.max(a, b));
  }
  return (edges: edges, vertices: maxIndex + 1);
}

/// Cạnh ngẫu nhiên cho [n] đỉnh: cây khung ngẫu nhiên (đồ thị liên thông)
/// + khoảng n/2 cạnh thêm. Trọng số 1..[maxWeight] khi [weighted].
List<SimEdge> randomEdges(int n,
    {bool weighted = false, int maxWeight = 9, math.Random? rng}) {
  final r = rng ?? math.Random();
  final edges = <SimEdge>[];
  final seen = <(int, int)>{};
  String w() => weighted ? '${1 + r.nextInt(maxWeight)}' : '';
  bool add(int a, int b) {
    if (a == b) return false;
    final key = a < b ? (a, b) : (b, a);
    if (!seen.add(key)) return false;
    edges.add(SimEdge(a, b, w()));
    return true;
  }

  for (var i = 1; i < n; i++) {
    add(r.nextInt(i), i);
  }
  final maxEdges = n * (n - 1) ~/ 2;
  final extra = math.min(n ~/ 2, maxEdges - edges.length);
  var tries = 0;
  for (var k = 0; k < extra && tries < 200; tries++) {
    if (add(r.nextInt(n), r.nextInt(n))) k++;
  }
  return edges;
}

/// Đồ thị [n] đỉnh xếp quanh một vòng tròn (đỉnh 0 ở trên cùng).
SimGraph circleGraph(
  int n, {
  List<SimEdge> edges = const <SimEdge>[],
  bool directed = false,
  bool weighted = false,
  bool letters = true,
  double x = 0,
  double y = 0,
}) {
  const cell = SimElement.defaultCell;
  final size = cell * math.max(5.0, math.min(10.0, 2.0 + n * 0.8));
  return SimGraph(
    x: x,
    y: y,
    width: size * 1.3,
    height: size,
    directed: directed,
    weighted: weighted,
    letters: letters,
    vertices: [
      for (var i = 0; i < n; i++)
        n == 1
            ? SimVertex(SimGraph.labelFor(i, letters: letters), 0.5, 0.5)
            : SimVertex(
                SimGraph.labelFor(i, letters: letters),
                0.5 + 0.4 * math.cos(-math.pi / 2 + 2 * math.pi * i / n),
                0.5 + 0.4 * math.sin(-math.pi / 2 + 2 * math.pi * i / n),
              ),
    ],
    edges: edges,
  );
}
