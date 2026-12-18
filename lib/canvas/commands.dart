import '../models/element.dart';

/// Lệnh thay đổi danh sách phần tử — nền tảng cho undo/redo gọn nhẹ.
abstract interface class DrawCommand {
  void apply(List<CanvasElement> elements);
  void revert(List<CanvasElement> elements);
}

class AddElementCommand implements DrawCommand {
  AddElementCommand(this.element);

  final CanvasElement element;

  @override
  void apply(List<CanvasElement> elements) => elements.add(element);

  @override
  void revert(List<CanvasElement> elements) => elements.removeLast();
}

/// Thêm nhiều phần tử vào cuối trong 1 bước (vd: tạo vài biến cùng lúc).
class AddElementsCommand implements DrawCommand {
  AddElementsCommand(List<CanvasElement> added)
      : added = List<CanvasElement>.unmodifiable(added);

  final List<CanvasElement> added;

  @override
  void apply(List<CanvasElement> elements) => elements.addAll(added);

  @override
  void revert(List<CanvasElement> elements) =>
      elements.removeRange(elements.length - added.length, elements.length);
}

/// Một phần tử bị xóa cùng vị trí của nó tại thời điểm xóa.
class RemovedElement {
  const RemovedElement(this.index, this.element);

  final int index;
  final CanvasElement element;
}

/// Một lượt kéo tẩy = một lệnh, có thể xóa nhiều phần tử.
///
/// [removed] theo đúng thứ tự xóa, nên phát lại tuần tự là chính xác.
class RemoveElementsCommand implements DrawCommand {
  RemoveElementsCommand(List<RemovedElement> removed)
      : removed = List<RemovedElement>.unmodifiable(removed);

  final List<RemovedElement> removed;

  @override
  void apply(List<CanvasElement> elements) {
    for (final r in removed) {
      elements.removeAt(r.index);
    }
  }

  @override
  void revert(List<CanvasElement> elements) {
    for (final r in removed.reversed) {
      elements.insert(r.index, r.element);
    }
  }
}

/// Thay nhiều phần tử bằng một phần tử trong 1 bước (nắn nét, gộp Array).
///
/// [replacement] được đặt tại vị trí của phần tử [anchor] để giữ thứ tự lớp.
class ReplaceElementsCommand implements DrawCommand {
  factory ReplaceElementsCommand.of(
    List<CanvasElement> elements,
    Iterable<int> indices,
    CanvasElement replacement, {
    required int anchor,
  }) {
    // Xóa theo chỉ số giảm dần → mỗi chỉ số vẫn đúng khi phát lại tuần tự.
    final sorted = indices.toSet().toList()..sort((a, b) => b.compareTo(a));
    final insertAt = anchor - sorted.where((i) => i < anchor).length;
    return ReplaceElementsCommand._(
      [for (final i in sorted) RemovedElement(i, elements[i])],
      insertAt,
      replacement,
    );
  }

  ReplaceElementsCommand._(
      List<RemovedElement> removed, this.insertAt, this.replacement)
      : removed = List<RemovedElement>.unmodifiable(removed);

  final List<RemovedElement> removed;
  final int insertAt;
  final CanvasElement replacement;

  @override
  void apply(List<CanvasElement> elements) {
    for (final r in removed) {
      elements.removeAt(r.index);
    }
    elements.insert(insertAt, replacement);
  }

  @override
  void revert(List<CanvasElement> elements) {
    elements.removeAt(insertAt);
    for (final r in removed.reversed) {
      elements.insert(r.index, r.element);
    }
  }
}

/// Thay một phần tử tại [index] (sửa nội dung chữ, di chuyển chữ...).
class UpdateElementCommand implements DrawCommand {
  UpdateElementCommand(this.index, this.before, this.after);

  final int index;
  final CanvasElement before;
  final CanvasElement after;

  @override
  void apply(List<CanvasElement> elements) => elements[index] = after;

  @override
  void revert(List<CanvasElement> elements) => elements[index] = before;
}
