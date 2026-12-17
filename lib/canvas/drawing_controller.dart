import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../geometry/array_recognizer.dart';
import '../geometry/hit_test.dart';
import '../geometry/image_geometry.dart';
import '../geometry/point_filter.dart';
import '../geometry/shape_geometry.dart';
import '../geometry/shape_recognizer.dart';
import '../models/array_element.dart';
import '../models/element.dart';
import '../models/image_element.dart';
import '../models/page_document.dart';
import '../models/shape.dart';
import '../models/stroke.dart';
import '../models/stroke_point.dart';
import '../models/text_node.dart';
import 'camera.dart';
import 'commands.dart';
import 'element_renderer.dart';
import 'page_layout.dart';

enum DrawingTool {
  /// Chọn / kéo / đổi cỡ / xóa ảnh.
  select,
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

/// Yêu cầu cuộn tới trang [page]; mỗi yêu cầu là một object mới để
/// [ValueNotifier] luôn báo, kể cả khi trùng trang.
class PageJump {
  PageJump(this.page);

  final int page;
}

/// Con trỏ chuột khi rê trên ảnh.
enum ImageHover { none, move, resizeNwse, resizeNesw }

/// Trạng thái lớp động (tọa độ trong trang đang chọn): nét đang vẽ, hình đang kéo,
/// hình nắn xem trước, con trỏ tẩy và khung ảnh đang chọn.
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

  Rect? _selection;

  /// Khung ảnh đang chọn (viền nét đứt + 4 nút góc), null = không chọn.
  Rect? get selection => _selection;

  /// Không có gì để vẽ (không nét, hình nháp, hình nắn, vòng tẩy, vùng chọn).
  bool get isEmpty =>
      _points.isEmpty &&
      _draft == null &&
      _snapPreview == null &&
      _eraserPosition == null &&
      _selection == null;

  void setSelection(Rect? rect) {
    if (rect == _selection) return;
    _selection = rect;
    notifyListeners();
  }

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

/// Bộ điều khiển trung tâm của cuốn vở. Mọi tọa độ nhận vào là tọa độ
/// **trong trang đang chọn** ([activePageIndex]); [InputRouter] lo quy đổi.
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

  final List<PageDocument> _pages = <PageDocument>[PageDocument()];
  late final List<PageDocument> pages = UnmodifiableListView(_pages);
  int _activePage = 0;

  PageDocument get _page => _pages[_activePage];
  List<CanvasElement> get _elements => _page.elements;
  List<DrawCommand> get _undoStack => _page.undoStack;
  List<DrawCommand> get _redoStack => _page.redoStack;

  /// Phần tử của trang đang chọn (tọa độ trong trang).
  List<CanvasElement> get elements => UnmodifiableListView(_page.elements);

  /// Trang đang chọn: mọi thao tác vẽ / undo / redo áp lên trang này.
  int get activePageIndex => _activePage;
  int get pageCount => _pages.length;

  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  final ActiveLayer active = ActiveLayer();
  final Camera camera = Camera();

  bool _overview = false;

  /// Chế độ Tổng quan: vùng canvas hiện lưới thu nhỏ mọi trang thay cho
  /// trang đang viết. Tắt → Chế độ Viết (cuộn dọc).
  bool get overview => _overview;

  set overview(bool value) {
    if (_overview == value) return;
    if (value) {
      if (isEditingText) commitTextEdit();
      if (_busy) return;
    } else {
      _revealActivePage();
    }
    _overview = value;
    notifyListeners();
  }

  /// Về Chế độ Viết: trang đang chọn không nằm giữa khung (vd. vừa xóa / thêm
  /// trang trong Tổng quan) → hiện ngay trang đó. Đang ở đúng trang thì giữ
  /// nguyên chỗ đang viết.
  void _revealActivePage() {
    if (camera.viewport.isEmpty) return;
    final center = camera.toWorld(camera.viewportCenter);
    if (PageLayout.nearestPage(center.dy, _pages.length) != _activePage) {
      camera.scrollToPage(_activePage);
    }
  }

  /// Phiên gõ chữ hiện tại (null = không gõ), tọa độ trong trang đang chọn.
  final ValueNotifier<TextEditSession?> textEdit =
      ValueNotifier<TextEditSession?>(null);
  final TextEditingController textInput = TextEditingController();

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
    // Đổi sang công cụ vẽ → bỏ chọn ảnh (vẽ đè lên ảnh không kéo lệch ảnh).
    if (value != DrawingTool.select) _setSelectedImage(null);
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

  ImageHover _imageHover = ImageHover.none;

  /// Con trỏ đang ở trên ảnh / nút góc (đổi hình con trỏ chuột).
  ImageHover get imageHover =>
      _dragImage != null && _dragCorner == null ? ImageHover.move : _imageHover;

  set imageHover(ImageHover value) {
    if (_imageHover == value) return;
    _imageHover = value;
    notifyListeners();
  }

  /// Đang có thao tác dở (vẽ, kéo, gõ chữ...) — không được đổi trang.
  bool get busy => _busy;

  bool get _busy =>
      active.points.isNotEmpty ||
      _shapeStart != null ||
      _erasing ||
      _moveIndex != null ||
      _resizeIndex != null ||
      _dragImage != null ||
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
    final tooSmall =
        draft.kind == ShapeKind.line || draft.kind == ShapeKind.arrow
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
      _execute(UpdateElementCommand(arrayIndex, a, a.copyWith(values: values)));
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
    _elements[i] =
        original.copyWith(x: original.x + d.dx, y: original.y + d.dy);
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

  // ---------------------------------------------------------------- Ảnh

  /// Vùng bắt nút kéo góc ảnh (pixel màn hình).
  static const double imageHandleTolerance = 8;

  int? _selectedImage;
  int? _dragImage;
  ImageElement? _dragOriginal;
  int? _dragCorner;
  Offset _dragStart = Offset.zero;

  /// Chỉ số ảnh đang chọn trên trang đang chọn, hoặc null.
  int? get selectedImage {
    final i = _selectedImage;
    if (i == null || i >= _elements.length || _elements[i] is! ImageElement) {
      return null;
    }
    return i;
  }

  ImageElement? get _selectedImageElement {
    final i = selectedImage;
    return i == null ? null : _elements[i] as ImageElement;
  }

  /// Chọn ảnh tại [index] (null = bỏ chọn).
  void selectImage(int? index) {
    if (index != null &&
        (index < 0 ||
            index >= _elements.length ||
            _elements[index] is! ImageElement)) {
      index = null;
    }
    if (index == _selectedImage) return;
    _setSelectedImage(index);
    notifyListeners();
  }

  void _setSelectedImage(int? index) {
    _selectedImage = index;
    _syncSelection();
  }

  /// Cập nhật khung chọn trên lớp động theo ảnh đang chọn.
  void _syncSelection() {
    final e = _selectedImageElement;
    active.setSelection(
        e == null ? null : Rect.fromLTWH(e.x, e.y, e.width, e.height));
  }

  /// Ảnh trên cùng chứa điểm [p], hoặc null.
  int? imageAt(Offset p) {
    for (var i = _elements.length - 1; i >= 0; i--) {
      final e = _elements[i];
      if (e is ImageElement && e.contains(p.dx, p.dy)) return i;
    }
    return null;
  }

  /// Nút góc (0..3) của ảnh đang chọn dưới điểm [p], hoặc null.
  int? selectedImageCornerAt(Offset p) {
    final e = _selectedImageElement;
    if (e == null) return null;
    return cornerAt((x: e.x, y: e.y, width: e.width, height: e.height), p.dx,
        p.dy, imageHandleTolerance / camera.scale);
  }

  /// Điểm [p] nằm trên ảnh đang chọn.
  bool selectedImageContains(Offset p) =>
      _selectedImageElement?.contains(p.dx, p.dy) ?? false;

  /// Chèn ảnh vào trang đang chọn (1 bước Undo) và chọn luôn ảnh đó để chỉnh
  /// vị trí / cỡ ngay; công cụ hiện tại giữ nguyên.
  void insertImage(ImageElement image) {
    if (isEditingText) commitTextEdit();
    if (_busy) return;
    _execute(AddElementCommand(image));
    selectImage(_elements.length - 1);
  }

  /// Bắt đầu kéo ảnh [index]: di chuyển, hoặc đổi cỡ nếu có [corner].
  void beginImageDrag(int index, Offset start, {int? corner}) {
    final e = _elements[index];
    if (e is! ImageElement) return;
    _dragImage = index;
    _dragOriginal = e;
    _dragStart = start;
    _dragCorner = corner;
    _setSelectedImage(index);
    notifyListeners();
  }

  void dragImageTo(Offset p) {
    final i = _dragImage;
    final o = _dragOriginal;
    if (i == null || o == null) return;
    final corner = _dragCorner;
    final ImageElement next;
    if (corner == null) {
      final d = p - _dragStart;
      next = o.copyWith(x: o.x + d.dx, y: o.y + d.dy);
    } else {
      final r = resizeKeepingAspect(
        (x: o.x, y: o.y, width: o.width, height: o.height),
        corner,
        p.dx,
        p.dy,
        minSide: ImageElement.minSide,
      );
      next = o.copyWith(x: r.x, y: r.y, width: r.width, height: r.height);
    }
    _elements[i] = next;
    revision.value++;
    _syncSelection();
  }

  /// Thả chuột: 1 bước Undo cho cả lượt kéo (không đổi gì → không ghi).
  void endImageDrag() {
    final i = _dragImage;
    final original = _dragOriginal;
    _dragImage = null;
    _dragOriginal = null;
    _dragCorner = null;
    if (i == null || original == null) return;
    final current = _elements[i];
    if (identical(current, original)) {
      notifyListeners();
      return;
    }
    _push(UpdateElementCommand(i, original, current));
  }

  /// Xóa ảnh đang chọn (Delete) — 1 bước Undo.
  bool deleteSelectedImage() {
    final i = selectedImage;
    if (i == null || _busy) return false;
    final removed = _elements.removeAt(i);
    _setSelectedImage(null);
    _push(RemoveElementsCommand([RemovedElement(i, removed)]));
    return true;
  }

  // ---------------------------------------------------------- Trang

  /// Chọn trang [index]. Bỏ qua khi đang có thao tác dở.
  bool setActivePage(int index) {
    if (index < 0 || index >= _pages.length) return false;
    if (index == _activePage) return true;
    if (_busy) return false;
    _activePage = index;
    _setSelectedImage(null);
    notifyListeners();
    return true;
  }

  /// Khi người dùng cuộn: trang đang chọn đi theo trang ở giữa khung nhìn.
  void followView() {
    if (_overview || _busy || camera.viewport.isEmpty) return;
    final center = camera.toWorld(camera.viewportCenter);
    setActivePage(PageLayout.nearestPage(center.dy, _pages.length));
  }

  /// Yêu cầu cuộn (có hoạt ảnh) tới một trang — [PageScroller] thực hiện.
  final ValueNotifier<PageJump?> pageJump = ValueNotifier<PageJump?>(null);

  /// Chọn trang [index] và đưa canvas tới nó (thanh trang ở đáy, PageUp /
  /// PageDown). Đang ở Tổng quan → đóng Tổng quan, hiện thẳng trang đó;
  /// đang viết → cuộn mượt tới.
  bool goToPage(int index) {
    if (isEditingText) commitTextEdit();
    if (!setActivePage(index)) return false;
    if (_overview) {
      _overview = false;
      camera.scrollToPage(index);
      notifyListeners();
    } else {
      pageJump.value = PageJump(index);
    }
    return true;
  }

  /// Trang trước / trang sau (PageUp / PageDown).
  void previousPage() => goToPage(_activePage - 1);
  void nextPage() => goToPage(_activePage + 1);

  /// Thêm trang trắng sau trang cuối, chọn nó và cuộn tới.
  void addPage() {
    if (isEditingText) commitTextEdit();
    if (_busy) return;
    _pages.add(PageDocument());
    _activePage = _pages.length - 1;
    camera.pageCount = _pages.length;
    pageJump.value = PageJump(_activePage);
    _changed();
  }

  /// Xóa trang [index] (không undo được). Luôn giữ lại ít nhất 1 trang.
  void deletePage(int index) {
    if (_pages.length < 2 || index < 0 || index >= _pages.length) return;
    if (isEditingText) commitTextEdit();
    if (_busy) return;
    _pages.removeAt(index);
    if (_activePage > index || _activePage >= _pages.length) {
      _activePage = math.max(0, _activePage - 1);
    }
    camera.pageCount = _pages.length;
    _setSelectedImage(null);
    _changed();
  }

  // ---------------------------------------------------------- Tài liệu

  /// Thay toàn bộ cuốn vở (Bảng mới / Mở file). Lịch sử Undo đi theo
  /// từng [PageDocument] (trang mới tạo → lịch sử rỗng).
  void loadPages(List<PageDocument> pages, {int activePage = 0}) {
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
    _dragImage = null;
    _dragOriginal = null;
    _setSelectedImage(null);
    _pages
      ..clear()
      ..addAll(pages.isEmpty ? [PageDocument()] : pages);
    _activePage = activePage.clamp(0, _pages.length - 1);
    camera.pageCount = _pages.length;
    _changed();
  }

  /// Thay nội dung bằng một trang duy nhất chứa [elements].
  void loadElements(List<CanvasElement> elements) =>
      loadPages([PageDocument(elements: List.of(elements))]);

  // ---------------------------------------------------------- Undo/Redo

  void undo() {
    if (_busy || _undoStack.isEmpty) return;
    final cmd = _undoStack.removeLast()..revert(_elements);
    _redoStack.add(cmd);
    _setSelectedImage(null); // chỉ số có thể đã đổi
    _changed();
  }

  void redo() {
    if (_busy || _redoStack.isEmpty) return;
    final cmd = _redoStack.removeLast()..apply(_elements);
    _undoStack.add(cmd);
    _setSelectedImage(null);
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
    pageJump.dispose();
    revision.dispose();
    textEdit.dispose();
    textInput.dispose();
    super.dispose();
  }
}
