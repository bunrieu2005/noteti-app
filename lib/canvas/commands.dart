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
