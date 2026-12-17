import '../canvas/commands.dart';
import 'element.dart';

/// Một trang của cuốn vở: danh sách đối tượng (tọa độ trong trang) và lịch sử
/// Undo/Redo riêng của trang đó.
class PageDocument {
  PageDocument({String? id, List<CanvasElement>? elements})
      : id = id ?? newId(),
        elements = elements ?? <CanvasElement>[];

  /// Khóa ổn định của trang (giữ nguyên khi lưu / mở file).
  final String id;

  final List<CanvasElement> elements;
  final List<DrawCommand> undoStack = <DrawCommand>[];
  final List<DrawCommand> redoStack = <DrawCommand>[];

  bool get isEmpty => elements.isEmpty;

  static int _counter = 0;

  /// Id ngắn, đủ duy nhất trong máy (không cần package uuid).
  static String newId() =>
      'p${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${(_counter++).toRadixString(36)}';
}
