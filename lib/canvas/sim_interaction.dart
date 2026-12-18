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

  /// Thu nhỏ ô cho vừa trang rồi kẹp vị trí vào trong trang.
  static SimElement fitToPage(SimElement e) {
    const availW = PageLayout.pageWidth - 2 * pageMargin;
    const availH = PageLayout.pageHeight - 2 * pageMargin;
    final k = math.min(1.0, math.min(availW / e.width, availH / e.height));
    var r = k < 1 ? e.withCell(e.cell * k) : e;
    double clamp(double v, double size, double page) {
      final max = page - pageMargin - size;
      return max <= pageMargin ? pageMargin : v.clamp(pageMargin, max);
    }

    final x = clamp(r.x, r.width, PageLayout.pageWidth);
    final y = clamp(r.y, r.height, PageLayout.pageHeight);
    if (x != r.x || y != r.y) r = r.moveTo(x, y);
    return r;
  }

  /// Chèn đối tượng mô phỏng (1 bước Undo), chọn luôn và chuyển sang công
  /// cụ Chọn để thao tác ngay.
  void insertSim(SimElement e) {
    if (isEditingText) commitTextEdit();
    if (_busy) return;
    _execute(AddElementCommand(fitToPage(e)));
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

  // ----- Màu ô

  /// Tô màu [mark] cho ô đang chọn.
  void setFocusedMark(CellMark mark) {
    final f = simFocus;
    if (f == null) return;
    updateSelectedSim((e) => _withMark(e, f, mark));
  }

  /// Bỏ màu mọi ô của đối tượng đang chọn.
  void clearSimMarks() => updateSelectedSim((e) => switch (e) {
        SimArray a when a.marks.any((m) => m != CellMark.none) =>
          a.clearMarks(),
        SimMatrix m when m.marks.any((k) => k != CellMark.none) =>
          m.clearMarks(),
        _ => e,
      });

  static CellMark? _markOf(SimElement e, int cell) => switch (e) {
        SimArray a => a.marks[cell],
        SimMatrix m => m.marks[cell],
        _ => null,
      };

  static SimElement _withMark(SimElement e, int cell, CellMark mark) =>
      switch (e) {
        SimArray a when a.marks[cell] != mark => a.withMark(cell, mark),
        SimMatrix m when m.marks[cell] != mark => m.withMark(cell, mark),
        _ => e,
      };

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
      final mark = _markOf(e, cell)!;
      updateSelectedSim((s) => _withMark(s, cell, mark.next));
      _syncSelection();
      _notify();
      return true;
    }
    return false;
  }

  // ----- Giá trị ô

  /// Mở ô nhập giá trị cho ô [cell] của đối tượng [index].
  void startSimCellEdit(int index, int cell) {
    if (isEditingText) commitTextEdit();
    final e = _elements[index];
    if (e is! SimElement || cell < 0 || cell >= simCellCount(e)) return;
    final value = switch (e) {
      SimArray a => a.values[cell],
      SimMatrix m => m.values[cell],
      _ => '',
    };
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

  void _commitSimCell(int index, int cell, String value) {
    final e = _elements[index];
    final SimElement next = switch (e) {
      SimArray a when a.values[cell] != value => a.withValue(cell, value),
      SimMatrix m when m.values[cell] != value => m.withValue(cell, value),
      _ => e as SimElement,
    };
    if (!identical(next, e)) {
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
    if (e is SimElement && cell + 1 < simCellCount(e)) {
      startSimCellEdit(index, cell + 1);
    }
    return true;
  }

  /// Bấm đúp đối tượng [index] tại [p]: mô phỏng → lật con trỏ / sửa ô;
  /// Array vẽ tay → sửa ô; còn lại như [activate].
  void activateAt(int index, Offset p) {
    if (index < 0 || index >= _elements.length) return;
    final e = _elements[index];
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

  /// Bật / tắt con trỏ [label] (thêm tại ô đang chọn, mặc định ô 0).
  void toggleSimPointer(String label) => updateSelectedSim(
      (e) => e is SimArray ? e.togglePointer(label, at: simFocus ?? 0) : e);

  // ----- Bảng 2 chiều

  /// Thêm / bớt [rows] hàng và [cols] cột ở cuối bảng.
  void resizeSimMatrix({int rows = 0, int cols = 0}) => updateSelectedSim(
      (e) => e is SimMatrix ? e.resized(e.rows + rows, e.cols + cols) : e);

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
              (PageLayout.pageHeight - o.y) / o.height));
      return o.withCell(o.cell * k);
    }
    final d = p - _dragStart;
    final maxY = PageLayout.pageHeight - o.height;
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
