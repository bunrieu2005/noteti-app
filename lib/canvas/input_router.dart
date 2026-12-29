import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../geometry/algebra_layout.dart';
import '../models/algebra/algebra_element.dart';
import '../models/math_stamp.dart';
import '../models/stroke_point.dart';
import 'drawing_controller.dart';
import 'hold_detector.dart';

enum _Action {
  draw,
  erase,
  shape,

  /// Kéo vẽ hình cơ bản (công cụ [DrawingTool.shape]).
  stampDraw,
  pan,

  /// Công cụ Chữ bấm vào chỗ trống: thả ra → tạo chữ / sửa ô Array.
  textPress,

  /// Công cụ Code bấm vào chỗ trống: thả ra → gõ khối code mới.
  codePress,
  resizeArray,

  /// Công cụ Chọn bấm vào chỗ trống (chỉ bỏ chọn).
  select,

  /// Kéo thân / tay nắm của chữ hoặc ảnh đang chọn.
  selectionDrag,

  /// Bấm-kéo quét tô các ô (lưới xúc xắc đang chọn).
  algebraPaint,
}

/// Nhận pointer thô qua [Listener], phân nhánh theo thiết bị và công cụ.
///
/// - mouse: nút trái dùng công cụ hiện tại; chuột giữa hoặc Space+kéo → pan.
/// - stylus: theo công cụ hiện tại, đọc lực nhấn.
/// - invertedStylus (đầu tẩy của bút): luôn là tẩy.
/// - touch: dùng công cụ khi chưa thấy bút; khi đã thấy bút thì ngón tay chỉ
///   kéo bảng (palm rejection).
/// - Ctrl + cuộn chuột → zoom quanh con trỏ (cuộn thường: [PageScroller]).
/// - Array: kéo cạnh phải để thêm/giãn ô; bấm đúp vào ô để gõ giá trị.
/// - Smart Shape: vẽ rồi giữ yên ~400ms → nắn nét (xem [HoldDetector]).
/// - Chữ & ảnh (công cụ Chọn hoặc Chữ): bấm 1 lần → chọn; kéo thân → di
///   chuyển; kéo tay nắm → đổi cỡ (ảnh: 4 góc; chữ: góc dưới-phải = cỡ chữ,
///   cạnh phải = bề ngang khung); bấm đúp → sửa chữ tại chỗ / thay ảnh; bấm
///   chỗ trống → bỏ chọn.
/// - Khối code (công cụ Chọn / Chữ / Code): như chữ — góc dưới-phải = cỡ
///   chữ, cạnh phải = bề ngang khung, bấm đúp = sửa code tại chỗ; bấm nút
///   [Copy] trên thanh tiêu đề → chép code. Công cụ Code bấm chỗ trống →
///   gõ khối code mới.
/// - Mẫu hình học: chỉ công cụ Chọn chọn / kéo / đổi cỡ (4 góc, giữ tỉ lệ);
///   công cụ Chữ bấm lên hình để gõ ghi chú.
/// - Mô phỏng (mảng / bảng, công cụ Chọn): bấm ô → chọn ô; kéo mũi tên con
///   trỏ → hít sang ô khác; kéo chỗ khác → di chuyển; bấm đúp ô → sửa giá
///   trị (Tab: ô kế); bấm đúp con trỏ → lật lên / xuống; chuột phải vào ô
///   (mọi công cụ) → đổi màu trạng thái.
/// - Bút / Tẩy / Hình: luôn vẽ đè lên chữ, ảnh và mẫu hình, không bao giờ
///   chọn hay làm xê dịch chúng (bấm xuống chỉ bỏ vùng chọn đang có).
class InputRouter extends StatefulWidget {
  const InputRouter({super.key, required this.controller, required this.child});

  final DrawingController controller;
  final Widget child;

  @override
  State<InputRouter> createState() => _InputRouterState();
}

class _InputRouterState extends State<InputRouter> {
  /// Kéo quá ngưỡng này (px màn hình) thì không còn là "bấm".
  static const double _tapSlop = 4;

  /// Hai lần bấm cách nhau trong khoảng này (px) mới tính là bấm đúp.
  static const double _doubleTapSlop = 8;

  int? _pointer;
  _Action? _action;
  bool _stylusSeen = false;
  Offset _downScreen = Offset.zero;
  double _lastPanZoomScale = 1;
  Duration? _lastTapTime;
  Offset _lastTapPosition = Offset.zero;

  late final HoldDetector _hold = HoldDetector(onHold: _onHold);

  DrawingController get _c => widget.controller;

  @override
  void dispose() {
    _hold.cancel();
    super.dispose();
  }

  _Action get _toolAction => switch (_c.tool) {
        DrawingTool.select => _Action.select,
        DrawingTool.hand => _Action.pan,
        DrawingTool.pen => _Action.draw,
        DrawingTool.eraser => _Action.erase,
        DrawingTool.text => _Action.textPress,
        DrawingTool.code => _Action.codePress,
        DrawingTool.line => _Action.shape,
        DrawingTool.shape => _Action.stampDraw,
      };

  static bool get _spacePressed => HardwareKeyboard.instance.logicalKeysPressed
      .contains(LogicalKeyboardKey.space);

  _Action? _resolve(PointerDownEvent e) {
    switch (e.kind) {
      case PointerDeviceKind.mouse:
        if ((e.buttons & kMiddleMouseButton) != 0) return _Action.pan;
        if ((e.buttons & kPrimaryMouseButton) == 0) return null;
        return _spacePressed ? _Action.pan : _toolAction;
      case PointerDeviceKind.stylus:
        _stylusSeen = true;
        return _toolAction;
      case PointerDeviceKind.invertedStylus:
        _stylusSeen = true;
        return _Action.erase;
      case PointerDeviceKind.touch:
        return _stylusSeen ? _Action.pan : _toolAction;
      default:
        return null; // trackpad (xử lý riêng qua pan-zoom), unknown
    }
  }

  /// Các thao tác được phép "nhường" cho tay nắm / ô của Array.
  static bool _canUseArrayGestures(_Action a) =>
      a == _Action.draw || a == _Action.shape || a == _Action.textPress;

  static bool _isPen(PointerDeviceKind kind) =>
      kind == PointerDeviceKind.stylus ||
      kind == PointerDeviceKind.invertedStylus;

  static bool _hasPressure(PointerEvent e) =>
      _isPen(e.kind) && e.pressureMax > e.pressureMin;

  /// Tọa độ tài liệu (cả dải trang) của điểm màn hình.
  Offset _doc(Offset screen) => _c.camera.toWorld(screen);

  /// Tọa độ trong trang đang chọn — hệ tọa độ mà controller dùng.
  Offset _local(Offset screen) =>
      _doc(screen) - _c.layout.origin(_c.activePageIndex);

  Offset _world(PointerEvent e) => _local(e.localPosition);

  /// Trang dưới điểm màn hình, null nếu ở mặt bàn / khe giữa các trang.
  int? _pageAt(Offset screen) => _c.layout.pageAt(_doc(screen));

  StrokePoint _toPoint(PointerEvent e) {
    final w = _world(e);
    var pressure = 0.5;
    if (_hasPressure(e)) {
      pressure =
          ((e.pressure - e.pressureMin) / (e.pressureMax - e.pressureMin))
              .clamp(0.0, 1.0);
    }
    return StrokePoint(w.dx, w.dy, pressure);
  }

  bool _isDoubleTap(PointerDownEvent e) {
    final last = _lastTapTime;
    return last != null &&
        e.timeStamp - last <= kDoubleTapTimeout &&
        (e.localPosition - _lastTapPosition).distance <= _doubleTapSlop;
  }

  void _onHold() {
    if (_action == _Action.draw) _c.trySnapActiveStroke();
  }

  void _onDown(PointerDownEvent e) {
    if (_pointer != null) return; // chỉ theo dõi 1 con trỏ tại một thời điểm
    if (_c.isEditingText) {
      _c.commitTextEdit(); // bấm ra ngoài ô chữ = xác nhận
      return;
    }
    if (e.kind == PointerDeviceKind.mouse &&
        (e.buttons & kSecondaryMouseButton) != 0) {
      // Chuột phải vào ô mảng / bảng mô phỏng: đổi màu trạng thái ô.
      final page = _pageAt(e.localPosition);
      if (page != null && _c.setActivePage(page)) {
        _c.cycleSimMarkAt(_world(e));
      }
      return;
    }
    var action = _resolve(e);
    if (action == null) return;
    if (action != _Action.pan) {
      // Công cụ vẽ chỉ chạy trên trang giấy; bấm vào trang nào thì chọn trang đó.
      final page = _pageAt(e.localPosition);
      if (page == null || !_c.setActivePage(page)) return;
    }
    final world = _world(e);

    final canSelect = action == _Action.select ||
        action == _Action.textPress ||
        action == _Action.codePress;
    if (canSelect) {
      // Nút [Copy] trên thanh tiêu đề khối code.
      final copy = _c.codeCopyButtonAt(world);
      if (copy != null) {
        _c.copyCodeAt(copy);
        return;
      }
    }

    if (action != _Action.pan) {
      final selected = _c.selectedIndex;
      // Chế độ vẽ hình: hình vừa vẽ (đang chọn) vẫn kéo / đổi cỡ được.
      final shapeHandles =
          action == _Action.stampDraw && _c.selectedElement is MathStampElement;
      final handle =
          canSelect || shapeHandles ? _c.selectionHandleAt(world) : null;
      if (selected != null && handle != null) {
        if (handle == SelectionHandle.body && _isDoubleTap(e)) {
          _lastTapTime = null;
          _c.activateAt(selected, world); // sửa chữ / ô / thay ảnh
          return;
        }
        final target = _c.selectedElement;
        if (handle == SelectionHandle.body &&
            target is AlgebraElement &&
            algebraPaintable(target) &&
            _c.beginAlgebraPaint(selected, world)) {
          action = _Action.algebraPaint;
        } else {
          action = _Action.selectionDrag;
          _c.beginDrag(selected, world, handle);
          // Bấm (không kéo) lên đối tượng Đại số đã chọn = tô / đổi vùng.
          if (handle == SelectionHandle.body) _c.armAlgebraTap();
        }
      } else if (canSelect) {
        final hit =
            _c.selectableAt(world, includeStamps: action == _Action.select);
        if (hit != null) {
          _c.select(hit);
          action = _Action.selectionDrag;
          _c.beginDrag(hit, world, SelectionHandle.body);
        } else if (selected != null || action == _Action.select) {
          // Bấm chỗ trống: chỉ bỏ chọn (công cụ Chữ / Code: lần bấm sau mới
          // tạo chữ / code).
          _c.select(null);
          if (action != _Action.textPress || _c.arrayCellAt(world) == null) {
            return;
          }
        }
      } else if (selected != null) {
        _c.select(null); // công cụ vẽ: bỏ chọn rồi vẽ đè bình thường
      }
    }

    if (_canUseArrayGestures(action)) {
      final edge = _c.arrayRightEdgeAt(world);
      if (edge != null) {
        action = _Action.resizeArray;
        _c.beginArrayResize(edge);
      } else if (_isDoubleTap(e)) {
        final cell = _c.arrayCellAt(world);
        if (cell != null) {
          _lastTapTime = null;
          _c.startCellEdit(cell.$1, cell.$2);
          return;
        }
      }
    }

    _pointer = e.pointer;
    _action = action;
    _downScreen = e.localPosition;
    switch (action) {
      case _Action.draw:
        _c.beginStroke(_toPoint(e), pressureSensitive: _hasPressure(e));
        if (_c.smartShape) _hold.start(e.localPosition);
      case _Action.erase:
        _c.beginErase(world);
      case _Action.shape:
        _c.beginLine(world);
      case _Action.stampDraw:
        _c.beginStampDraw(world);
      case _Action.pan:
        _c.panning = true;
      case _Action.textPress:
      case _Action.codePress:
      case _Action.resizeArray:
      case _Action.select:
      case _Action.selectionDrag:
      case _Action.algebraPaint:
        break;
    }
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    switch (_action) {
      case _Action.draw:
        if (_hold.move(e.localPosition)) _c.cancelSnapPreview();
        _c.extendStroke(_toPoint(e));
      case _Action.erase:
        _c.eraseTo(_world(e));
      case _Action.shape:
        _c.updateShape(_world(e),
            constrain: HardwareKeyboard.instance.isShiftPressed);
      case _Action.stampDraw:
        _c.updateStampDraw(_world(e),
            constrain: HardwareKeyboard.instance.isShiftPressed);
      case _Action.pan:
        _c.camera.panBy(e.localDelta);
      case _Action.resizeArray:
        _c.resizeArrayTo(_world(e),
            stretch: HardwareKeyboard.instance.isShiftPressed);
      case _Action.selectionDrag:
        // Shift khi kéo góc mẫu hình: khóa tỉ lệ.
        _c.dragTo(_world(e),
            keepAspect: HardwareKeyboard.instance.isShiftPressed);
      case _Action.algebraPaint:
        _c.algebraPaintTo(_world(e));
      case _Action.textPress:
      case _Action.codePress:
      case _Action.select:
      case null:
        break;
    }
  }

  void _onUp(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    _hold.cancel();
    final world = _world(e);
    switch (_action) {
      case _Action.draw:
        _c.endStroke();
      case _Action.erase:
        _c.endErase();
      case _Action.shape:
        _c.endShape();
      case _Action.stampDraw:
        _c.endStampDraw(world,
            constrain: HardwareKeyboard.instance.isShiftPressed);
      case _Action.pan:
        _c
          ..panning = false
          ..followView();
      case _Action.textPress:
        final cell = _c.arrayCellAt(world);
        if (cell != null) {
          _c.startCellEdit(cell.$1, cell.$2);
        } else {
          _c.startTextEdit(at: world);
        }
      case _Action.codePress:
        _c.startCodeEdit(at: world);
      case _Action.resizeArray:
        _c.endArrayResize();
      case _Action.selectionDrag:
        _c.endDrag();
      case _Action.algebraPaint:
        _c.endAlgebraPaint();
      case _Action.select:
      case null:
        break;
    }
    // Ghi nhận cú "bấm" (không kéo) để nhận bấm đúp lần sau.
    if ((e.localPosition - _downScreen).distance <= _tapSlop) {
      _lastTapTime = e.timeStamp;
      _lastTapPosition = e.localPosition;
    } else {
      _lastTapTime = null;
    }
    _reset();
  }

  void _onCancel(PointerCancelEvent e) {
    if (e.pointer != _pointer) return;
    _hold.cancel();
    switch (_action) {
      case _Action.draw:
        _c.cancelStroke();
      case _Action.erase:
        _c.endErase();
      case _Action.shape:
        _c.cancelShape();
      case _Action.stampDraw:
        _c.cancelStampDraw();
      case _Action.pan:
        _c.panning = false;
      case _Action.resizeArray:
        _c.endArrayResize();
      case _Action.algebraPaint:
        _c.endAlgebraPaint();
      case _Action.selectionDrag:
        _c.endDrag();
      case _Action.textPress:
      case _Action.codePress:
      case _Action.select:
      case null:
        break;
    }
    _reset();
  }

  void _reset() {
    _pointer = null;
    _action = null;
  }

  /// Rê chuột: đổi con trỏ khi nằm trên tay nắm cạnh phải Array, trên chữ /
  /// ảnh chọn được (di chuyển) hoặc tay nắm khung chọn (đổi cỡ).
  void _onHover(PointerHoverEvent e) {
    final tool = _c.tool;
    // Tay nắm chỉ tính trên trang đang chọn (nơi controller tra cứu).
    final onActive = _pageAt(e.localPosition) == _c.activePageIndex;
    final w = _world(e);
    final canSelect = tool == DrawingTool.select ||
        tool == DrawingTool.text ||
        tool == DrawingTool.code ||
        // Chế độ vẽ hình: chỉ tay nắm của hình vừa vẽ.
        (tool == DrawingTool.shape && _c.selectedElement is MathStampElement);

    var hover = SelectionHover.none;
    if (onActive && canSelect && _c.codeCopyButtonAt(w) != null) {
      hover = SelectionHover.click;
    } else if (onActive && canSelect) {
      hover = switch (_c.selectionHandleAt(w)) {
        SelectionHandle.topLeft ||
        SelectionHandle.bottomRight =>
          SelectionHover.resizeNwse,
        SelectionHandle.topRight ||
        SelectionHandle.bottomLeft =>
          SelectionHover.resizeNesw,
        SelectionHandle.rightEdge ||
        SelectionHandle.leftEdge =>
          SelectionHover.resizeEw,
        SelectionHandle.topEdge ||
        SelectionHandle.bottomEdge =>
          SelectionHover.resizeNs,
        SelectionHandle.body => _c.simPointerAt(w) != null
            ? SelectionHover.resizeEw
            : SelectionHover.move,
        null => tool != DrawingTool.shape &&
                _c.selectableAt(w, includeStamps: tool == DrawingTool.select) !=
                    null
            ? SelectionHover.move
            : SelectionHover.none,
      };
    }
    _c.selectionHover = hover;

    final usable = tool != DrawingTool.hand &&
        tool != DrawingTool.eraser &&
        tool != DrawingTool.select;
    _c.hoverResize = usable &&
        hover == SelectionHover.none &&
        onActive &&
        _c.arrayRightEdgeAt(w) != null;
  }

  /// Ctrl + bánh xe → zoom quanh con trỏ. Cuộn thường do [PageScroller]
  /// đảm nhận (có hoạt ảnh mượt).
  void _onSignal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    if (!HardwareKeyboard.instance.isControlPressed) return;
    _c.camera.zoomAt(e.localPosition, math.exp(-e.scrollDelta.dy * 0.0025));
  }

  // Touchpad chính xác (Precision Touchpad): 2 ngón kéo = pan, chụm = zoom.
  void _onPanZoomStart(PointerPanZoomStartEvent e) => _lastPanZoomScale = 1;

  void _onPanZoomUpdate(PointerPanZoomUpdateEvent e) {
    _c.camera.panBy(e.localPanDelta);
    final ratio = e.scale / _lastPanZoomScale;
    _lastPanZoomScale = e.scale;
    if (ratio != 1) _c.camera.zoomAt(e.localPosition, ratio);
  }

  void _onPanZoomEnd(PointerPanZoomEndEvent e) => _c.followView();

  MouseCursor get _cursor {
    if (_c.panning) return SystemMouseCursors.grabbing;
    if (_c.spaceHeld || _c.tool == DrawingTool.hand) {
      return SystemMouseCursors.grab;
    }
    switch (_c.selectionHover) {
      case SelectionHover.move:
        return SystemMouseCursors.move;
      case SelectionHover.resizeNwse:
        return SystemMouseCursors.resizeUpLeftDownRight;
      case SelectionHover.resizeNesw:
        return SystemMouseCursors.resizeUpRightDownLeft;
      case SelectionHover.resizeEw:
        return SystemMouseCursors.resizeLeftRight;
      case SelectionHover.resizeNs:
        return SystemMouseCursors.resizeUpDown;
      case SelectionHover.click:
        return SystemMouseCursors.click;
      case SelectionHover.none:
        break;
    }
    if (_c.resizeCursor) return SystemMouseCursors.resizeLeftRight;
    if (_c.tool == DrawingTool.text || _c.tool == DrawingTool.code) {
      return SystemMouseCursors.text;
    }
    if (_c.tool == DrawingTool.select) return SystemMouseCursors.basic;
    return SystemMouseCursors.precise;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, child) => MouseRegion(cursor: _cursor, child: child),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: _onCancel,
        onPointerHover: _onHover,
        onPointerSignal: _onSignal,
        onPointerPanZoomStart: _onPanZoomStart,
        onPointerPanZoomUpdate: _onPanZoomUpdate,
        onPointerPanZoomEnd: _onPanZoomEnd,
        child: widget.child,
      ),
    );
  }
}
