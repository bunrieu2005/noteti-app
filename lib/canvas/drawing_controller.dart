import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../geometry/array_recognizer.dart';
import '../geometry/hit_test.dart';
import '../geometry/point_filter.dart';
import '../geometry/shape_geometry.dart';
import '../geometry/shape_recognizer.dart';
import '../models/array_element.dart';
import '../models/element.dart';
import '../models/shape.dart';
import '../models/stroke.dart';
import '../models/stroke_point.dart';
import '../models/text_node.dart';
import 'camera.dart';
import 'commands.dart';
import 'element_renderer.dart';

enum DrawingTool {
  hand,
  pen,
  eraser,
  rectangle,
  ellipse,
  line,
  arrow,
  text;

  ShapeKind? get shapeKind => switch (this) {
        DrawingTool.rectangle => ShapeKind.rectangle,
        DrawingTool.ellipse => ShapeKind.ellipse,
        DrawingTool.line => ShapeKind.line,
        DrawingTool.arrow => ShapeKind.arrow,
        _ => null,
      };
}

/// Phiên gõ chữ đang mở.
///
/// - [index] != null: đang sửa [TextElement] có sẵn.
/// - [arrayIndex] != null: đang sửa ô [cell] của một [ArrayElement]
///   (khi đó [boxWidth] × [boxHeight] là kích thước ô).
class TextEditSession {
  const TextEditSession({
    required this.id,
    required this.x,
    required this.y,
    required this.fontSize,
    required this.color,
    this.index,
    this.arrayIndex,
    this.cell,
    this.boxWidth = 0,
    this.boxHeight = 0,
  });

  final int id;
  final int? index;
  final double x;
  final double y;
  final double fontSize;
  final int color;
  final int? arrayIndex;
  final int? cell;
  final double boxWidth;
  final double boxHeight;

  bool get isCell => arrayIndex != null;
}

/// Trạng thái lớp động (tọa độ bảng): nét đang vẽ, hình đang kéo,
/// hình nắn xem trước và con trỏ tẩy.
///
/// Tách khỏi [DrawingController] để mỗi lần di bút chỉ lớp động vẽ lại.
class ActiveLayer extends ChangeNotifier {
  final List<StrokePoint> _points = <StrokePoint>[];
  late final List<StrokePoint> points = UnmodifiableListView(_points);

  int _color = 0xFF000000;
  double _width = 1;
  bool _pressureSensitive = false;
  Offset? _eraserPosition;
  ShapeElement? _draft;
  ShapeElement? _snapPreview;

  int get color => _color;
  double get width => _width;
  bool get pressureSensitive => _pressureSensitive;
  Offset? get eraserPosition => _eraserPosition;
  ShapeElement? get draft => _draft;

  /// Hình đã nắn đang xem trước (thay cho nét tay khi đang giữ yên).
  ShapeElement? get snapPreview => _snapPreview;

  void start(StrokePoint first,
      {required int color,
      required double width,
      required bool pressureSensitive}) {
    _color = color;
    _width = width;
    _pressureSensitive = pressureSensitive;
    _snapPreview = null;
    _points
      ..clear()
      ..add(first);
    notifyListeners();
  }

  void add(StrokePoint p) {
    _points.add(p);
    notifyListeners();
  }

  void clear() {
    if (_points.isEmpty && _snapPreview == null) return;
    _points.clear();
    _snapPreview = null;
    notifyListeners();
  }

  void showEraser(Offset worldPosition) {
    _eraserPosition = worldPosition;
    notifyListeners();
  }

  void hideEraser() {
    if (_eraserPosition == null) return;
    _eraserPosition = null;
    notifyListeners();
  }

  void setDraft(ShapeElement? draft) {
    if (draft == null && _draft == null) return;
    _draft = draft;
    notifyListeners();
  }

  void setSnapPreview(ShapeElement? preview) {
    if (preview == null && _snapPreview == null) return;
    _snapPreview = preview;
    notifyListeners();
  }
}

/// Bộ điều khiển trung tâm của bảng vẽ. Mọi tọa độ nhận vào là tọa độ bảng.
///
/// - Bản thân nó notify khi công cụ / màu / độ dày / undo-redo / con trỏ đổi.
/// - [revision] tăng khi danh sách phần tử đổi → lớp tĩnh vẽ lại.
/// - [active] notify khi nét/hình đang vẽ đổi → chỉ lớp động vẽ lại.
/// - [camera] notify khi pan/zoom.
class DrawingController extends ChangeNotifier {
  /// Bán kính tẩy theo pixel màn hình (không đổi cảm giác khi zoom).
  static const double eraserRadius = 10;

  /// Vùng bắt tay nắm cạnh phải Array (pixel màn hình).
  static const double resizeHandleTolerance = 6;
  static const double minWidth = 1;
  static const double maxWidth = 24;

  final List<CanvasElement> _elements = <CanvasElement>[];
  late final List<CanvasElement> elements = UnmodifiableListView(_elements);

  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  final ActiveLayer active = ActiveLayer();
  final Camera camera = Camera();

  /// Phiên gõ chữ hiện tại (null = không gõ).
  final ValueNotifier<TextEditSession?> textEdit =
      ValueNotifier<TextEditSession?>(null);
  final TextEditingController textInput = TextEditingController();

  final List<DrawCommand> _undoStack = <DrawCommand>[];
  final List<DrawCommand> _redoStack = <DrawCommand>[];

  DrawingTool _tool = DrawingTool.pen;
  int _color = 0xFF1F1F1F;
  double _width = 3;
  bool _smartShape = true;
  bool _spaceHeld = false;
  bool _panning = false;
  bool _hoverResize = false;

  DrawingTool get tool => _tool;
  int get color => _color;
  double get width => _width;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  bool get spaceHeld => _spaceHeld;
  bool get panning => _panning;
  bool get isEditingText => textEdit.value != null;

  /// Bật nắn nét (Draw & Hold) và tự gộp Array.
  bool get smartShape => _smartShape;

  /// Con trỏ đang ở tay nắm cạnh phải Array, hoặc đang kéo giãn.
  bool get resizeCursor => _hoverResize || _resizeIndex != null;

  /// Chỉ số [TextElement] đang được sửa (ẩn khỏi lớp tĩnh).
  int? get editingIndex => textEdit.value?.index;

  /// Cỡ chữ cho chữ mới, đi theo thanh trượt độ dày (3 → 20px).
  double get textFontSize => (14 + _width * 2).clamp(14.0, 64.0);

  set tool(DrawingTool value) {
    if (_tool == value) return;
    _tool = value;
    notifyListeners();
  }

  /// Chọn màu: nếu đang ở công cụ không dùng màu (hand/eraser) thì về bút.
  set color(int value) {
    _color = value;
    if (_tool == DrawingTool.hand || _tool == DrawingTool.eraser) {
      _tool = DrawingTool.pen;
    }
    notifyListeners();
  }

  set width(double value) {
    _width = value.clamp(minWidth, maxWidth);
    notifyListeners();
  }

  set smartShape(bool value) {
    if (_smartShape == value) return;
    _smartShape = value;
    if (!value) cancelSnapPreview();
    notifyListeners();
  }

  set spaceHeld(bool value) {
    if (_spaceHeld == value) return;
    _spaceHeld = value;
    notifyListeners();
  }

  set panning(bool value) {
    if (_panning == value) return;
    _panning = value;
    notifyListeners();
  }

  set hoverResize(bool value) {
    if (_hoverResize == value) return;
    _hoverResize = value;
    notifyListeners();
  }

  bool get _busy =>
      active.points.isNotEmpty ||
      _shapeStart != null ||
      _erasing ||
      _moveIndex != null ||
      _resizeIndex != null ||
      isEditingText;

  // ---------------------------------------------------------------- Bút

  void beginStroke(StrokePoint p, {required bool pressureSensitive}) {
    active.start(p,
        color: _color, width: _width, pressureSensitive: pressureSensitive);
  }

  void extendStroke(StrokePoint p) {
    final pts = active.points;
    if (pts.isEmpty ||
        !shouldAddPoint(pts.last, p,
            minDistance: defaultMinPointDistance / camera.scale)) {
      return;
    }
    active.add(p);
  }

  /// Kết thúc nét. Nếu nét được nắn → 2 bước undo: nét tay, rồi nắn.
  /// Sau đó thử gộp Array (thêm 1 bước undo nếu gộp).
  void endStroke() {
    final pts = active.points;
    if (pts.isEmpty) return;
    // Chạm bút gần như không di chuyển trong ô Array (vd. cú bấm đầu của
    // bấm đúp) → không để lại chấm mực.
    final tapRadius = 3 / camera.scale;
    final first = pts.first;
    final isTap = pts.every((p) =>
        (p.x - first.x).abs() <= tapRadius &&
        (p.y - first.y).abs() <= tapRadius);
    if (isTap && arrayCellAt(Offset(first.x, first.y)) != null) {
      active.clear();
      return;
    }
    final stroke = Stroke(
      points: pts,
      color: active.color,
      width: active.width,
      pressureSensitive: active.pressureSensitive,
    );
    // Bật Smart Shape → nắn ngay khi nhấc bút, không cần giữ yên.
    final preview =
        active.snapPreview ?? (_smartShape ? recognizeShape(stroke) : null);
    active.clear();
    _execute(AddElementCommand(stroke));

    final index = _elements.length - 1;
    if (preview != null) {
      _execute(ReplaceElementsCommand.of(_elements, [index], preview,
          anchor: index));
    }
    if (_smartShape) _tryMergeArray(index);
  }

  void cancelStroke() => active.clear();

  /// Gọi khi bút giữ yên đủ lâu: nhận diện nét đang vẽ và hiện hình xem trước.
  bool trySnapActiveStroke() {
    if (!_smartShape || active.points.length < 3) return false;
    final shape = recognizeShape(Stroke(
      points: active.points,
      color: active.color,
      width: active.width,
    ));
    if (shape == null) return false;
    active.setSnapPreview(shape);
    return true;
  }

  /// Bút di chuyển tiếp sau khi đã nắn → hủy nắn, quay lại nét tay.
  void cancelSnapPreview() => active.setSnapPreview(null);

  // --------------------------------------------------------- Hình khối

  Offset? _shapeStart;
  ShapeKind? _shapeKind;

  void beginShape(ShapeKind kind, Offset start) {
    _shapeKind = kind;
    _shapeStart = start;
  }

  void updateShape(Offset end, {bool constrain = false}) {
    final start = _shapeStart;
    final kind = _shapeKind;
    if (start == null || kind == null) return;
    var (x2, y2) = (end.dx, end.dy);
    if (constrain) {
      (x2, y2) = constrainShapeEnd(kind, start.dx, start.dy, x2, y2);
    }
    active.setDraft(ShapeElement(
      kind: kind,
      x1: start.dx,
      y1: start.dy,
      x2: x2,
      y2: y2,
      color: _color,
      width: _width,
    ));
  }

  void endShape() {
    final draft = active.draft;
    _shapeStart = null;
    _shapeKind = null;
    active.setDraft(null);
    if (draft == null) return;
    // Bỏ qua cú bấm nhầm (kéo quá ngắn).
    final minSize = 3 / camera.scale;
    final w = (draft.x2 - draft.x1).abs();
    final h = (draft.y2 - draft.y1).abs();
    final tooSmall = draft.kind == ShapeKind.line ||
            draft.kind == ShapeKind.arrow
        ? w < minSize && h < minSize
        : w < minSize || h < minSize;
    if (tooSmall) return;
    _execute(AddElementCommand(draft));
    if (_smartShape) _tryMergeArray(_elements.length - 1);
  }

  void cancelShape() {
    _shapeStart = null;
    _shapeKind = null;
    active.setDraft(null);
  }

  // --------------------------------------------------------------- Array

  /// Gộp khung + vạch dọc thành Array (1 bước undo riêng).
  void _tryMergeArray(int index) {
    final merge = findArrayMerge(_elements, index);
    if (merge == null) return;
    _execute(ReplaceElementsCommand.of(_elements, merge.indices, merge.result,
        anchor: merge.anchor));
  }

  /// (chỉ số Array, ô) dưới điểm [world], Array trên cùng được ưu tiên.
  (int, int)? arrayCellAt(Offset world) {
    for (var i = _elements.length - 1; i >= 0; i--) {
      final e = _elements[i];
      if (e is ArrayElement) {
        final cell = e.cellAt(world.dx, world.dy);
        if (cell != null) return (i, cell);
      }
    }
    return null;
  }

  /// Chỉ số Array có tay nắm cạnh phải dưới điểm [world].
  int? arrayRightEdgeAt(Offset world) {
    final tolerance = resizeHandleTolerance / camera.scale;
    for (var i = _elements.length - 1; i >= 0; i--) {
      final e = _elements[i];
      if (e is ArrayElement && e.nearRightEdge(world.dx, world.dy, tolerance)) {
        return i;
      }
    }
    return null;
  }

  int? _resizeIndex;
  ArrayElement? _resizeOriginal;

  void beginArrayResize(int index) {
    _resizeIndex = index;
    _resizeOriginal = _elements[index] as ArrayElement;
    notifyListeners();
  }

  /// Kéo cạnh phải tới [world].
  /// - Mặc định: thêm/bớt ô (bước = độ rộng 1 ô), tối thiểu 1 ô.
  /// - [stretch] (Shift): giữ số ô, giãn đều độ rộng.
  void resizeArrayTo(Offset world, {bool stretch = false}) {
    final i = _resizeIndex;
    final a = _resizeOriginal;
    if (i == null || a == null) return;
    final newWidth = world.dx - a.x;
    final ArrayElement next;
    if (stretch) {
      final cw = math.max(ArrayElement.minCellWidth, newWidth / a.cellCount);
      next = a.copyWith(cellWidth: cw);
    } else {
      final count = math.max(1, (newWidth / a.cellWidth).round());
      // Luôn tính từ giá trị gốc: thu nhỏ rồi kéo ra lại không mất dữ liệu.
      final values = count <= a.cellCount
          ? a.values.sublist(0, count)
          : [...a.values, ...List<String>.filled(count - a.cellCount, '')];
      next = a.copyWith(values: values);
    }
    final current = _elements[i] as ArrayElement;
    if (current.cellCount == next.cellCount &&
        current.cellWidth == next.cellWidth) {
      return;
    }
    _elements[i] = next;
    revision.value++;
  }

  void endArrayResize() {
    final i = _resizeIndex;
    final original = _resizeOriginal;
    _resizeIndex = null;
    _resizeOriginal = null;
    if (i == null || original == null) return;
    final current = _elements[i];
    if (identical(current, original)) {
      notifyListeners();
      return;
    }
    _push(UpdateElementCommand(i, original, current));
  }

  // ---------------------------------------------------------------- Tẩy

  bool _erasing = false;
  Offset _lastErase = Offset.zero;
  final List<RemovedElement> _erased = <RemovedElement>[];

  void beginErase(Offset p) {
    _erasing = true;
    _erased.clear();
    _lastErase = p;
    _eraseAlong(p, p);
    active.showEraser(p);
  }

  void eraseTo(Offset p) {
    if (!_erasing) return;
    _eraseAlong(_lastErase, p);
    _lastErase = p;
    active.showEraser(p);
  }

  void endErase() {
    if (!_erasing) return;
    _erasing = false;
    active.hideEraser();
    if (_erased.isEmpty) return;
    _push(RemoveElementsCommand(_erased));
    _erased.clear();
  }

  /// Xóa ngay mọi phần tử chạm đường quét để có phản hồi tức thì.
  void _eraseAlong(Offset a, Offset b) {
    final radius = eraserRadius / camera.scale;
    var changed = false;
    for (var i = _elements.length - 1; i >= 0; i--) {
      if (elementHitBySegment(_elements[i], a.dx, a.dy, b.dx, b.dy, radius)) {
        _erased.add(RemovedElement(i, _elements.removeAt(i)));
        changed = true;
      }
    }
    if (changed) revision.value++;
  }

  // ------------------------------------------------------------- Văn bản

  int _sessionId = 0;
  int? _moveIndex;
  TextElement? _moveOriginal;
  Offset _moveStart = Offset.zero;

  /// Chữ trên cùng nằm dưới điểm [world], hoặc null.
  int? textIndexAt(Offset world) {
    final tolerance = 4 / camera.scale;
    for (var i = _elements.length - 1; i >= 0; i--) {
      final e = _elements[i];
      if (e is TextElement &&
          e.bounds.inflate(tolerance).contains(world.dx, world.dy)) {
        return i;
      }
    }
    return null;
  }

  /// Mở ô gõ chữ: sửa chữ tại [index], hoặc tạo chữ mới tại [at].
  void startTextEdit({int? index, required Offset at}) {
    if (isEditingText) commitTextEdit();
    if (index != null) {
      final t = _elements[index] as TextElement;
      textInput.value = TextEditingValue(
        text: t.text,
        selection: TextSelection.collapsed(offset: t.text.length),
      );
      textEdit.value = TextEditSession(
        id: ++_sessionId,
        index: index,
        x: t.x,
        y: t.y,
        fontSize: t.fontSize,
        color: t.color,
      );
    } else {
      final fontSize = textFontSize;
      textInput.clear();
      textEdit.value = TextEditSession(
        id: ++_sessionId,
        x: at.dx,
        // Đặt dòng đầu sao cho điểm bấm nằm giữa dòng.
        y: at.dy - fontSize * ElementRenderer.textLineHeight / 2,
        fontSize: fontSize,
        color: _color,
      );
    }
  }

  /// Mở ô gõ giá trị cho ô [cell] của Array tại [arrayIndex].
  void startCellEdit(int arrayIndex, int cell) {
    if (isEditingText) commitTextEdit();
    final a = _elements[arrayIndex] as ArrayElement;
    final value = a.values[cell];
    textInput.value = TextEditingValue(
      text: value,
      selection: TextSelection(baseOffset: 0, extentOffset: value.length),
    );
    textEdit.value = TextEditSession(
      id: ++_sessionId,
      x: a.x + cell * a.cellWidth,
      y: a.y,
      fontSize: a.fontSize,
      color: a.color,
      arrayIndex: arrayIndex,
      cell: cell,
      boxWidth: a.cellWidth,
      boxHeight: a.height,
    );
  }

  /// Xác nhận chữ đang gõ (Esc / Enter ở ô Array / bấm ra ngoài).
  /// Chữ rỗng → không tạo / xóa chữ cũ.
  void commitTextEdit() {
    final s = textEdit.value;
    if (s == null) return;
    textEdit.value = null;
    final text = textInput.text;

    final arrayIndex = s.arrayIndex;
    final cell = s.cell;
    if (arrayIndex != null && cell != null) {
      final a = _elements[arrayIndex] as ArrayElement;
      final value = text.trim();
      if (a.values[cell] == value) return;
      final values = List<String>.of(a.values)..[cell] = value;
      _execute(
          UpdateElementCommand(arrayIndex, a, a.copyWith(values: values)));
      return;
    }

    final index = s.index;
    if (text.trim().isEmpty) {
      if (index != null) {
        final removed = _elements.removeAt(index);
        _push(RemoveElementsCommand([RemovedElement(index, removed)]));
      }
      return;
    }

    final size = ElementRenderer.measureText(text, s.fontSize);
    final element = TextElement(
      x: s.x,
      y: s.y,
      text: text,
      fontSize: s.fontSize,
      color: s.color,
      width: size.width,
      height: size.height,
    );
    if (index == null) {
      _execute(AddElementCommand(element));
    } else {
      final old = _elements[index] as TextElement;
      if (old.text == text) return;
      _execute(UpdateElementCommand(index, old, element));
    }
  }

  void beginMoveText(int index, Offset worldStart) {
    _moveIndex = index;
    _moveOriginal = _elements[index] as TextElement;
    _moveStart = worldStart;
  }

  void moveTextTo(Offset world) {
    final i = _moveIndex;
    final original = _moveOriginal;
    if (i == null || original == null) return;
    final d = world - _moveStart;
    _elements[i] = original.copyWith(x: original.x + d.dx, y: original.y + d.dy);
    revision.value++;
  }

  void endMoveText() {
    final i = _moveIndex;
    final original = _moveOriginal;
    _moveIndex = null;
    _moveOriginal = null;
    if (i == null || original == null) return;
    final current = _elements[i];
    if (identical(current, original)) return;
    _push(UpdateElementCommand(i, original, current));
  }

  // ---------------------------------------------------------- Tài liệu

  /// Thay toàn bộ nội dung bảng (Bảng mới / Mở file). Xóa lịch sử Undo.
  void loadElements(List<CanvasElement> elements) {
    textEdit.value = null;
    active
      ..clear()
      ..setDraft(null)
      ..hideEraser();
    _shapeStart = null;
    _shapeKind = null;
    _erasing = false;
    _moveIndex = null;
    _resizeIndex = null;
    _elements
      ..clear()
      ..addAll(elements);
    _undoStack.clear();
    _redoStack.clear();
    _changed();
  }

  // ---------------------------------------------------------- Undo/Redo

  void undo() {
    if (_busy || _undoStack.isEmpty) return;
    final cmd = _undoStack.removeLast()..revert(_elements);
    _redoStack.add(cmd);
    _changed();
  }

  void redo() {
    if (_busy || _redoStack.isEmpty) return;
    final cmd = _redoStack.removeLast()..apply(_elements);
    _undoStack.add(cmd);
    _changed();
  }

  void _execute(DrawCommand cmd) {
    cmd.apply(_elements);
    _push(cmd);
  }

  /// Ghi lệnh đã được áp dụng vào lịch sử.
  void _push(DrawCommand cmd) {
    _undoStack.add(cmd);
    _redoStack.clear();
    _changed();
  }

  void _changed() {
    revision.value++;
    notifyListeners();
  }

  @override
  void dispose() {
    active.dispose();
    camera.dispose();
    revision.dispose();
    textEdit.dispose();
    textInput.dispose();
    super.dispose();
  }
}
