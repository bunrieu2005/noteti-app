part of 'drawing_controller.dart';

/// Thao tác trên các đối tượng mô phỏng cấu trúc dữ liệu (mảng, bảng...).
///
/// Mỗi thao tác (đổi màu ô, sửa số, kéo con trỏ, thêm / bớt phần tử...)
/// là đúng 1 bước Undo của trang — Ctrl+Z lùi lại từng bước chạy thuật
/// toán. Đối tượng luôn được giữ gọn trong trang (trang cao cố định).
extension SimInteraction on DrawingController {
  /// Lề quanh đối tượng mô phỏng khi tự kẹp vào trang.
  static const double pageMargin = 8;

  /// Đối tượng mô phỏng đang chọn, hoặc null.
  SimElement? get selectedSim {
    final e = selectedElement;
    return e is SimElement ? e : null;
  }

  /// Array vẽ tay đang chọn (để nâng cấp thành mảng mô phỏng), hoặc null.
  ArrayElement? get selectedArray {
    final e = selectedElement;
    return e is ArrayElement ? e : null;
  }

  /// Ô đang chọn (để đổi màu trên thanh nổi) của đối tượng đang chọn.
  int? get simFocus {
    final e = selectedSim;
    final f = _simFocus;
    if (e == null || f == null || f >= simCellCount(e)) return null;
    return f;
  }

  /// Chọn ô [cell] của đối tượng mô phỏng đang chọn (null = bỏ chọn ô).
  void focusSimCell(int? cell) {
    if (_simFocus == cell) return;
    _simFocus = cell;
    _syncSelection();
    _notify();
  }

  /// Con trỏ của mảng đang chọn dưới điểm [p], hoặc null.
  String? simPointerAt(Offset p) {
    final e = selectedSim;
    if (e is! SimArray) return null;
    return pointerAt(e, p.dx, p.dy, tolerance: 3 / camera.scale);
  }

  /// Thu nhỏ ô cho vừa trang rồi kẹp vị trí vào trong trang cao
  /// [pageHeight] (mặc định: trang dài nhất — trang tự giãn khi lố mép).
  static SimElement fitToPage(SimElement e,
      {double pageHeight = PageGrowth.maxHeight}) {
    const availW = PageLayout.pageWidth - 2 * pageMargin;
    const availH = PageLayout.pageHeight - 2 * pageMargin;
    final k = math.min(1.0, math.min(availW / e.width, availH / e.height));
    var r = k < 1 ? e.withCell(e.cell * k) : e;
    double clamp(double v, double size, double page) {
      final max = page - pageMargin - size;
      return max <= pageMargin ? pageMargin : v.clamp(pageMargin, max);
    }

    final x = clamp(r.x, r.width, PageLayout.pageWidth);
    final y = clamp(r.y, r.height, pageHeight);
    if (x != r.x || y != r.y) r = r.moveTo(x, y);
    return r;
  }

  /// Chèn đối tượng mô phỏng (1 bước Undo), chọn luôn và chuyển sang công
  /// cụ Chọn để thao tác ngay.
  void insertSim(SimElement e) {
    if (isEditingText) commitTextEdit();
    if (_busy) return;
    // Chèn mới: vừa trong trang hiện tại (không tự làm trang dài ra).
    _execute(AddElementCommand(
        fitToPage(e, pageHeight: _stack.height(_activePage))));
    _tool = DrawingTool.select;
    select(_elements.length - 1);
    _notify();
  }

  /// Sửa đối tượng mô phỏng đang chọn — 1 bước Undo, vẫn giữ vừa trang.
  void updateSelectedSim(SimElement Function(SimElement e) update) =>
      _updateSelected((e) {
        if (e is! SimElement) return e;
        final next = update(e);
        return identical(next, e) ? e : fitToPage(next);
      });

  /// Đặt / đổi tên đối tượng đang chọn ('' = bỏ tên) — 1 bước Undo.
  void renameSim(String name) => updateSelectedSim((e) {
        final n = SimElement.cleanName(name);
        return n == e.name ? e : e.withName(n);
      });

  // ----- Màu ô

  /// Tô màu [mark] cho ô đang chọn.
  void setFocusedMark(CellMark mark) {
    final f = simFocus;
    if (f == null) return;
    updateSelectedSim((e) => _withMark(e, f, mark));
  }

  /// Bỏ màu mọi ô của đối tượng đang chọn.
  void clearSimMarks() =>
      updateSelectedSim((e) => e.hasMarks ? e.clearCellMarks() : e);

  static SimElement _withMark(SimElement e, int cell, CellMark mark) =>
      e.cellMarks[cell] == mark ? e : e.withCellMark(cell, mark);

  /// Chuột phải vào ô: chọn đối tượng + ô đó và đổi màu sang trạng thái kế
  /// tiếp (trắng → vàng → xanh lá → hồng → xanh dương → trắng). Trả về
  /// false nếu không trúng ô nào.
  bool cycleSimMarkAt(Offset p) {
    if (isEditingText) commitTextEdit();
    if (_busy) return false;
    for (var i = _elements.length - 1; i >= 0; i--) {
      final e = _elements[i];
      if (e is! SimElement) continue;
      final cell = simCellAt(e, p.dx, p.dy);
      if (cell == null) continue;
      _setSelected(i);
      _simFocus = cell;
      final mark = e.cellMarks[cell];
      updateSelectedSim((s) => _withMark(s, cell, mark.next));
      _syncSelection();
      _notify();
      return true;
    }
    return false;
  }

  // ----- Giá trị ô

  /// Mở ô nhập giá trị cho ô [cell] của đối tượng [index]. Đồ thị: cell
  /// âm −(k+1) = trọng số cạnh k.
  void startSimCellEdit(int index, int cell) {
    if (isEditingText) commitTextEdit();
    final e = _elements[index];
    if (e is SimGraph && cell < 0) {
      _startWeightEdit(index, e, -cell - 1);
      return;
    }
    if (e is! SimElement || cell < 0 || cell >= simCellCount(e)) return;
    final value = e.cellValues[cell];
    _setSelected(index);
    _simFocus = cell;
    textInput
      ..language = null
      ..value = TextEditingValue(
        text: value,
        selection: TextSelection(baseOffset: 0, extentOffset: value.length),
      );
    final b = simCellBox(e, cell);
    textEdit.value = TextEditSession(
      id: ++_sessionId,
      x: b.x,
      y: b.y,
      fontSize: e.cell * SimRenderer.valueRatio,
      color: 0xFF1F1F1F, // mực mặc định (BoardPalette.inkArgb)
      simIndex: index,
      cell: cell,
      boxWidth: b.width,
      boxHeight: b.height,
    );
    _syncSelection();
    _notify();
  }

  void _startWeightEdit(int index, SimGraph g, int k) {
    if (k < 0 || k >= g.edges.length) return;
    final value = g.edges[k].weight;
    _setSelected(index);
    _simFocus = null;
    _simEdgeFocus = k;
    textInput
      ..language = null
      ..value = TextEditingValue(
        text: value,
        selection: TextSelection(baseOffset: 0, extentOffset: value.length),
      );
    final s = edgeShape(g, k);
    final w = g.cell * 0.8, h = g.cell * 0.45;
    textEdit.value = TextEditSession(
      id: ++_sessionId,
      x: s.labelX - w / 2,
      y: s.labelY - h / 2,
      fontSize: g.cell * 0.3,
      color: 0xFF1F1F1F,
      simIndex: index,
      cell: -k - 1,
      boxWidth: w,
      boxHeight: h,
    );
    _syncSelection();
    _notify();
  }

  void _commitSimCell(int index, int cell, String value) {
    final e = _elements[index];
    if (e is SimGraph && cell < 0) {
      final k = -cell - 1;
      if (k >= e.edges.length) return;
      final w = value.trim();
      if (e.edges[k].weight != w || (!e.weighted && w.isNotEmpty)) {
        _execute(UpdateElementCommand(index, e, e.withWeight(k, w)));
      }
      _setSelected(index);
      _simEdgeFocus = k;
      _syncSelection();
      _notify();
      return;
    }
    if (e is! SimElement || cell >= e.cellValues.length) return;
    if (e.cellValues[cell] != value) {
      final next = fitToPage(e.withCellValue(cell, value));
      _execute(UpdateElementCommand(index, e, next));
    }
    _setSelected(index);
    _simFocus = cell;
    _syncSelection();
    _notify();
  }

  /// Tab khi đang sửa ô mô phỏng: lưu ô này rồi sửa tiếp ô kế (bảng: hết
  /// hàng thì xuống đầu hàng sau). Trả về false nếu không phải ô mô phỏng.
  bool editNextSimCell() {
    final s = textEdit.value;
    final index = s?.simIndex;
    final cell = s?.cell;
    if (s == null || index == null || cell == null) return false;
    commitTextEdit();
    final e = _elements[index];
    if (e is SimGraph && cell < 0) {
      // Trọng số: sang cạnh kế tiếp.
      if (-cell < e.edges.length) startSimCellEdit(index, cell - 1);
    } else if (e is SimElement && cell + 1 < simCellCount(e)) {
      startSimCellEdit(index, cell + 1);
    }
    return true;
  }

  /// Bấm đúp đối tượng [index] tại [p]: mô phỏng → lật con trỏ / sửa ô;
  /// Array vẽ tay → sửa ô; còn lại như [activate].
  void activateAt(int index, Offset p) {
    if (index < 0 || index >= _elements.length) return;
    final e = _elements[index];
    if (e is AlgebraElement) {
      _activateAlgebra(index, e, p);
      return;
    }
    if (e is SimGraph) {
      _activateGraph(index, e, p);
      return;
    }
    if (e is SimElement) {
      if (e is SimArray) {
        final ptr = pointerAt(e, p.dx, p.dy, tolerance: 3 / camera.scale);
        if (ptr != null) {
          _setSelected(index);
          updateSelectedSim((s) => (s as SimArray).flipPointer(ptr));
          _notify();
          return;
        }
      }
      final cell = simCellAt(e, p.dx, p.dy);
      if (cell != null) {
        startSimCellEdit(index, cell);
      } else {
        select(index);
      }
      return;
    }
    if (e is ArrayElement) {
      final cell = e.cellAt(p.dx, p.dy);
      if (cell != null) {
        startCellEdit(index, cell);
        return;
      }
    }
    activate(index);
  }

  // ----- Mảng 1 chiều

  /// [+]: thêm 1 ô cuối.
  void simAppend() => updateSelectedSim((e) => e is SimArray ? e.append() : e);

  /// [−]: bớt ô cuối.
  void simRemoveLast() =>
      updateSelectedSim((e) => e is SimArray ? e.removeLast() : e);

  /// Nhập nhanh cả mảng từ chuỗi "5, 2, 9, 1, 7".
  void setSimArrayValues(String text) => updateSelectedSim((e) {
        if (e is! SimArray) return e;
        final values = parseSimValues(text);
        if (values.isEmpty) return e;
        final next = e.withValues(values);
        return _sameList(next.values, e.values) ? e : next;
      });

  /// [Biến] trên mảng đang chọn: tạo các biến độc lập tên [names] (chưa có
  /// giá trị — bấm đúp ô để điền) xếp hàng ngay dưới mảng, né các đối
  /// tượng đã có; kéo đi đâu cũng được. Cả lượt là 1 bước Undo; chọn biến
  /// cuối cùng vừa tạo.
  void addSimVariables(List<String> names) {
    if (isEditingText) commitTextEdit();
    final a = selectedSim;
    final clean = [
      for (final n in names)
        if (SimElement.cleanName(n).isNotEmpty) SimElement.cleanName(n),
    ];
    if (_busy || a == null || clean.isEmpty) return;
    final cell = math.max(SimElement.minCell, a.cell * 0.85);
    final gap = cell * 0.4;
    final taken = [for (final e in _elements) e.bounds];
    // Trống = không chạm (cách nhau ít nhất nửa khoảng hở) đối tượng nào.
    bool free(SimElement v) {
      final b = v.bounds.inflate(gap / 2);
      return !taken.any((o) =>
          b.left < o.right &&
          o.left < b.right &&
          b.top < o.bottom &&
          o.top < b.bottom);
    }

    var x = a.x;
    var y = a.y + a.height + gap;
    final added = <SimElement>[];
    for (final name in clean) {
      var v = SimVar(x: x, y: y, name: name, cell: cell);
      // Né chỗ đã có: dời sang phải, hết bề ngang trang thì xuống hàng.
      for (var tries = 0; tries < 60 && !free(v); tries++) {
        x += cell * 0.5;
        if (x + v.width > PageLayout.pageWidth - pageMargin) {
          x = a.x;
          y += cell + gap;
        }
        v = v.moveTo(x, y);
      }
      final placed = fitToPage(v);
      added.add(placed);
      taken.add(placed.bounds);
      x = placed.x + placed.width + gap;
    }
    _execute(AddElementsCommand(added));
    select(_elements.length - 1);
    _notify();
  }

  /// Bật / tắt con trỏ [label] (thêm tại ô đang chọn, mặc định ô 0).
  void toggleSimPointer(String label) => updateSelectedSim(
      (e) => e is SimArray ? e.togglePointer(label, at: simFocus ?? 0) : e);

  // ----- Ngăn xếp / hàng đợi / danh sách liên kết

  /// [Push] (ngăn xếp) / [Enqueue] (hàng đợi) / [Thêm node] (danh sách:
  /// chèn sau node đang chọn, không chọn node nào → thêm cuối) giá trị
  /// [value]. Trả về false nếu bỏ qua (rỗng / đầy / không hợp loại).
  bool simPush(String value) {
    final v = value.trim();
    final e = selectedSim;
    if (v.isEmpty || e == null) return false;
    switch (e) {
      case SimStack st when !st.isFull:
        _simFocus = null;
        updateSelectedSim((s) => (s as SimStack).push(v));
      case SimQueue q when !q.isFull:
        _simFocus = null;
        updateSelectedSim((s) => (s as SimQueue).enqueue(v));
      case SimLinkedList l when !l.isFull:
        final at = (simFocus ?? l.length - 1) + 1;
        updateSelectedSim((s) => (s as SimLinkedList).insertAt(at, v));
        _simFocus = at; // chèn liên tiếp → nối đuôi node vừa thêm
        _syncSelection();
      default:
        return false;
    }
    _notify();
    return true;
  }

  /// [Pop] (ngăn xếp) / [Dequeue] (hàng đợi) / [Xóa node] (danh sách: node
  /// đang chọn, không chọn → node cuối).
  void simPop() {
    final e = selectedSim;
    switch (e) {
      case SimStack st when !st.isEmpty:
        _simFocus = null;
        updateSelectedSim((s) => (s as SimStack).pop());
      case SimQueue q when !q.isEmpty:
        _simFocus = null;
        updateSelectedSim((s) => (s as SimQueue).dequeue());
      case SimLinkedList l when !l.isEmpty:
        final at = simFocus ?? l.length - 1;
        _simFocus = null;
        updateSelectedSim((s) => (s as SimLinkedList).removeAt(at));
      default:
        return;
    }
    _notify();
  }

  // ----- Bảng 2 chiều

  /// Thêm / bớt [rows] hàng và [cols] cột ở cuối bảng.
  void resizeSimMatrix({int rows = 0, int cols = 0}) => updateSelectedSim(
      (e) => e is SimMatrix ? e.resized(e.rows + rows, e.cols + cols) : e);

  // ----- Cây / đồ thị

  /// Cạnh đang chọn của đồ thị đang chọn, hoặc null.
  int? get simEdgeFocus {
    final e = selectedSim;
    final k = _simEdgeFocus;
    if (e is! SimGraph || k == null || k >= e.edges.length) return null;
    return k;
  }

  /// Đang ở chế độ [Nối cạnh].
  bool get simConnectMode => _connectMode && selectedSim is SimGraph;

  /// Bật / tắt chế độ [Nối cạnh]: bấm đỉnh A rồi đỉnh B → thêm cạnh A–B
  /// (đã có thì bỏ).
  void toggleSimConnect() {
    if (selectedSim is! SimGraph) return;
    _connectMode = !_connectMode;
    _connectFrom = null;
    _syncSelection();
    _notify();
  }

  /// [+ Đỉnh]: thêm đỉnh ở chỗ trống nhất, chọn luôn đỉnh đó.
  void addSimVertex() {
    final g = selectedSim;
    if (g is! SimGraph || g.isFull) return;
    final spot = freeVertexSpot(g);
    updateSelectedSim((s) => (s as SimGraph).addVertex(spot.fx, spot.fy));
    _simFocus = g.vertices.length;
    _simEdgeFocus = null;
    _syncSelection();
    _notify();
  }

  void toggleSimDirected() => updateSelectedSim(
      (e) => e is SimGraph ? e.copyWith(directed: !e.directed) : e);

  void toggleSimWeighted() =>
      updateSelectedSim((e) => e is SimGraph ? e.withWeighted(!e.weighted) : e);

  /// Đánh nhãn 0, 1, 2... ([letters] = false) hoặc A, B, C...
  void setSimLetters(bool letters) => updateSelectedSim(
      (e) => e is SimGraph ? _sameLabels(e.withLetters(letters), e) : e);

  static SimGraph _sameLabels(SimGraph next, SimGraph old) =>
      next.letters == old.letters && _sameList(next.cellValues, old.cellValues)
          ? old
          : next;

  /// Xóa cạnh / đỉnh đang chọn của đồ thị (nút Xóa hoặc phím Delete).
  /// Trả về false nếu không có gì để xóa.
  bool deleteSimGraphFocus() {
    final done = _deleteGraphFocus();
    if (done) _notify();
    return done;
  }

  bool _deleteGraphFocus() {
    final g = selectedSim;
    if (g is! SimGraph) return false;
    final k = simEdgeFocus;
    if (k != null) {
      _simEdgeFocus = null;
      updateSelectedSim((s) => (s as SimGraph).removeEdge(k));
      return true;
    }
    final v = simFocus;
    if (v != null) {
      _simFocus = null;
      _connectFrom = null;
      updateSelectedSim((s) => (s as SimGraph).removeVertex(v));
      return true;
    }
    return false;
  }

  /// Bấm đúp đồ thị: đỉnh → sửa nhãn; cạnh → sửa trọng số; chỗ trống →
  /// thêm đỉnh tại đó.
  void _activateGraph(int index, SimGraph g, Offset p) {
    final v = vertexAt(g, p.dx, p.dy);
    if (v != null) {
      startSimCellEdit(index, v);
      return;
    }
    final k = edgeAt(g, p.dx, p.dy, tolerance: 4 / camera.scale);
    if (k != null) {
      startSimCellEdit(index, -k - 1);
      return;
    }
    _setSelected(index);
    if (g.contains(p.dx, p.dy) && !g.isFull) {
      final f = graphFraction(g, p.dx, p.dy);
      updateSelectedSim((s) => (s as SimGraph).addVertex(f.fx, f.fy));
      _simFocus = g.vertices.length;
      _simEdgeFocus = null;
      _syncSelection();
    }
    _notify();
  }

  /// Bấm vào thân đồ thị (đầu lượt kéo): chế độ nối cạnh → chọn đỉnh đầu /
  /// đỉnh cuối; bấm đỉnh → kéo đỉnh; bấm cạnh → chọn cạnh; chỗ trống →
  /// kéo cả khung.
  void _beginGraphDrag(SimGraph g, Offset start) {
    final v = vertexAt(g, start.dx, start.dy, tolerance: 2 / camera.scale);
    if (_connectMode) {
      _dragFrozen = true;
      final from = _connectFrom;
      if (v == null || from == null || from >= g.vertices.length) {
        _connectFrom = v;
      } else if (v != from) {
        // Đang trong lượt kéo (_busy) → ghi lệnh trực tiếp, 1 bước Undo.
        final i = _dragIndex!;
        final next = g.toggleEdge(from, v);
        _execute(UpdateElementCommand(i, g, next));
        _dragOriginal = next;
        _connectFrom = null;
        final k = next.edgeIndex(from, v);
        _simEdgeFocus = k >= 0 ? k : null;
        _simFocus = null;
      }
      _syncSelection();
      return;
    }
    if (v != null) {
      _dragVertex = v;
      _simFocus = v;
      _simEdgeFocus = null;
    } else {
      _simFocus = null;
      _simEdgeFocus =
          edgeAt(g, start.dx, start.dy, tolerance: 4 / camera.scale);
    }
    _syncSelection();
  }

  // ----- Array vẽ tay → mảng mô phỏng

  /// [Nâng cấp thành Mảng mô phỏng]: giữ giá trị và vị trí hàng ô.
  void upgradeSelectedArray() => _updateSelected((e) {
        if (e is! ArrayElement) return e;
        final cell = SimElement.clampCell(e.height);
        final probe = SimArray(x: e.x, y: 0, values: e.values, cell: cell);
        return fitToPage(probe.moveTo(e.x, e.y - (probe.cellTop - probe.y)));
      });

  // ----- Kéo

  SimElement _draggedSim(SimElement o, SelectionHandle h, Offset p) {
    if (_dragFrozen) return o;
    final v = _dragVertex;
    if (v != null && o is SimGraph && v < o.vertices.length) {
      final d = p - _dragStart;
      if (d == Offset.zero) return o;
      final c = o.center(v);
      final f = graphFraction(o, c.x + d.dx, c.y + d.dy);
      return o.moveVertex(v, f.fx, f.fy);
    }
    final label = _dragPointer;
    if (label != null && o is SimArray) {
      final ptr = o.pointer(label);
      if (ptr == null) return o;
      final index = snapPointerIndex(o, p.dx);
      return index == ptr.index ? o : o.movePointer(label, index);
    }
    if (h == SelectionHandle.bottomRight) {
      // Đổi cỡ ô theo góc dưới-phải, không vượt mép trang.
      final scale = math.max((p.dx - o.x) / o.width, (p.dy - o.y) / o.height);
      final k = math.min(
          scale,
          math.min((PageLayout.pageWidth - o.x) / o.width,
              (PageGrowth.maxHeight - o.y) / o.height));
      return o.withCell(o.cell * k);
    }
    final d = p - _dragStart;
    final maxY = PageGrowth.maxHeight - o.height;
    return o.moveTo(
        DrawingController._clampX(o.x + d.dx, o.width),
        (o.y + d.dy)
            .clamp(math.min(0.0, maxY), math.max(0.0, maxY))
            .toDouble());
  }

  ArrayElement _draggedArray(ArrayElement o, Offset p) {
    final d = p - _dragStart;
    return ArrayElement(
      x: DrawingController._clampX(o.x + d.dx, o.width),
      y: o.y + d.dy,
      cellWidth: o.cellWidth,
      height: o.height,
      values: o.values,
      color: o.color,
      strokeWidth: o.strokeWidth,
    );
  }

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
