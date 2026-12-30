part of 'drawing_controller.dart';

/// Thao tác trên đối tượng Đại số (sơ đồ cây, bảng chéo, Venn, xúc xắc…).
///
/// - Bấm 1 lần lên đối tượng chưa chọn → chọn; kéo → di chuyển; 8 tay nắm
///   → đổi rộng / cao độc lập.
/// - Đã chọn: bấm 1 lần vào vùng → tô / đổi trạng thái (1 bước Undo); bấm
///   đúp vào ô → gõ sửa. Lưới xúc xắc: bấm-kéo quét để tô nhiều ô.
/// - Bấm đúp ngay sau một cú bấm tô: cú tô đó được hoàn lại (chỉ sửa ô).
extension AlgebraInteraction on DrawingController {
  /// Đối tượng Đại số đang chọn, hoặc null.
  AlgebraElement? get selectedAlgebra {
    final e = selectedElement;
    return e is AlgebraElement ? e : null;
  }

  /// Kẹp vào trang cao [pageHeight] (thu nhỏ khi lớn hơn trang). Mặc định
  /// trang dài nhất: trang tự giãn (PageGrowth) khi đối tượng lố mép dưới.
  static AlgebraElement fitToPage(AlgebraElement e,
      {double pageHeight = PageGrowth.maxHeight}) {
    const m = SimInteraction.pageMargin;
    var w = math.min(e.width, PageLayout.pageWidth - 2 * m);
    final maxH = pageHeight;
    var h = math.min(e.height, maxH - 2 * m);
    w = math.max(w, math.min(e.minWidth, PageLayout.pageWidth - 2 * m));
    h = math.max(h, math.min(e.minHeight, maxH - 2 * m));
    final x = e.x.clamp(m, PageLayout.pageWidth - m - w).toDouble();
    final y = e.y.clamp(m, maxH - m - h).toDouble();
    if (x == e.x && y == e.y && w == e.width && h == e.height) return e;
    return e.withFrame(x, y, w, h);
  }

  /// Chèn đối tượng (1 bước Undo), chọn luôn, chuyển sang công cụ Chọn.
  void insertAlgebra(AlgebraElement e) {
    if (isEditingText) commitTextEdit();
    if (_busy) return;
    // Chèn mới: vừa trong trang hiện tại (không tự làm trang dài ra).
    _execute(AddElementCommand(
        fitToPage(e, pageHeight: _stack.height(_activePage))));
    _tool = DrawingTool.select;
    select(_elements.length - 1);
    _notify();
  }

  /// Sửa đối tượng đang chọn — 1 bước Undo, vẫn giữ vừa trang.
  void updateSelectedAlgebra(AlgebraElement Function(AlgebraElement e) f) =>
      _updateSelected((e) {
        if (e is! AlgebraElement) return e;
        final next = f(e);
        return identical(next, e) ? e : fitToPage(next);
      });

  // ----- Ô sửa (bấm đúp)

  /// Mở ô nhập cho ô [slot] của đối tượng [index].
  void startAlgebraSlotEdit(int index, int slot) {
    if (isEditingText) commitTextEdit();
    final e = _elements[index];
    if (e is! AlgebraElement) return;
    final value = e.slotValue(slot);
    final s = algebraSlotById(e, slot);
    if (value == null || s == null) return;
    _setSelected(index);
    textInput
      ..language = null
      ..value = TextEditingValue(
        text: value,
        selection: TextSelection(baseOffset: 0, extentOffset: value.length),
      );
    textEdit.value = TextEditSession(
      id: ++_sessionId,
      x: s.box.x,
      y: s.box.y,
      fontSize: s.fontSize,
      color: AlgebraElement.defaultInk,
      algebraIndex: index,
      cell: slot,
      boxWidth: s.box.w,
      boxHeight: s.box.h,
    );
    if (e is CharacterElement && slot == CharacterElement.bubbleSlot) {
      _bubbleOriginal = e;
      textInput.addListener(_onBubbleTyping);
      _layoutBubble(e.bubbleFont);
    }
    _syncSelection();
    _notify();
  }

  // ----- Bong bóng thoại

  void _onBubbleTyping() {
    final s = textEdit.value;
    final i = s?.algebraIndex;
    if (s == null || i == null || !s.isBubble || i >= _elements.length) return;
    final e = _elements[i];
    // Chỉ dời con trỏ / bôi đen → không đo lại.
    if (e is CharacterElement && e.bubble != textInput.text) {
      _layoutBubble(s.font);
    }
  }

  /// Giãn bong bóng theo chữ đang gõ với kiểu [font]; ô nhập đi theo khung.
  void _layoutBubble(TextFont font) {
    final s = textEdit.value;
    final index = s?.algebraIndex;
    final original = _bubbleOriginal;
    if (s == null || index == null || original == null) return;
    final text = textInput.text;
    // Chưa đổi gì → giữ nguyên cỡ đã lưu.
    final next = text == original.bubble && font == original.bubbleFont
        ? original
        : _fitBubble(original, text, font);
    _elements[index] = next;
    final box = CharacterLayout(next).bubbleText;
    textEdit.value = TextEditSession(
      id: s.id,
      x: box.x,
      y: box.y,
      fontSize: CharacterRenderer.bubbleTextSize(next),
      color: s.color,
      algebraIndex: index,
      cell: s.cell,
      boxWidth: box.w,
      boxHeight: box.h,
      font: font,
      isBubble: true,
    );
    revision.value++;
    _notify();
  }

  static CharacterElement _fitBubble(
          CharacterElement e, String text, TextFont font) =>
      fitToPage(CharacterRenderer.fitBubble(e, text, font,
              PageLayout.pageWidth - 2 * SimInteraction.pageMargin))
          as CharacterElement;

  /// Ngừng theo dõi ô gõ; trả về nhân vật trước khi gõ.
  CharacterElement? _endBubbleEdit() {
    final original = _bubbleOriginal;
    _bubbleOriginal = null;
    textInput.removeListener(_onBubbleTyping);
    return original;
  }

  void _commitBubble(
      int index, CharacterElement original, TextFont font, String text) {
    _elements[index] = original;
    revision.value++;
    if (text != original.bubble || font != original.bubbleFont) {
      _execute(UpdateElementCommand(
          index, original, _fitBubble(original, text, font)));
    }
    _setSelected(index);
    _syncSelection();
    _notify();
  }

  void _commitAlgebraSlot(int index, int slot, String value) {
    if (index >= _elements.length) return;
    final e = _elements[index];
    if (e is! AlgebraElement) return;
    if (e.slotValue(slot) != value) {
      final next = e.withSlot(slot, value);
      if (!identical(next, e)) {
        _execute(UpdateElementCommand(index, e, fitToPage(next)));
      }
    }
    _setSelected(index);
    _syncSelection();
    _notify();
  }

  /// Tab khi đang sửa ô Đại số: lưu rồi sửa ô kế tiếp (theo thứ tự bố cục).
  bool editNextAlgebraSlot() {
    final s = textEdit.value;
    final index = s?.algebraIndex;
    final slot = s?.cell;
    if (s == null || index == null || slot == null) return false;
    commitTextEdit();
    final e = _elements[index];
    if (e is! AlgebraElement) return true;
    final slots = algebraSlots(e);
    final k = slots.indexWhere((x) => x.id == slot);
    if (k >= 0 && k + 1 < slots.length) {
      startAlgebraSlotEdit(index, slots[k + 1].id);
    }
    return true;
  }

  /// Bấm đúp đối tượng Đại số [index] tại [p]: hủy cú bấm tô ngay trước
  /// (nếu có), rồi sửa ô dưới điểm; không trúng ô → [onEditAlgebra] (đồ
  /// thị mở hộp thoại sửa hàm…).
  void _activateAlgebra(int index, AlgebraElement e, Offset p) {
    _revertPendingTap(index);
    final current = _elements[index] as AlgebraElement;
    final slot = algebraSlotAt(current, p.dx, p.dy);
    if (slot != null) {
      startAlgebraSlotEdit(index, slot.id);
      return;
    }
    final edit = onEditAlgebra;
    if (edit != null) {
      select(index);
      edit(index);
    }
  }

  // ----- Bấm vùng (tô / đổi trạng thái)

  /// Bấm 1 lần vào đối tượng đang chọn tại [p] → tô / đổi trạng thái vùng.
  void _tapAlgebra(int index, Offset p) {
    final e = _elements[index];
    if (e is! AlgebraElement) return;
    final region = algebraRegionAt(e, p.dx, p.dy);
    if (region == null) return;
    final next = e.tap(region);
    if (identical(next, e)) return;
    final cmd = UpdateElementCommand(index, e, next);
    _execute(cmd);
    _pendingTap = cmd;
    _syncSelection();
    _notify();
  }

  /// Hoàn lại cú bấm tô vừa rồi trên [index] (bấm đúp = sửa ô, không tô).
  void _revertPendingTap(int index) {
    final cmd = _pendingTap;
    _pendingTap = null;
    if (cmd == null || cmd.index != index || _undoStack.isEmpty) return;
    if (!identical(_undoStack.last, cmd)) return;
    if (!identical(_elements[index], cmd.after)) return;
    _undoStack.removeLast();
    _elements[index] = cmd.before;
    _changed();
  }

  // ----- Kéo tô (lưới xúc xắc)

  /// Bắt đầu quét tô tại [p] trên đối tượng đang chọn [index]: ô đầu tiên
  /// quyết định tô hay xóa cho cả lượt kéo. Trả về false nếu không trúng ô.
  bool beginAlgebraPaint(int index, Offset p) {
    final e = _elements[index];
    if (e is! DiceGrid) return false;
    final cell = algebraRegionAt(e, p.dx, p.dy);
    if (cell == null) return false;
    _paintIndex = index;
    _paintOriginal = e;
    _paintOn = !e.isMarked(cell);
    _elements[index] = e.withCell(cell, _paintOn);
    revision.value++;
    _notify();
    return true;
  }

  void algebraPaintTo(Offset p) {
    final i = _paintIndex;
    if (i == null) return;
    final e = _elements[i];
    if (e is! DiceGrid) return;
    final cell = algebraRegionAt(e, p.dx, p.dy);
    if (cell == null) return;
    final next = e.withCell(cell, _paintOn);
    if (identical(next, e)) return;
    _elements[i] = next;
    revision.value++;
    _notify();
  }

  /// Kết thúc lượt quét: cả lượt = 1 bước Undo.
  void endAlgebraPaint() {
    final i = _paintIndex;
    final original = _paintOriginal;
    _paintIndex = null;
    _paintOriginal = null;
    if (i == null || original == null) return;
    final current = _elements[i];
    if (identical(current, original)) return;
    _push(UpdateElementCommand(i, original, current));
  }

  bool get algebraPainting => _paintIndex != null;

  // ----- Thanh nổi

  void algebraClearMarks() => updateSelectedAlgebra((e) => switch (e) {
        ProbTree t => t.clearHighlights(),
        ContingencyTable t => t.clearMarks(),
        VennDiagram v => v.clearShading(),
        DiceGrid d => d.clearMarks(),
        NumberLineElement n => n.clearHatching(),
        _ => e,
      });
}
