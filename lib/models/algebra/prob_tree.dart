import '../../algebra/rational.dart';
import 'algebra_element.dart';

/// Một nhánh: tên biến cố + xác suất nhập tay ('3/10', '0.3', '30%' hoặc
/// trống).
class TreeNode {
  const TreeNode(this.label, [this.prob = '']);
  final String label;
  final String prob;

  TreeNode withLabel(String v) => TreeNode(v, prob);
  TreeNode withProb(String v) => TreeNode(label, v);
}

/// Sơ đồ cây xác suất 2 tầng (Gốc → A, Ā → B, B̄), dùng cho xác suất toàn
/// phần & Bayes.
///
/// - Tầng 1: 2 hoặc 3 nhánh (A₁, A₂, A₃ cho bài 3 nhà máy / 3 lô hàng).
/// - Tầng 2: mỗi nhánh tầng 1 có cùng số nhánh con (2–4).
/// - [auto]: tự gợi ý nhánh còn trống trong nhóm anh em = 1 − tổng các
///   nhánh kia, và ghi tích P(Aᵢ)·P(Bⱼ|Aᵢ) ở cuối mỗi lá.
/// - [highlights]: các đường đi gốc → lá đang tô sáng (khóa [leafKey]).
class ProbTree extends AlgebraElement {
  const ProbTree({
    required super.x,
    required super.y,
    required super.width,
    required super.height,
    super.color,
    required this.first,
    required this.second,
    this.auto = true,
    this.highlights = const <int>{},
  });

  factory ProbTree.create({double x = 0, double y = 0, int? color}) => ProbTree(
        x: x,
        y: y,
        width: 540,
        height: 300,
        color: color ?? AlgebraElement.defaultInk,
        first: [for (final l in defaultLabels('A', 2)) TreeNode(l)],
        second: [
          for (var i = 0; i < 2; i++)
            [for (final l in defaultLabels('B', 2)) TreeNode(l)],
        ],
      );

  static const int minFirst = 2, maxFirst = 3;
  static const int minSecond = 2, maxSecond = 4;

  /// Tầng 1.
  final List<TreeNode> first;

  /// Tầng 2: [second][i] = các nhánh con của [first][i].
  final List<List<TreeNode>> second;
  final bool auto;
  final Set<int> highlights;

  int get childCount => second.isEmpty ? 0 : second.first.length;

  @override
  String get kind => 'prob-tree';

  @override
  String get title => 'Sơ đồ cây xác suất';

  @override
  double get minWidth => 300;

  @override
  double get minHeight => 120 + 22.0 * first.length * childCount;

  /// Tên mặc định: 2 nhánh → A, A̅; nhiều hơn → A₁, A₂, A₃…
  static List<String> defaultLabels(String letter, int n) => n == 2
      ? [letter, '$letter\u0304']
      : [for (var i = 1; i <= n; i++) '$letter${_sub(i)}'];

  static String _sub(int i) => String.fromCharCodes(
      i.toString().codeUnits.map((c) => c - 0x30 + 0x2080));

  // ------------------------------------------------------- Số hiệu ô / vùng

  /// Khóa nút: tầng 1 → i·8; lá (i, j) → i·8 + j + 1.
  static int nodeKey(int i, [int? j]) => i * 8 + (j == null ? 0 : j + 1);

  /// Ô tên / ô xác suất của nút [key].
  static int labelSlot(int key) => key * 2;
  static int probSlot(int key) => key * 2 + 1;

  /// Vùng bấm (= đường đi gốc → lá (i, j)).
  static int leafKey(int i, int j) => i * 8 + j;

  TreeNode? _node(int key) {
    final i = key ~/ 8, j = key % 8 - 1;
    if (i >= first.length) return null;
    if (j < 0) return first[i];
    return j < second[i].length ? second[i][j] : null;
  }

  @override
  String? slotValue(int slot) {
    final n = _node(slot ~/ 2);
    if (n == null) return null;
    return slot.isEven ? n.label : n.prob;
  }

  @override
  ProbTree withSlot(int slot, String value) {
    final key = slot ~/ 2;
    final n = _node(key);
    if (n == null) return this;
    final v = slot.isEven ? normalizeEventLabel(value) : value.trim();
    final next = slot.isEven ? n.withLabel(v) : n.withProb(v);
    final i = key ~/ 8, j = key % 8 - 1;
    if (j < 0) return _copy(first: replaced(first, i, next));
    return _copy(second: replaced(second, i, replaced(second[i], j, next)));
  }

  @override
  ProbTree tap(int region) {
    final i = region ~/ 8, j = region % 8;
    if (i >= first.length || j >= childCount) return this;
    final h = Set<int>.of(highlights);
    if (!h.remove(region)) h.add(region);
    return _copy(highlights: h);
  }

  // ---------------------------------------------------------- Thao tác

  /// Đổi số nhánh tầng 1 (2 / 3). Tên đang là mặc định → đổi theo mặc định
  /// mới (A, A̅ ↔ A₁, A₂, A₃); xác suất nhánh giữ lại được thì giữ.
  ProbTree withFirstCount(int n) {
    n = n.clamp(minFirst, maxFirst);
    if (n == first.length) return this;
    final relabel = _isDefault(first.map((e) => e.label), 'A');
    final labels = defaultLabels('A', n);
    final f = [
      for (var i = 0; i < n; i++)
        i < first.length
            ? (relabel ? first[i].withLabel(labels[i]) : first[i])
            : TreeNode(labels[i]),
    ];
    final s = [
      for (var i = 0; i < n; i++)
        i < second.length
            ? second[i]
            : [
                for (var j = 0; j < childCount; j++)
                  TreeNode(second.first[j].label)
              ],
    ];
    final h = {
      for (final k in highlights)
        if (k ~/ 8 < n) k
    };
    final grow = (n - first.length) * childCount * 26.0;
    return _copy(first: f, second: s, highlights: h)._withHeight(height + grow);
  }

  /// Đổi số nhánh con tầng 2 (2–4) cho mọi nhánh tầng 1.
  ProbTree withChildCount(int m) {
    m = m.clamp(minSecond, maxSecond);
    if (m == childCount) return this;
    final relabel = second.every((g) => _isDefault(g.map((e) => e.label), 'B'));
    final labels = defaultLabels('B', m);
    final s = [
      for (final g in second)
        [
          for (var j = 0; j < m; j++)
            j < g.length
                ? (relabel ? g[j].withLabel(labels[j]) : g[j])
                : TreeNode(labels[j]),
        ],
    ];
    final h = {
      for (final k in highlights)
        if (k % 8 < m) k
    };
    final grow = (m - childCount) * first.length * 26.0;
    return _copy(second: s, highlights: h)._withHeight(height + grow);
  }

  ProbTree toggleAuto() => _copy(auto: !auto);

  ProbTree clearHighlights() =>
      highlights.isEmpty ? this : _copy(highlights: const <int>{});

  static bool _isDefault(Iterable<String> labels, String letter) {
    final l = labels.toList();
    final d = defaultLabels(letter, l.length);
    for (var i = 0; i < l.length; i++) {
      if (l[i] != d[i]) return false;
    }
    return true;
  }

  // ---------------------------------------------------------- Tính toán

  /// Xác suất hiệu lực của nút: số đã nhập, hoặc (khi [auto]) giá trị gợi
  /// ý 1 − tổng anh em nếu đây là nhánh duy nhất còn trống.
  Rational? probOf(int i, [int? j]) {
    final group = j == null ? first : second[i];
    final k = j ?? i;
    final own = Rational.tryParse(group[k].prob);
    if (own != null || !auto) return own;
    return suggested(group, k);
  }

  /// Gợi ý 1 − tổng cho nhánh trống duy nhất [k] của [group].
  static Rational? suggested(List<TreeNode> group, int k) {
    if (group[k].prob.trim().isNotEmpty) return null;
    var sum = Rational.zero;
    for (var t = 0; t < group.length; t++) {
      if (t == k) continue;
      final p = Rational.tryParse(group[t].prob);
      if (p == null) return null;
      sum += p;
    }
    final r = Rational.one - sum;
    return r.isProbability ? r : null;
  }

  /// Nút có đang hiện giá trị gợi ý (không phải số đã nhập)?
  bool isSuggested(int i, [int? j]) {
    if (!auto) return false;
    final group = j == null ? first : second[i];
    return suggested(group, j ?? i) != null;
  }

  /// P(Aᵢ)·P(Bⱼ|Aᵢ), null nếu thiếu số.
  Rational? product(int i, int j) {
    final a = probOf(i), b = probOf(i, j);
    return a == null || b == null ? null : a * b;
  }

  /// Kiểu hiển thị số (theo cách người dùng gõ).
  NumberStyle get numberStyle => styleOf([
        for (final n in first) n.prob,
        for (final g in second)
          for (final n in g) n.prob,
      ]);

  String format(Rational r) => formatRational(r, numberStyle);

  /// Tổng các tích của đường đi đang tô sáng (xác suất toàn phần), null
  /// nếu chưa tô / thiếu số.
  ({List<Rational> terms, Rational sum})? get highlightedSum {
    if (highlights.isEmpty) return null;
    final keys = highlights.toList()..sort();
    final terms = <Rational>[];
    for (final k in keys) {
      final p = product(k ~/ 8, k % 8);
      if (p == null) return null;
      terms.add(p);
    }
    return (terms: terms, sum: terms.fold(Rational.zero, (a, b) => a + b));
  }

  // ------------------------------------------------------------ Bản sao

  ProbTree _withHeight(double h) =>
      _copy(height: h < minHeight ? minHeight : h);

  ProbTree _copy({
    double? x,
    double? y,
    double? width,
    double? height,
    int? color,
    List<TreeNode>? first,
    List<List<TreeNode>>? second,
    bool? auto,
    Set<int>? highlights,
  }) =>
      ProbTree(
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        color: color ?? this.color,
        first: first ?? this.first,
        second: second ?? this.second,
        auto: auto ?? this.auto,
        highlights: highlights ?? this.highlights,
      );

  @override
  ProbTree withFrame(double x, double y, double width, double height) =>
      _copy(x: x, y: y, width: width, height: height);

  @override
  ProbTree withColor(int color) => _copy(color: color);
}
