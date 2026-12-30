import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../code/code_highlighter.dart';
import '../geometry/algebra_layout.dart';
import '../geometry/array_recognizer.dart';
import '../geometry/hit_test.dart';
import '../geometry/image_geometry.dart';
import '../geometry/math_stamps/catalog.dart';
import '../geometry/point_filter.dart';
import '../geometry/shape_geometry.dart';
import '../geometry/shape_recognizer.dart';
import '../geometry/sim_layout.dart';
import '../models/algebra/algebra_element.dart';
import '../models/algebra/contingency_table.dart';
import '../models/algebra/dice_grid.dart';
import '../models/algebra/number_line.dart';
import '../models/algebra/prob_tree.dart';
import '../models/algebra/venn.dart';
import '../models/array_element.dart';
import '../models/character_element.dart';
import '../models/code_block.dart';
import '../models/element.dart';
import '../models/image_element.dart';
import '../models/math_stamp.dart';
import '../models/page_document.dart';
import '../models/shape.dart';
import '../models/sim/sim_array.dart';
import '../models/sim/sim_element.dart';
import '../models/sim/sim_graph.dart';
import '../models/sim/sim_linked_list.dart';
import '../models/sim/sim_matrix.dart';
import '../models/sim/sim_stack_queue.dart';
import '../models/sim/sim_var.dart';
import '../models/stroke.dart';
import '../models/stroke_point.dart';
import '../models/text_node.dart';
import 'camera.dart';
import 'character_renderer.dart';
import 'code_block_renderer.dart';
import 'commands.dart';
import 'element_renderer.dart';
import 'image_cache.dart';
import 'page_layout.dart';
import 'sim_renderer.dart';

part 'algebra_interaction.dart';
part 'sim_interaction.dart';

enum DrawingTool {
  /// Chọn / kéo / đổi cỡ / xóa ảnh.
  select,
  hand,
  pen,
  eraser,

  /// Đường: thẳng / nét đứt / mũi tên… theo [DrawingController.lineStyle].
  line,

  /// Kéo vẽ hình cơ bản đang chọn trong Thư viện hình học
  /// ([DrawingController.drawStamp]).
  shape,
  text,

  /// Khối code (C / C++ / Python): bấm chỗ trống → gõ code mới.
  code,
}

/// Phiên gõ chữ đang mở.
///
/// - [index] != null: đang sửa [TextElement] có sẵn.
/// - [arrayIndex] != null: đang sửa ô [cell] của một [ArrayElement]
///   (khi đó [boxWidth] × [boxHeight] là kích thước ô).
/// - [language] != null: đang sửa khối code ([index] = [CodeBlockElement]
///   có sẵn, null = khối mới); [textBox] là bề ngang khung cố định.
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
    this.font = TextFont.sans,
    this.textBox,
    this.language,
    this.simIndex,
    this.algebraIndex,
    this.isBubble = false,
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

  /// Kiểu chữ (chỉ dùng cho chữ tự do).
  final TextFont font;

  /// Bề ngang khung cố định của chữ đang sửa (null = tới lề phải trang).
  final double? textBox;

  /// Ngôn ngữ khối code đang sửa (null = chữ / ô Array).
  final CodeLanguage? language;

  /// Đang sửa ô [cell] của đối tượng mô phỏng tại [simIndex] (mảng / bảng).
  final int? simIndex;

  /// Đang sửa ô [cell] của đối tượng Đại số tại [algebraIndex].
  final int? algebraIndex;

  /// Đang gõ trong bong bóng thoại của nhân vật (nhiều dòng, chọn được kiểu
  /// chữ, khung giãn theo chữ).
  final bool isBubble;

  bool get isCell =>
      arrayIndex != null || simIndex != null || algebraIndex != null;
  bool get isCode => language != null;

  TextEditSession withFont(TextFont value) => TextEditSession(
        id: id,
        x: x,
        y: y,
        fontSize: fontSize,
        color: color,
        index: index,
        arrayIndex: arrayIndex,
        cell: cell,
        boxWidth: boxWidth,
        boxHeight: boxHeight,
        font: value,
        textBox: textBox,
        language: language,
        simIndex: simIndex,
        algebraIndex: algebraIndex,
        isBubble: isBubble,
      );
}

/// Yêu cầu cuộn tới trang [page]; mỗi yêu cầu là một object mới để
/// [ValueNotifier] luôn báo, kể cả khi trùng trang.
class PageJump {
  PageJump(this.page);

  final int page;
}

/// Tay nắm của khung chọn (chữ / ảnh). Thứ tự 4 góc khớp [cornerAt].
enum SelectionHandle {
  body,
  topLeft,
  topRight,
  bottomRight,
  bottomLeft,

  /// Cạnh phải: chữ → bề ngang khung; mẫu hình → chỉ kéo rộng ngang.
  rightEdge,

  /// Cạnh trái / trên / dưới của mẫu hình: chỉ đổi 1 chiều.
  leftEdge,
  topEdge,
  bottomEdge;

  bool get isCorner =>
      this == topLeft ||
      this == topRight ||
      this == bottomRight ||
      this == bottomLeft;
}

/// Kiểu tay nắm của khung chọn (lớp động vẽ theo kiểu này).
enum SelectionStyle {
  /// Ảnh: 4 góc (giữ tỉ lệ).
  image,

  /// Chữ: góc dưới-phải (cỡ chữ) + cạnh phải (bề ngang khung).
  text,

  /// Mẫu hình: 4 góc + 4 giữa cạnh (kéo rộng / kéo dài độc lập).
  stamp,

  /// Mô phỏng: khung + góc dưới-phải (đổi cỡ ô).
  sim,

  /// Chỉ khung, không tay nắm (Array vẽ tay).
  frame,
}

/// Con trỏ chuột khi rê trên chữ / ảnh / tay nắm ([click]: nút Copy của
/// khối code).
enum SelectionHover {
  none,
  move,
  resizeNwse,
  resizeNesw,
  resizeEw,
  resizeNs,
  click,
}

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

  MathStampElement? _stampDraft;

  /// Hình cơ bản đang kéo vẽ (xem trước).
  MathStampElement? get stampDraft => _stampDraft;

  /// Hình đã nắn đang xem trước (thay cho nét tay khi đang giữ yên).
  ShapeElement? get snapPreview => _snapPreview;

  Rect? _selection;
  SelectionStyle _selectionStyle = SelectionStyle.image;

  /// Khung chữ / ảnh / mẫu hình đang chọn (viền nét đứt + tay nắm), null =
  /// không chọn.
  Rect? get selection => _selection;

  /// Bộ tay nắm cần vẽ cho khung đang chọn.
  SelectionStyle get selectionStyle => _selectionStyle;

  Rect? _cellFocus;

  /// Ô đang chọn trong đối tượng mô phỏng (viền đậm), null = không có.
  Rect? get cellFocus => _cellFocus;

  bool _roundFocus = false;

  /// [cellFocus] là đỉnh đồ thị → vẽ viền tròn.
  bool get roundFocus => _roundFocus;

  (Offset, Offset)? _edgeFocus;

  /// Cạnh đồ thị đang chọn (vẽ đậm màu nhấn), null = không có.
  (Offset, Offset)? get edgeFocus => _edgeFocus;

  /// Không có gì để vẽ (không nét, hình nháp, hình nắn, vòng tẩy, vùng chọn).
  bool get isEmpty =>
      _points.isEmpty &&
      _draft == null &&
      _snapPreview == null &&
      _stampDraft == null &&
      _eraserPosition == null &&
      _selection == null;

  void setSelection(Rect? rect,
      {SelectionStyle style = SelectionStyle.image,
      Rect? cellFocus,
      bool roundFocus = false,
      (Offset, Offset)? edgeFocus}) {
    if (rect == _selection &&
        style == _selectionStyle &&
        cellFocus == _cellFocus &&
        roundFocus == _roundFocus &&
        edgeFocus == _edgeFocus) {
      return;
    }
    _selection = rect;
    _selectionStyle = style;
    _cellFocus = cellFocus;
    _roundFocus = roundFocus;
    _edgeFocus = edgeFocus;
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

  void setStampDraft(MathStampElement? draft) {
    if (draft == null && _stampDraft == null) return;
    _stampDraft = draft;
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
    if (_stack.nearestPage(center.dy) != _activePage) {
      camera.scrollToPage(_activePage);
    }
  }

  /// Phiên gõ chữ hiện tại (null = không gõ), tọa độ trong trang đang chọn.
  final ValueNotifier<TextEditSession?> textEdit =
      ValueNotifier<TextEditSession?>(null);

  /// Nội dung ô nhập (chữ, ô Array, code — code được tô màu khi gõ).
  final CodeTextController textInput = CodeTextController();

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

  /// Đang gõ trong khối code (không hiện chọn kiểu chữ).
  bool get isEditingCode => textEdit.value?.isCode ?? false;

  /// Bật nắn nét (Draw & Hold) và tự gộp Array.
  bool get smartShape => _smartShape;

  /// Con trỏ đang ở tay nắm cạnh phải Array, hoặc đang kéo giãn.
  bool get resizeCursor => _hoverResize || _resizeIndex != null;

  /// Chỉ số [TextElement] đang được sửa (ẩn khỏi lớp tĩnh).
  int? get editingIndex => textEdit.value?.index;

  TextFont _textFont = TextFont.sans;

  /// Kiểu chữ đang chọn trên thanh tùy chọn: của chữ đang sửa, nếu không
  /// thì kiểu cho chữ mới.
  TextFont get textFont {
    final s = textEdit.value;
    if (s != null && (s.isBubble || !s.isCell && !s.isCode)) return s.font;
    return selectedText?.font ?? _textFont;
  }

  /// Đổi kiểu chữ: áp cho chữ mới, cho chữ đang gõ (ghi vào lịch sử khi xác
  /// nhận, cùng bước Undo với nội dung) và cho khối chữ đang chọn (1 bước
  /// Undo riêng).
  set textFont(TextFont value) {
    if (textEdit.value?.isBubble ?? false) {
      // Chỉ đổi chữ trong bong bóng, không đổi kiểu cho chữ mới.
      _layoutBubble(value);
      return;
    }
    _textFont = value;
    final s = textEdit.value;
    if (s != null && s.isCode) {
      // Đang gõ code: kiểu chữ chỉ áp cho chữ mới.
    } else if (s != null && !s.isCell) {
      if (s.font != value) textEdit.value = s.withFont(value);
    } else {
      _updateSelected((e) => e is TextElement && e.font != value
          ? ElementRenderer.relayoutText(e, font: value)
          : e);
    }
    notifyListeners();
  }

  /// Cỡ chữ cho chữ mới, đi theo thanh trượt độ dày (3 → 20px).
  double get textFontSize => (14 + _width * 2).clamp(14.0, 64.0);

  set tool(DrawingTool value) {
    if (_tool == value) return;
    _tool = value;
    // Đổi sang công cụ vẽ → bỏ chọn ảnh (vẽ đè lên ảnh không kéo lệch ảnh).
    // Chỉ công cụ Chọn / Chữ giữ vùng chọn; công cụ vẽ thì vẽ đè lên.
    // Mẫu hình chỉ thao tác bằng công cụ Chọn (công cụ Chữ / Code bấm lên
    // hình để ghi chú, không kéo lệch hình).
    final keeps = value == DrawingTool.select ||
        value == DrawingTool.text ||
        value == DrawingTool.code;
    final selectOnly = selectedElement is MathStampElement ||
        selectedElement is AlgebraElement ||
        selectedElement is SimElement ||
        selectedElement is ArrayElement;
    if (!keeps || (value != DrawingTool.select && selectOnly)) {
      _setSelected(null);
    }
    notifyListeners();
  }

  /// Chọn màu: nếu đang ở công cụ không dùng màu (hand/eraser) thì về bút.
  /// Đang chọn mẫu hình (hình cơ bản...) → đổi màu luôn hình đó (1 bước
  /// Undo).
  set color(int value) {
    _color = value;
    if (selectedElement is MathStampElement) {
      _updateSelected((e) => e is MathStampElement && e.color != value
          ? e.copyWith(color: value)
          : e);
    } else if (selectedElement is AlgebraElement) {
      _updateSelected((e) =>
          e is AlgebraElement && e.color != value ? e.withColor(value) : e);
    } else if (_tool == DrawingTool.hand || _tool == DrawingTool.eraser) {
      _tool = DrawingTool.pen;
    }
    notifyListeners();
  }

  /// Độ dày nét. Đang chọn mẫu hình → đổi luôn độ dày nét của hình; kéo
  /// thanh trượt liên tục chỉ tính 1 bước Undo.
  set width(double value) {
    _width = value.clamp(minWidth, maxWidth);
    final i = selectedIndex;
    final e = i == null ? null : _elements[i];
    if (i != null && e is MathStampElement && !_busy) {
      final w = _width.clamp(1.0, 12.0).toDouble();
      if (e.strokeWidth != w) {
        final next = e.copyWith(strokeWidth: w);
        final last = _undoStack.isEmpty ? null : _undoStack.last;
        if (last is UpdateElementCommand &&
            last.index == i &&
            identical(last.after, e) &&
            last.before is MathStampElement &&
            _onlyWidthDiffers(last.before as MathStampElement, e)) {
          // Gộp với lần đổi độ dày ngay trước.
          _elements[i] = next;
          _undoStack.last = UpdateElementCommand(i, last.before, next);
          _changed();
        } else {
          _execute(UpdateElementCommand(i, e, next));
        }
        _syncSelection();
      }
    }
    notifyListeners();
  }

  static bool _onlyWidthDiffers(MathStampElement a, MathStampElement b) =>
      a.stampId == b.stampId &&
      a.x == b.x &&
      a.y == b.y &&
      a.width == b.width &&
      a.height == b.height &&
      a.color == b.color &&
      a.showLabels == b.showLabels &&
      a.showConstruction == b.showConstruction &&
      a.dashed == b.dashed;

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

  SelectionHover _selectionHover = SelectionHover.none;

  /// Con trỏ đang ở trên chữ / ảnh / tay nắm (đổi hình con trỏ chuột).
  SelectionHover get selectionHover => _dragHandle == SelectionHandle.body
      ? SelectionHover.move
      : _selectionHover;

  set selectionHover(SelectionHover value) {
    if (_selectionHover == value) return;
    _selectionHover = value;
    notifyListeners();
  }

  /// Đang có thao tác dở (vẽ, kéo, gõ chữ...) — không được đổi trang.
  bool get busy => _busy;

  bool get _busy =>
      active.points.isNotEmpty ||
      _shapeStart != null ||
      _stampStart != null ||
      _erasing ||
      _resizeIndex != null ||
      _dragIndex != null ||
      _paintIndex != null ||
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
  bool _shapeDashed = false;
  bool _shapeStartArrow = false;

  LineStyle _lineStyle = LineStyle.line;

  /// Kiểu nét của công cụ Đường (giữ nguyên khi vẽ liên tiếp nhiều nét).
  LineStyle get lineStyle => _lineStyle;

  set lineStyle(LineStyle value) {
    if (_lineStyle == value) return;
    _lineStyle = value;
    notifyListeners();
  }

  /// Chọn công cụ Đường với kiểu [style].
  void useLine(LineStyle style) {
    lineStyle = style;
    tool = DrawingTool.line;
  }

  /// Bắt đầu kéo đường / hình từ [start]. Không truyền [dashed] /
  /// [startArrow] → theo [lineStyle] khi [kind] là đường / mũi tên.
  void beginShape(ShapeKind kind, Offset start,
      {bool? dashed, bool? startArrow}) {
    final line = kind == ShapeKind.line || kind == ShapeKind.arrow;
    _shapeKind = kind;
    _shapeStart = start;
    _shapeDashed = dashed ?? (line && _lineStyle.isDashed);
    _shapeStartArrow =
        kind == ShapeKind.arrow && (startArrow ?? _lineStyle.startArrow);
  }

  /// Bắt đầu kéo vẽ bằng công cụ Đường theo [lineStyle].
  void beginLine(Offset start) => beginShape(_lineStyle.kind, start);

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
      dashed: _shapeDashed,
      startArrow: _shapeStartArrow,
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

  // ------------------------------------------------------ Hình cơ bản

  /// Cạnh dài của hình cơ bản khi chỉ bấm 1 cái (không kéo).
  static const double defaultShapeSize = 150;

  StampDef? _drawStamp;
  Offset? _stampStart;

  /// Hình cơ bản đang được kéo vẽ (công cụ [DrawingTool.shape]).
  StampDef? get drawStamp => _drawStamp;

  /// Chọn hình cơ bản [def] (bảng Hình học) → chuyển sang chế độ kéo vẽ
  /// trực tiếp trên trang. Mẫu không kéo vẽ được → bỏ qua.
  void startShapeDraw(StampDef def) {
    if (!def.drawable) return;
    if (isEditingText) commitTextEdit();
    overview = false;
    _drawStamp = def;
    if (_tool == DrawingTool.shape) {
      _setSelected(null);
      notifyListeners();
    } else {
      tool = DrawingTool.shape;
    }
  }

  void beginStampDraw(Offset start) {
    if (_drawStamp == null) return;
    _stampStart = start;
  }

  /// Kéo tới [end]; [constrain] (Shift) → ép tỉ lệ chuẩn của hình.
  void updateStampDraw(Offset end, {bool constrain = false}) {
    final def = _drawStamp;
    final start = _stampStart;
    if (def == null || start == null) return;
    final b = dragBox(start.dx, start.dy, end.dx, end.dy,
        aspect: def.dragAspect(shift: constrain));
    active.setStampDraft(_newStamp(def, b.x, b.y, b.width, b.height));
  }

  /// Thả chuột: thêm hình (1 bước Undo) và chọn luôn để chỉnh tay nắm;
  /// vẫn ở chế độ vẽ hình để vẽ tiếp. Chỉ bấm (không kéo) → hình cỡ mặc
  /// định đặt tâm tại chỗ bấm.
  void endStampDraw(Offset end, {bool constrain = false}) {
    final def = _drawStamp;
    final start = _stampStart;
    var draft = active.stampDraft;
    _stampStart = null;
    active.setStampDraft(null);
    if (def == null || start == null) return;
    final minDrag = 4 / camera.scale;
    if (draft == null || (draft.width < minDrag && draft.height < minDrag)) {
      final a = def.dragAspect(shift: constrain) ?? def.figure.aspect;
      final w = a >= 1 ? defaultShapeSize : defaultShapeSize * a;
      final h = w / a;
      draft = _newStamp(def, end.dx - w / 2, end.dy - h / 2, w, h);
    } else if (draft.width < MathStampElement.minSide ||
        draft.height < MathStampElement.minSide) {
      // Kéo quá dẹt / quá nhỏ → nới tới cạnh tối thiểu (hình không bị bẹp).
      draft = draft.copyWith(
        width: math.max(draft.width, MathStampElement.minSide),
        height: math.max(draft.height, MathStampElement.minSide),
      );
    }
    final added = draft;
    _execute(AddElementCommand(added));
    // Hình chữ nhật vẽ qua các vạch dọc có sẵn → gộp thành Array.
    if (_smartShape) _tryMergeArray(_elements.length - 1);
    final i = _elements.indexWhere((e) => identical(e, added));
    _setSelected(i < 0 ? null : i);
    notifyListeners();
  }

  void cancelStampDraw() {
    _stampStart = null;
    active.setStampDraft(null);
  }

  MathStampElement _newStamp(
          StampDef def, double x, double y, double w, double h) =>
      MathStampElement(
        stampId: def.id,
        x: x,
        y: y,
        width: w,
        height: h,
        color: _color,
        strokeWidth: _width.clamp(1.0, 12.0).toDouble(),
      );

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
    textInput.language = null;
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
        font: t.font,
        textBox: t.boxWidth,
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
        font: _textFont,
      );
    }
    _syncSelection(); // ẩn khung chọn trong lúc gõ
    notifyListeners(); // thanh tùy chọn hiện kiểu chữ của chữ đang sửa
  }

  /// Mở ô gõ giá trị cho ô [cell] của Array tại [arrayIndex].
  void startCellEdit(int arrayIndex, int cell) {
    if (isEditingText) commitTextEdit();
    textInput.language = null;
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

    final simIndex = s.simIndex;
    if (simIndex != null && s.cell != null) {
      _commitSimCell(simIndex, s.cell!, text.trim());
      return;
    }
    final algebraIndex = s.algebraIndex;
    final bubble = _endBubbleEdit();
    if (bubble != null && algebraIndex != null) {
      _commitBubble(algebraIndex, bubble, s.font, text.trim());
      return;
    }
    if (algebraIndex != null && s.cell != null) {
      _commitAlgebraSlot(algebraIndex, s.cell!, text.trim());
      return;
    }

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

    if (s.isCode) {
      _commitCode(s, text);
      return;
    }

    final index = s.index;
    if (text.trim().isEmpty) {
      if (index != null) {
        final removed = _elements.removeAt(index);
        _setSelected(null);
        _push(RemoveElementsCommand([RemovedElement(index, removed)]));
      } else {
        _syncSelection();
        notifyListeners();
      }
      return;
    }

    final size = ElementRenderer.measureText(text, s.fontSize,
        font: s.font,
        maxWidth: ElementRenderer.textWrapWidth(s.x, s.fontSize, s.textBox));
    final element = TextElement(
      x: s.x,
      y: s.y,
      text: text,
      fontSize: s.fontSize,
      color: s.color,
      width: size.width,
      height: size.height,
      font: s.font,
      boxWidth: s.textBox,
    );
    if (index == null) {
      _execute(AddElementCommand(element));
      _syncSelection();
      return;
    }
    // Sửa chữ có sẵn (bấm đúp) → xong vẫn giữ chọn khối chữ đó.
    final old = _elements[index] as TextElement;
    if (old.text != text || old.font != s.font) {
      _execute(UpdateElementCommand(index, old, element));
    }
    _setSelected(index);
    notifyListeners();
  }

  // ------------------------------------------------------------- Khối code

  CodeLanguage _codeLanguage = CodeLanguage.cpp;

  /// Ngôn ngữ cho khối code mới (theo khối vừa dùng gần nhất).
  CodeLanguage get codeLanguage => _codeLanguage;

  /// Mở ô gõ code: sửa khối [index], hoặc khối mới tại [at].
  void startCodeEdit({int? index, required Offset at, CodeLanguage? language}) {
    if (isEditingText) commitTextEdit();
    if (index != null) {
      final c = _elements[index] as CodeBlockElement;
      textInput
        ..language = c.language
        ..value = TextEditingValue(
          text: c.code,
          selection: TextSelection.collapsed(offset: c.code.length),
        );
      textEdit.value = TextEditSession(
        id: ++_sessionId,
        index: index,
        x: c.x,
        y: c.y,
        fontSize: c.fontSize,
        color: 0,
        textBox: c.boxWidth,
        language: c.language,
      );
    } else {
      final lang = language ?? _codeLanguage;
      textInput
        ..language = lang
        ..clear();
      const fs = CodeBlockElement.defaultFontSize;
      final x = at.dx
          .clamp(0.0, math.max(0.0, PageLayout.pageWidth - fs * 16))
          .toDouble();
      textEdit.value = TextEditSession(
        id: ++_sessionId,
        x: x,
        // Điểm bấm nằm giữa thanh tiêu đề.
        y: at.dy - fs,
        fontSize: fs,
        color: 0,
        language: lang,
      );
    }
    _syncSelection();
    notifyListeners();
  }

  /// Bỏ dòng trống / khoảng trắng thừa ở cuối code.
  static String _trimCode(String code) =>
      code.replaceFirst(RegExp(r'\s+$'), '');

  void _commitCode(TextEditSession s, String text) {
    final index = s.index;
    final code = _trimCode(text);
    if (code.trim().isEmpty) {
      if (index != null) {
        final removed = _elements.removeAt(index);
        _setSelected(null);
        _push(RemoveElementsCommand([RemovedElement(index, removed)]));
      } else {
        _syncSelection();
        notifyListeners();
      }
      return;
    }
    final lang = s.language!;
    final size = CodeBlockRenderer.measure(code, lang, s.fontSize,
        x: s.x, boxWidth: s.textBox);
    final element = CodeBlockElement(
      x: s.x,
      y: s.y,
      code: code,
      language: lang,
      fontSize: s.fontSize,
      width: size.width,
      height: size.height,
      boxWidth: s.textBox,
    );
    if (index == null) {
      _execute(AddElementCommand(element));
      _setSelected(_elements.length - 1);
      notifyListeners();
      return;
    }
    final old = _elements[index] as CodeBlockElement;
    if (old.code != code) {
      _execute(UpdateElementCommand(index, old, element));
    }
    _setSelected(index);
    notifyListeners();
  }

  /// Khối code đang chọn, hoặc null.
  CodeBlockElement? get selectedCode {
    final e = selectedElement;
    return e is CodeBlockElement ? e : null;
  }

  /// Đổi ngôn ngữ khối code đang chọn — 1 bước Undo.
  void setSelectedCodeLanguage(CodeLanguage language) {
    _codeLanguage = language;
    _updateSelected((e) => e is CodeBlockElement && e.language != language
        ? CodeBlockRenderer.relayout(e, language: language)
        : e);
    notifyListeners();
  }

  /// Gọi khi bấm [Copy] của khối code (FileActions chép vào clipboard).
  void Function(String text)? onCopyText;

  /// Chép code của khối đang chọn.
  void copySelectedCode() {
    final c = selectedCode;
    if (c != null) onCopyText?.call(c.code);
  }

  /// Nút [Copy] trên thanh tiêu đề khối code dưới điểm [p] → chỉ số khối.
  int? codeCopyButtonAt(Offset p) {
    final tol = 2 / camera.scale;
    for (var i = _elements.length - 1; i >= 0; i--) {
      final e = _elements[i];
      if (e is CodeBlockElement &&
          CodeBlockRenderer.copyButtonRect(e).inflate(tol).contains(p)) {
        return i;
      }
    }
    return null;
  }

  /// Bấm [Copy] của khối [index].
  void copyCodeAt(int index) {
    final e = _elements[index];
    if (e is CodeBlockElement) onCopyText?.call(e.code);
  }

  /// [Chuyển thành Code]: khối chữ đang chọn → khối code (giữ vị trí,
  /// ngôn ngữ tự nhận diện, mặc định C++) — 1 bước Undo.
  void convertSelectedTextToCode() => _updateSelected((e) {
        if (e is! TextElement) return e;
        final lang = CodeLanguage.byName(
            detectCodeLanguage(e.text) ?? _codeLanguage.name);
        final fs = e.fontSize
            .clamp(CodeBlockElement.minFontSize, CodeBlockElement.maxFontSize)
            .toDouble();
        final size = CodeBlockRenderer.measure(e.text, lang, fs, x: e.x);
        return CodeBlockElement(
          x: e.x,
          y: e.y,
          code: e.text,
          language: lang,
          fontSize: fs,
          width: size.width,
          height: size.height,
        );
      });

  /// [Chuyển về Chữ]: khối code đang chọn → khối chữ thường — 1 bước Undo.
  void convertSelectedCodeToText() => _updateSelected((e) {
        if (e is! CodeBlockElement) return e;
        final fs = e.fontSize
            .clamp(TextElement.minFontSize, TextElement.maxFontSize)
            .toDouble();
        final wrap = ElementRenderer.textWrapWidth(e.x, fs);
        final size = ElementRenderer.measureText(e.code, fs, maxWidth: wrap);
        return TextElement(
          x: e.x,
          y: e.y,
          text: e.code,
          fontSize: fs,
          color: _color,
          width: size.width,
          height: size.height,
        );
      });

  /// Kéo di chuyển chữ [index] (= kéo thân khung chọn).
  void beginMoveText(int index, Offset worldStart) =>
      beginDrag(index, worldStart, SelectionHandle.body);

  void moveTextTo(Offset world) => dragTo(world);

  void endMoveText() => endDrag();

  // ------------------------------------------------------ Chọn chữ / ảnh

  /// Vùng bắt tay nắm khung chọn (pixel màn hình).
  static const double handleTolerance = 8;

  /// Bước cỡ chữ của nút [−] / [+] trên thanh nổi.
  static const double fontStep = 2;

  /// Bước phóng to / thu nhỏ ảnh của nút [−] / [+].
  static const double imageScaleStep = 1.15;

  static const List<SelectionHandle> _corners = <SelectionHandle>[
    SelectionHandle.topLeft,
    SelectionHandle.topRight,
    SelectionHandle.bottomRight,
    SelectionHandle.bottomLeft,
  ];

  int? _selected;
  int? _dragIndex;
  CanvasElement? _dragOriginal;
  SelectionHandle? _dragHandle;
  Offset _dragStart = Offset.zero;

  /// Nhãn con trỏ đang kéo (mảng mô phỏng), null = kéo khung.
  String? _dragPointer;

  /// Ô đang chọn trong đối tượng mô phỏng đang chọn (xem [simFocus]).
  int? _simFocus;

  /// Đồ thị: cạnh đang chọn (xem [SimInteraction.simEdgeFocus]).
  int? _simEdgeFocus;

  /// Đồ thị: đang ở chế độ [Nối cạnh] / đỉnh đầu đã bấm.
  bool _connectMode = false;
  int? _connectFrom;

  /// Đồ thị: đỉnh đang kéo, null = kéo khung.
  int? _dragVertex;

  /// Lượt bấm đã xử lý xong (nối cạnh) — kéo tiếp không làm gì.
  bool _dragFrozen = false;

  /// Bấm đúp ảnh → xin thay ảnh khác ([FileActions] mở hộp thoại chọn file).
  void Function(int index)? onReplaceImage;

  /// Bấm đúp đối tượng Đại số ngoài ô sửa (đồ thị → hộp thoại sửa hàm…).
  void Function(int index)? onEditAlgebra;

  /// Lượt kéo bắt đầu trên đối tượng đã chọn sẵn: thả mà không kéo = bấm
  /// vùng (tô / đổi trạng thái) — xem [armAlgebraTap].
  bool _tapArmed = false;

  /// Cú bấm tô gần nhất (để bấm đúp hoàn lại).
  UpdateElementCommand? _pendingTap;

  /// Quét tô lưới xúc xắc.
  int? _paintIndex;
  DiceGrid? _paintOriginal;

  /// Nhân vật trước khi gõ bong bóng (khung giãn trực tiếp khi gõ; xác nhận
  /// xong mới ghi 1 bước Undo).
  CharacterElement? _bubbleOriginal;
  bool _paintOn = true;

  /// Chữ, ảnh và mẫu hình học chọn được (Array / nét / hình có thao tác
  /// riêng).
  static bool isSelectable(CanvasElement e) =>
      e is TextElement ||
      e is CodeBlockElement ||
      e is ImageElement ||
      e is MathStampElement ||
      e is AlgebraElement ||
      e is SimElement ||
      e is ArrayElement;

  /// Chỉ số chữ / ảnh đang chọn trên trang đang chọn, hoặc null.
  int? get selectedIndex {
    final i = _selected;
    if (i == null || i >= _elements.length || !isSelectable(_elements[i])) {
      return null;
    }
    return i;
  }

  CanvasElement? get selectedElement {
    final i = selectedIndex;
    return i == null ? null : _elements[i];
  }

  /// Đang kéo di chuyển / đổi cỡ đối tượng đang chọn.
  bool get dragging => _dragIndex != null;

  /// Chọn chữ / ảnh tại [index] (null = bỏ chọn).
  void select(int? index) {
    if (index != null &&
        (index < 0 ||
            index >= _elements.length ||
            !isSelectable(_elements[index]))) {
      index = null;
    }
    if (index == _selected) return;
    _setSelected(index);
    notifyListeners();
  }

  void _setSelected(int? index) {
    if (index != _selected) {
      _simFocus = null;
      _simEdgeFocus = null;
      _connectMode = false;
      _connectFrom = null;
    }
    _selected = index;
    _syncSelection();
  }

  /// Khung chọn của [e] (tọa độ trang): chữ → khung cố định hoặc dòng dài
  /// nhất; ảnh → khung ảnh.
  static Rect frameOf(CanvasElement e) => switch (e) {
        TextElement t => Rect.fromLTWH(t.x, t.y, t.frameWidth, t.height),
        CodeBlockElement c => Rect.fromLTWH(c.x, c.y, c.width, c.height),
        ImageElement i => Rect.fromLTWH(i.x, i.y, i.width, i.height),
        MathStampElement m => Rect.fromLTWH(m.x, m.y, m.width, m.height),
        AlgebraElement a => Rect.fromLTWH(a.x, a.y, a.width, a.height),
        SimElement s => Rect.fromLTWH(s.x, s.y, s.width, s.height),
        ArrayElement a => Rect.fromLTWH(a.x, a.y, a.width, a.height),
        _ => Rect.zero,
      };

  /// Cập nhật khung chọn trên lớp động (ẩn khi đang gõ chữ).
  void _syncSelection() {
    final e = isEditingText ? null : selectedElement;
    final focus = simFocus;
    Rect? cellFocus;
    (Offset, Offset)? edgeFocus;
    final vertex = e is SimGraph && _connectMode ? _connectFrom : focus;
    if (e is SimElement && vertex != null && vertex < simCellCount(e)) {
      final b = simCellBox(e, vertex);
      cellFocus = Rect.fromLTWH(b.x, b.y, b.width, b.height);
    }
    final edge = simEdgeFocus;
    if (e is SimGraph && edge != null) {
      final s = edgeShape(e, edge);
      edgeFocus = (Offset(s.x1, s.y1), Offset(s.x2, s.y2));
    }
    active.setSelection(
      e == null ? null : frameOf(e),
      style: switch (e) {
        TextElement() || CodeBlockElement() => SelectionStyle.text,
        MathStampElement() || AlgebraElement() => SelectionStyle.stamp,
        SimElement() => SelectionStyle.sim,
        ArrayElement() => SelectionStyle.frame,
        _ => SelectionStyle.image,
      },
      cellFocus: cellFocus,
      roundFocus: e is SimGraph,
      edgeFocus: edgeFocus,
    );
  }

  /// Chữ, mẫu hình hoặc ảnh trên cùng dưới điểm [p]. Chữ được ưu tiên (ghi
  /// chú đặt lên hình), rồi tới mẫu hình, ảnh luôn ở lớp dưới cùng.
  ///
  /// [includeStamps] = false (công cụ Chữ): bấm lên mẫu hình để gõ chữ ghi
  /// chú thay vì chọn hình.
  int? selectableAt(Offset p, {bool includeStamps = true}) {
    final tolerance = 4 / camera.scale;
    for (var i = _elements.length - 1; i >= 0; i--) {
      final e = _elements[i];
      if (e is TextElement && frameOf(e).inflate(tolerance).contains(p)) {
        return i;
      }
    }
    for (var i = _elements.length - 1; i >= 0; i--) {
      final e = _elements[i];
      if (e is CodeBlockElement && e.contains(p.dx, p.dy)) return i;
    }
    if (includeStamps) {
      for (var i = _elements.length - 1; i >= 0; i--) {
        final e = _elements[i];
        if (e is SimElement && e.contains(p.dx, p.dy)) return i;
        if (e is ArrayElement && e.cellAt(p.dx, p.dy) != null) return i;
        if (e is AlgebraElement && e.contains(p.dx, p.dy)) return i;
      }
      for (var i = _elements.length - 1; i >= 0; i--) {
        final e = _elements[i];
        if (e is MathStampElement && e.contains(p.dx, p.dy)) return i;
      }
    }
    for (var i = _elements.length - 1; i >= 0; i--) {
      final e = _elements[i];
      if (e is ImageElement && e.contains(p.dx, p.dy)) return i;
    }
    return null;
  }

  /// Tay nắm của đối tượng đang chọn dưới điểm [p], hoặc null.
  ///
  /// - Ảnh: 4 góc (đổi cỡ giữ tỉ lệ), thân (di chuyển).
  /// - Mẫu hình: 4 góc (kéo tự do; Shift giữ tỉ lệ), 4 giữa cạnh (chỉ đổi
  ///   chiều rộng hoặc chiều cao), thân.
  /// - Chữ: góc dưới-phải (cỡ chữ), cạnh phải (bề ngang khung), thân.
  SelectionHandle? selectionHandleAt(Offset p) {
    final e = selectedElement;
    if (e == null || isEditingText) return null;
    final tol = handleTolerance / camera.scale;
    final r = frameOf(e);
    if (e is MathStampElement || e is AlgebraElement) {
      final c = cornerAt(
          (x: r.left, y: r.top, width: r.width, height: r.height),
          p.dx,
          p.dy,
          tol);
      if (c != null) return _corners[c];
      final inX = p.dx >= r.left - tol && p.dx <= r.right + tol;
      final inY = p.dy >= r.top - tol && p.dy <= r.bottom + tol;
      if (inY && (p.dx - r.left).abs() <= tol) return SelectionHandle.leftEdge;
      if (inY && (p.dx - r.right).abs() <= tol) {
        return SelectionHandle.rightEdge;
      }
      if (inX && (p.dy - r.top).abs() <= tol) return SelectionHandle.topEdge;
      if (inX && (p.dy - r.bottom).abs() <= tol) {
        return SelectionHandle.bottomEdge;
      }
      return r.contains(p) ? SelectionHandle.body : null;
    }
    if (e is ImageElement) {
      final c = cornerAt(
          (x: r.left, y: r.top, width: r.width, height: r.height),
          p.dx,
          p.dy,
          tol);
      if (c != null) return _corners[c];
      return r.contains(p) ? SelectionHandle.body : null;
    }
    if (e is ArrayElement) {
      return r.contains(p) ? SelectionHandle.body : null;
    }
    if (e is SimElement) {
      if ((p.dx - r.right).abs() <= tol && (p.dy - r.bottom).abs() <= tol) {
        return SelectionHandle.bottomRight;
      }
      return r.contains(p) ? SelectionHandle.body : null;
    }
    if ((p.dx - r.right).abs() <= tol && (p.dy - r.bottom).abs() <= tol) {
      return SelectionHandle.bottomRight;
    }
    if ((p.dx - r.right).abs() <= tol &&
        p.dy >= r.top - tol &&
        p.dy <= r.bottom + tol) {
      return SelectionHandle.rightEdge;
    }
    return r.inflate(tol).contains(p) ? SelectionHandle.body : null;
  }

  /// Bắt đầu kéo [index] bằng tay nắm [handle] (chọn luôn đối tượng đó).
  void beginDrag(int index, Offset start, SelectionHandle handle) {
    if (index < 0 || index >= _elements.length) return;
    final e = _elements[index];
    if (!isSelectable(e)) return;
    _dragIndex = index;
    _dragOriginal = e;
    _dragStart = start;
    _dragHandle = handle;
    _tapArmed = false;
    _setSelected(index);
    _dragPointer = null;
    _dragVertex = null;
    _dragFrozen = false;
    if (e is SimGraph && handle == SelectionHandle.body) {
      _beginGraphDrag(e, start);
    } else if (e is SimElement && handle == SelectionHandle.body) {
      // Bấm vào con trỏ → kéo con trỏ; bấm vào ô → chọn ô (thanh nổi đổi
      // màu ô đó); kéo tiếp → di chuyển cả khung.
      _dragPointer = e is SimArray
          ? pointerAt(e, start.dx, start.dy, tolerance: 3 / camera.scale)
          : null;
      if (_dragPointer == null) {
        _simFocus = simCellAt(e, start.dx, start.dy);
        _syncSelection();
      }
    }
    notifyListeners();
  }

  /// Kéo tới [p]. [keepAspect] (giữ Shift): tay nắm góc của mẫu hình giữ
  /// nguyên tỉ lệ khung.
  void dragTo(Offset p, {bool keepAspect = false}) {
    final i = _dragIndex;
    final o = _dragOriginal;
    final h = _dragHandle;
    if (i == null || o == null || h == null) return;
    _elements[i] = switch (o) {
      ImageElement img => _draggedImage(img, h, p),
      TextElement t => _draggedText(t, h, p),
      CodeBlockElement c => _draggedCode(c, h, p),
      MathStampElement m => _draggedStamp(m, h, p, keepAspect: keepAspect),
      AlgebraElement a => _draggedAlgebra(a, h, p, keepAspect: keepAspect),
      SimElement s => _draggedSim(s, h, p),
      ArrayElement a => _draggedArray(a, p),
      _ => o,
    };
    revision.value++;
    _syncLayout(); // kéo lố mép dưới → trang giãn ngay
    _syncSelection();
  }

  /// Thả chuột: 1 bước Undo cho cả lượt kéo (không đổi gì → không ghi).
  void endDrag() {
    final i = _dragIndex;
    final original = _dragOriginal;
    _dragIndex = null;
    _dragOriginal = null;
    _dragHandle = null;
    _dragPointer = null;
    _dragVertex = null;
    _dragFrozen = false;
    final tap = _tapArmed;
    _tapArmed = false;
    if (i == null || original == null) return;
    final current = _elements[i];
    if (identical(current, original)) {
      // Bấm (không kéo) lên đối tượng Đại số đã chọn → tô / đổi vùng.
      if (tap && current is AlgebraElement) {
        _tapAlgebra(i, _dragStart);
        return;
      }
      notifyListeners();
      return;
    }
    _push(UpdateElementCommand(i, original, current));
  }

  /// Gọi ngay sau [beginDrag] khi bấm lên đối tượng ĐÃ chọn sẵn: thả mà
  /// không kéo sẽ là bấm vùng (Đại số).
  void armAlgebraTap() => _tapArmed = true;

  AlgebraElement _draggedAlgebra(AlgebraElement o, SelectionHandle h, Offset p,
      {required bool keepAspect}) {
    if (h == SelectionHandle.body) {
      final d = p - _dragStart;
      return o.moveTo(_clampX(o.x + d.dx, o.width), o.y + d.dy);
    }
    final box = (x: o.x, y: o.y, width: o.width, height: o.height);
    if (o.lockAspect && !h.isCorner) {
      // Khóa tỉ lệ: tay nắm cạnh hoạt động như góc gần nhất.
      h = switch (h) {
        SelectionHandle.leftEdge => SelectionHandle.bottomLeft,
        SelectionHandle.topEdge => SelectionHandle.topRight,
        _ => SelectionHandle.bottomRight,
      };
    }
    final BoxRect r;
    if (h.isCorner && (keepAspect || o.lockAspect)) {
      r = resizeKeepingAspect(box, _corners.indexOf(h), p.dx, p.dy,
          minSide: math.max(o.minWidth, o.minHeight));
    } else {
      r = resizeEdges(
        box,
        p.dx,
        p.dy,
        left: h == SelectionHandle.leftEdge ||
            h == SelectionHandle.topLeft ||
            h == SelectionHandle.bottomLeft,
        right: h == SelectionHandle.rightEdge ||
            h == SelectionHandle.topRight ||
            h == SelectionHandle.bottomRight,
        top: h == SelectionHandle.topEdge ||
            h == SelectionHandle.topLeft ||
            h == SelectionHandle.topRight,
        bottom: h == SelectionHandle.bottomEdge ||
            h == SelectionHandle.bottomLeft ||
            h == SelectionHandle.bottomRight,
        minWidth: o.minWidth,
        minHeight: o.minHeight,
      );
    }
    return o.withFrame(r.x, r.y, r.width, r.height);
  }

  /// Vị trí ngang kẹp trong lề trái / phải trang cho khung rộng [width].
  static double _clampX(double x, double width) {
    final max = PageLayout.pageWidth - width;
    return x.clamp(math.min(0.0, max), math.max(0.0, max)).toDouble();
  }

  ImageElement _draggedImage(ImageElement o, SelectionHandle h, Offset p) {
    if (h == SelectionHandle.body) {
      final d = p - _dragStart;
      return o.copyWith(x: _clampX(o.x + d.dx, o.width), y: o.y + d.dy);
    }
    final r = resizeKeepingAspect(
      (x: o.x, y: o.y, width: o.width, height: o.height),
      _corners.indexOf(h),
      p.dx,
      p.dy,
      minSide: ImageElement.minSide,
    );
    return o.copyWith(x: r.x, y: r.y, width: r.width, height: r.height);
  }

  MathStampElement _draggedStamp(
      MathStampElement o, SelectionHandle h, Offset p,
      {required bool keepAspect}) {
    if (h == SelectionHandle.body) {
      final d = p - _dragStart;
      return o.copyWith(x: _clampX(o.x + d.dx, o.width), y: o.y + d.dy);
    }
    final box = (x: o.x, y: o.y, width: o.width, height: o.height);
    final BoxRect r;
    if (h.isCorner && keepAspect) {
      r = resizeKeepingAspect(box, _corners.indexOf(h), p.dx, p.dy,
          minSide: MathStampElement.minSide);
    } else {
      // Kéo tự do: cạnh → 1 chiều; góc → cả 2 chiều độc lập.
      r = resizeEdges(
        box,
        p.dx,
        p.dy,
        left: h == SelectionHandle.leftEdge ||
            h == SelectionHandle.topLeft ||
            h == SelectionHandle.bottomLeft,
        right: h == SelectionHandle.rightEdge ||
            h == SelectionHandle.topRight ||
            h == SelectionHandle.bottomRight,
        top: h == SelectionHandle.topEdge ||
            h == SelectionHandle.topLeft ||
            h == SelectionHandle.topRight,
        bottom: h == SelectionHandle.bottomEdge ||
            h == SelectionHandle.bottomLeft ||
            h == SelectionHandle.bottomRight,
        minWidth: MathStampElement.minSide,
        minHeight: MathStampElement.minSide,
      );
    }
    return o.copyWith(x: r.x, y: r.y, width: r.width, height: r.height);
  }

  TextElement _draggedText(TextElement o, SelectionHandle h, Offset p) {
    switch (h) {
      case SelectionHandle.rightEdge:
        // Kéo cạnh phải: đổi bề ngang khung, chữ tự xuống dòng lại.
        final max = math.max(o.fontSize, PageLayout.pageWidth - o.x);
        final box = (p.dx - o.x).clamp(math.min(o.fontSize * 2, max), max);
        return ElementRenderer.relayoutText(o, boxWidth: box.toDouble());
      case SelectionHandle.bottomRight:
        // Kéo góc dưới-phải: phóng to / thu nhỏ cỡ chữ (khung co giãn theo).
        final scale =
            math.max((p.dx - o.x) / o.frameWidth, (p.dy - o.y) / o.height);
        final fs = (o.fontSize * scale)
            .clamp(TextElement.minFontSize, TextElement.maxFontSize)
            .toDouble();
        final box = o.boxWidth;
        return ElementRenderer.relayoutText(
          o,
          fontSize: fs,
          boxWidth: box == null
              ? null
              : math.min(box * fs / o.fontSize, PageLayout.pageWidth - o.x),
        );
      case SelectionHandle.body:
      case SelectionHandle.topLeft:
      case SelectionHandle.topRight:
      case SelectionHandle.bottomLeft:
      case SelectionHandle.leftEdge:
      case SelectionHandle.topEdge:
      case SelectionHandle.bottomEdge:
        final d = p - _dragStart;
        // Chữ tự xuống dòng: chừa lề phải để kéo không làm chữ wrap thêm.
        final width = o.boxWidth ?? o.width + ElementRenderer.textRightPadding;
        return ElementRenderer.relayoutText(o,
            x: _clampX(o.x + d.dx, width), y: o.y + d.dy);
    }
  }

  CodeBlockElement _draggedCode(
      CodeBlockElement o, SelectionHandle h, Offset p) {
    switch (h) {
      case SelectionHandle.rightEdge:
        // Kéo cạnh phải: đổi bề ngang khung, dòng dài tự xuống dòng lại.
        final max = math.max(o.fontSize * 8, PageLayout.pageWidth - o.x);
        final box = (p.dx - o.x).clamp(math.min(o.fontSize * 8, max), max);
        return CodeBlockRenderer.relayout(o, boxWidth: box.toDouble());
      case SelectionHandle.bottomRight:
        // Kéo góc dưới-phải: cỡ chữ code 12–48 (khung co giãn theo).
        final scale = math.max((p.dx - o.x) / o.width, (p.dy - o.y) / o.height);
        final fs = (o.fontSize * scale)
            .clamp(CodeBlockElement.minFontSize, CodeBlockElement.maxFontSize)
            .toDouble();
        final box = o.boxWidth;
        return CodeBlockRenderer.relayout(
          o,
          fontSize: fs,
          boxWidth: box == null
              ? null
              : math.min(box * fs / o.fontSize, PageLayout.pageWidth - o.x),
        );
      case SelectionHandle.body:
      case SelectionHandle.topLeft:
      case SelectionHandle.topRight:
      case SelectionHandle.bottomLeft:
      case SelectionHandle.leftEdge:
      case SelectionHandle.topEdge:
      case SelectionHandle.bottomEdge:
        final d = p - _dragStart;
        final width = o.boxWidth ?? o.width + ElementRenderer.textRightPadding;
        return CodeBlockRenderer.relayout(o,
            x: _clampX(o.x + d.dx, width), y: o.y + d.dy);
    }
  }

  /// Thay đối tượng đang chọn bằng [update] — 1 bước Undo, giữ nguyên chọn.
  void _updateSelected(CanvasElement Function(CanvasElement e) update) {
    final i = selectedIndex;
    if (i == null || _busy) return;
    final old = _elements[i];
    final next = update(old);
    if (identical(next, old)) return;
    _execute(UpdateElementCommand(i, old, next));
    _syncSelection();
  }

  /// Xóa chữ / ảnh đang chọn (Delete) — 1 bước Undo.
  bool deleteSelected() {
    final i = selectedIndex;
    if (i == null || _busy) return false;
    final removed = _elements.removeAt(i);
    _setSelected(null);
    _push(RemoveElementsCommand([RemovedElement(i, removed)]));
    return true;
  }

  /// Phím Delete / Backspace: đồ thị đang chọn đỉnh / cạnh → xóa đỉnh /
  /// cạnh đó; còn lại như [deleteSelected].
  bool deleteKey() {
    if (_busy) return false;
    if (_deleteGraphFocus()) {
      notifyListeners();
      return true;
    }
    return deleteSelected();
  }

  /// Esc: đang gõ → xác nhận; đang chọn → bỏ chọn; Tổng quan → về Viết.
  void escape() {
    if (isEditingText) {
      commitTextEdit();
    } else if (_connectMode && selectedElement is SimGraph) {
      toggleSimConnect();
    } else if (selectedIndex != null) {
      select(null);
    } else {
      overview = false;
    }
  }

  /// Bấm đúp đối tượng [index]: chữ → sửa nội dung tại chỗ; ảnh → thay ảnh.
  void activate(int index) {
    if (index < 0 || index >= _elements.length) return;
    final e = _elements[index];
    if (e is TextElement) {
      startTextEdit(index: index, at: Offset(e.x, e.y));
    } else if (e is CodeBlockElement) {
      startCodeEdit(index: index, at: Offset(e.x, e.y));
    } else if (e is ImageElement) {
      select(index);
      onReplaceImage?.call(index);
    } else {
      select(index);
    }
  }

  // ----- Chữ đang chọn (thanh nổi)

  /// Chữ đang chọn, hoặc null.
  TextElement? get selectedText {
    final e = selectedElement;
    return e is TextElement ? e : null;
  }

  /// [−] / [+]: đổi cỡ chữ [steps] × [fontStep] (10–96px).
  void stepSelectedFontSize(int steps) => _updateSelected((e) {
        if (e is CodeBlockElement) {
          final fs = (e.fontSize + steps * fontStep)
              .clamp(CodeBlockElement.minFontSize, CodeBlockElement.maxFontSize)
              .toDouble();
          return fs == e.fontSize
              ? e
              : CodeBlockRenderer.relayout(e, fontSize: fs);
        }
        if (e is! TextElement) return e;
        final fs = (e.fontSize + steps * fontStep)
            .clamp(TextElement.minFontSize, TextElement.maxFontSize)
            .toDouble();
        return fs == e.fontSize
            ? e
            : ElementRenderer.relayoutText(e, fontSize: fs);
      });

  // ----- Ảnh đang chọn (thanh nổi)

  ImageElement? get selectedImage {
    final e = selectedElement;
    return e is ImageElement ? e : null;
  }

  /// [−] / [+]: phóng to / thu nhỏ ảnh hoặc mẫu hình quanh tâm, giữ tỉ lệ.
  void scaleSelectedImage(double factor) => _updateSelected((e) {
        final (minSide, frame) = switch (e) {
          ImageElement() => (ImageElement.minSide, frameOf(e)),
          MathStampElement() => (MathStampElement.minSide, frameOf(e)),
          _ => (0.0, Rect.zero),
        };
        if (frame.isEmpty) return e;
        final k =
            math.max(factor, minSide / math.min(frame.width, frame.height));
        final w = frame.width * k;
        final h = frame.height * k;
        final c = frame.center;
        final x = _clampX(c.dx - w / 2, w);
        final y = c.dy - h / 2;
        return switch (e) {
          ImageElement() => e.copyWith(x: x, y: y, width: w, height: h),
          MathStampElement() => e.copyWith(x: x, y: y, width: w, height: h),
          _ => e,
        };
      });

  /// Xoay 90° theo chiều kim đồng hồ quanh tâm ảnh.
  void rotateSelectedImage() => _updateSelected((e) {
        if (e is! ImageElement) return e;
        final c = Offset(e.x + e.width / 2, e.y + e.height / 2);
        return e.copyWith(
          x: _clampX(c.dx - e.height / 2, e.height),
          y: c.dy - e.width / 2,
          width: e.height,
          height: e.width,
          quarterTurns: (e.quarterTurns + 1) % 4,
        );
      });

  /// Về cỡ gốc của ảnh (1 px = 1 đơn vị, thu nhỏ nếu to hơn trang), giữ tâm.
  /// Ảnh chưa giải mã xong → bỏ qua.
  void resetSelectedImageSize() => _updateSelected((e) {
        if (e is! ImageElement) return e;
        final image = ImageDecodeCache.get(e);
        if (image == null) return e;
        final pw = (e.isSideways ? image.height : image.width).toDouble();
        final ph = (e.isSideways ? image.width : image.height).toDouble();
        final r = placeImage(
          pixelWidth: pw,
          pixelHeight: ph,
          pageWidth: PageLayout.pageWidth,
          pageHeight: PageLayout.pageHeight,
          centerX: e.x + e.width / 2,
          centerY: e.y + e.height / 2,
        );
        return e.copyWith(x: r.x, y: r.y, width: r.width, height: r.height);
      });

  /// Thay dữ liệu ảnh [index] bằng ảnh mới [pixelWidth] × [pixelHeight]:
  /// giữ vị trí và bề rộng, chiều cao theo tỉ lệ ảnh mới — 1 bước Undo.
  void replaceImage(
    int index, {
    required String imageId,
    required Uint8List bytes,
    required int pixelWidth,
    required int pixelHeight,
  }) {
    if (_busy || index < 0 || index >= _elements.length) return;
    final old = _elements[index];
    if (old is! ImageElement || pixelWidth <= 0 || pixelHeight <= 0) return;
    final next = ImageElement(
      imageId: imageId,
      bytes: bytes,
      x: old.x,
      y: old.y,
      width: old.width,
      height: old.width * pixelHeight / pixelWidth,
    );
    _execute(UpdateElementCommand(index, old, next));
    _setSelected(index);
  }

  /// Chèn ảnh vào trang đang chọn (1 bước Undo) và chọn luôn ảnh đó (hiện
  /// thanh nổi để chỉnh nhanh); công cụ hiện tại giữ nguyên.
  void insertImage(ImageElement image) => insertElement(image);

  /// Chèn [element] (ảnh / chữ / code dán vào) vào trang đang chọn — 1 bước
  /// Undo — và chọn luôn nếu chọn được.
  void insertElement(CanvasElement element) {
    if (isEditingText) commitTextEdit();
    if (_busy) return;
    _execute(AddElementCommand(element));
    if (element is CodeBlockElement) _codeLanguage = element.language;
    select(_elements.length - 1);
  }

  // ----- Mẫu hình học đang chọn (thanh nổi)

  MathStampElement? get selectedStamp {
    final e = selectedElement;
    return e is MathStampElement ? e : null;
  }

  /// Bật / tắt nhãn (tên đỉnh, độ dài...) của mẫu đang chọn — 1 bước Undo.
  void toggleSelectedStampLabels() => _updateSelected(
      (e) => e is MathStampElement ? e.copyWith(showLabels: !e.showLabels) : e);

  /// Đổi nét liền ⇄ nét đứt cho mẫu đang chọn — 1 bước Undo.
  void toggleSelectedStampDashed() => _updateSelected(
      (e) => e is MathStampElement ? e.copyWith(dashed: !e.dashed) : e);

  /// Bật / tắt đường phụ của mẫu đang chọn — 1 bước Undo.
  void toggleSelectedStampConstruction() =>
      _updateSelected((e) => e is MathStampElement
          ? e.copyWith(showConstruction: !e.showConstruction)
          : e);

  /// Tỉ lệ rộng / cao chuẩn của mẫu (null nếu mẫu không có trong catalog).
  static double? stampAspect(MathStampElement e) {
    final f = StampCatalog.byId(e.stampId)?.figure;
    return f == null ? null : f.width / f.height;
  }

  /// Mẫu hình đang chọn bị kéo lệch khỏi tỉ lệ chuẩn.
  bool get selectedStampDistorted {
    final e = selectedStamp;
    final a = e == null ? null : stampAspect(e);
    return a != null && ((e!.width / e.height) / a - 1).abs() > 0.005;
  }

  /// "Đặt lại tỉ lệ chuẩn": đưa mẫu đang chọn về tỉ lệ thiết kế, giữ tâm và
  /// diện tích khung (không to / nhỏ đi đột ngột) — 1 bước Undo.
  void resetSelectedStampAspect() => _updateSelected((e) {
        if (e is! MathStampElement) return e;
        final a = stampAspect(e);
        if (a == null) return e;
        final area = e.width * e.height;
        var w = math.sqrt(area * a);
        var h = w / a;
        final k = math.max(1.0, MathStampElement.minSide / math.min(w, h));
        w *= k;
        h *= k;
        final c = Offset(e.x + e.width / 2, e.y + e.height / 2);
        return e.copyWith(
            x: _clampX(c.dx - w / 2, w), y: c.dy - h / 2, width: w, height: h);
      });

  /// Chèn mẫu hình vào trang đang chọn (1 bước Undo), chọn luôn và chuyển
  /// sang công cụ Chọn để kéo / đổi cỡ ngay.
  void insertStamp(MathStampElement stamp) {
    if (isEditingText) commitTextEdit();
    if (_busy) return;
    _execute(AddElementCommand(stamp));
    _tool = DrawingTool.select;
    select(_elements.length - 1);
    notifyListeners();
  }

  // ---------------------------------------------------------- Trang

  /// Chọn trang [index]. Bỏ qua khi đang có thao tác dở.
  bool setActivePage(int index) {
    if (index < 0 || index >= _pages.length) return false;
    if (index == _activePage) return true;
    if (_busy) return false;
    _activePage = index;
    _setSelected(null);
    notifyListeners();
    return true;
  }

  /// Khi người dùng cuộn: trang đang chọn đi theo trang ở giữa khung nhìn.
  void followView() {
    if (_overview || _busy || camera.viewport.isEmpty) return;
    final center = camera.toWorld(camera.viewportCenter);
    setActivePage(_stack.nearestPage(center.dy));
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
    _syncLayout(all: true);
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
    _syncLayout(all: true);
    _setSelected(null);
    _changed();
  }

  // ---------------------------------------------------------- Tài liệu

  /// Thay toàn bộ cuốn vở (Bảng mới / Mở file). Lịch sử Undo đi theo
  /// từng [PageDocument] (trang mới tạo → lịch sử rỗng).
  void loadPages(List<PageDocument> pages, {int activePage = 0}) {
    _endBubbleEdit();
    textEdit.value = null;
    active
      ..clear()
      ..setDraft(null)
      ..hideEraser();
    _shapeStart = null;
    _shapeKind = null;
    _erasing = false;
    _resizeIndex = null;
    _dragIndex = null;
    _dragOriginal = null;
    _dragHandle = null;
    _setSelected(null);
    _pages
      ..clear()
      ..addAll(pages.isEmpty ? [PageDocument()] : pages);
    for (final p in _pages) {
      _relayoutTexts(p.elements);
    }
    _activePage = activePage.clamp(0, _pages.length - 1);
    _syncLayout(all: true);
    _changed();
  }

  /// Đo lại mọi khối chữ / code theo font & lề phải hiện tại (file cũ đo bằng
  /// font khác / chưa xuống dòng) để khung chọn & tẩy khớp chữ hiển thị.
  static void _relayoutTexts(List<CanvasElement> elements) {
    for (var i = 0; i < elements.length; i++) {
      final e = elements[i];
      final CanvasElement next;
      if (e is TextElement) {
        next = ElementRenderer.relayoutText(e);
      } else if (e is CodeBlockElement) {
        next = CodeBlockRenderer.relayout(e);
      } else {
        continue;
      }
      final nb = next.bounds;
      final ob = e.bounds;
      if (nb.right != ob.right || nb.bottom != ob.bottom) elements[i] = next;
    }
  }

  /// Thay nội dung bằng một trang duy nhất chứa [elements].
  void loadElements(List<CanvasElement> elements) =>
      loadPages([PageDocument(elements: List.of(elements))]);

  // ---------------------------------------------------------- Undo/Redo

  void undo() {
    if (_busy || _undoStack.isEmpty) return;
    final cmd = _undoStack.removeLast()..revert(_elements);
    _redoStack.add(cmd);
    _setSelected(_keptSelection(cmd)); // chỉ số có thể đã đổi
    _changed();
  }

  void redo() {
    if (_busy || _redoStack.isEmpty) return;
    final cmd = _redoStack.removeLast()..apply(_elements);
    _undoStack.add(cmd);
    _setSelected(_keptSelection(cmd));
    _changed();
  }

  /// Sau Undo / Redo: lệnh chỉ sửa 1 đối tượng mô phỏng (chạy thuật toán
  /// từng bước) → giữ chọn nó để bấm Ctrl+Z liên tục; còn lại → bỏ chọn.
  int? _keptSelection(DrawCommand cmd) {
    if (cmd is! UpdateElementCommand) return null;
    final i = cmd.index;
    if (i >= _elements.length || _elements[i] is! SimElement) return null;
    return i == _selected ? i : null;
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

  /// Cho phần mở rộng (sim_interaction.dart) báo thay đổi.
  void _notify() => notifyListeners();

  void _changed() {
    _syncLayout();
    revision.value++;
    notifyListeners();
  }

  // ---------------------------------------------------- Chiều cao trang

  PageStack _stack = PageStack.uniform(1);
  final List<double> _heights = <double>[PageLayout.pageHeight];

  /// Dải trang hiện tại: trang có nội dung lố mép dưới tự dài ra (xem
  /// [PageGrowth]). Dùng thay [PageLayout.origin] / [PageLayout.pageAt]…
  PageStack get layout => _stack;

  /// Tính lại chiều cao trang đang chọn ([all]: mọi trang — sau khi mở
  /// file / thêm / xóa trang) và báo camera nếu dải trang đổi.
  void _syncLayout({bool all = false}) {
    if (all || _heights.length != _pages.length) {
      _heights
        ..clear()
        ..addAll([for (final p in _pages) PageGrowth.heightOf(p.elements)]);
    } else {
      _heights[_activePage] = PageGrowth.heightOf(_elements);
    }
    if (_stack.sameHeights(_heights)) return;
    _stack = PageStack(_heights);
    camera.pages = _stack;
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
