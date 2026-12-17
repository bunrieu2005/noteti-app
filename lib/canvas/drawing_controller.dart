import 'dart:collection';

import 'package:flutter/widgets.dart';

import '../geometry/hit_test.dart';
import '../geometry/point_filter.dart';
import '../geometry/shape_geometry.dart';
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

/// Phiên gõ chữ đang mở. [index] != null nghĩa là đang sửa chữ có sẵn.
class TextEditSession {
  const TextEditSession({
    required this.id,
    required this.index,
    required this.x,
    required this.y,
    required this.fontSize,
    required this.color,
  });

  final int id;
  final int? index;
  final double x;
  final double y;
  final double fontSize;
  final int color;
}

/// Trạng thái lớp động (tọa độ bảng): nét đang vẽ, hình đang kéo, con trỏ tẩy.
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

  int get color => _color;
  double get width => _width;
  bool get pressureSensitive => _pressureSensitive;
  Offset? get eraserPosition => _eraserPosition;
  ShapeElement? get draft => _draft;

  void start(StrokePoint first,
      {required int color,
      required double width,
      required bool pressureSensitive}) {
    _color = color;
    _width = width;
    _pressureSensitive = pressureSensitive;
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
    if (_points.isEmpty) return;
    _points.clear();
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
  bool _spaceHeld = false;
  bool _panning = false;

  DrawingTool get tool => _tool;
  int get color => _color;
  double get width => _width;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  bool get spaceHeld => _spaceHeld;
  bool get panning => _panning;
  bool get isEditingText => textEdit.value != null;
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

  bool get _busy =>
      active.points.isNotEmpty ||
      _shapeStart != null ||
      _erasing ||
      _moveIndex != null ||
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

  void endStroke() {
    if (active.points.isEmpty) return;
    final stroke = Stroke(
      points: active.points,
      color: active.color,
      width: active.width,
      pressureSensitive: active.pressureSensitive,
    );
    active.clear();
    _execute(AddElementCommand(stroke));
  }

  void cancelStroke() => active.clear();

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
  }

  void cancelShape() {
    _shapeStart = null;
    _shapeKind = null;
    active.setDraft(null);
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
        index: null,
        x: at.dx,
        // Đặt dòng đầu sao cho điểm bấm nằm giữa dòng.
        y: at.dy - fontSize * ElementRenderer.textLineHeight / 2,
        fontSize: fontSize,
        color: _color,
      );
    }
  }

  /// Xác nhận chữ đang gõ (Esc / bấm ra ngoài). Rỗng → không tạo / xóa chữ cũ.
  void commitTextEdit() {
    final s = textEdit.value;
    if (s == null) return;
    textEdit.value = null;
    final text = textInput.text;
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
