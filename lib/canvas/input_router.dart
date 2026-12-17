import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../models/stroke_point.dart';
import 'drawing_controller.dart';
import 'hold_detector.dart';

enum _Action { draw, erase, shape, pan, textPress, textMove, resizeArray }

/// Nhận pointer thô qua [Listener], phân nhánh theo thiết bị và công cụ.
///
/// - mouse: nút trái dùng công cụ hiện tại; chuột giữa hoặc Space+kéo → pan.
/// - stylus: theo công cụ hiện tại, đọc lực nhấn.
/// - invertedStylus (đầu tẩy của bút): luôn là tẩy.
/// - touch: dùng công cụ khi chưa thấy bút; khi đã thấy bút thì ngón tay chỉ
///   kéo bảng (palm rejection).
/// - Cuộn chuột: Ctrl → zoom quanh con trỏ; thường → pan dọc; Shift → pan ngang.
/// - Array: kéo cạnh phải để thêm/giãn ô; bấm đúp vào ô để gõ giá trị.
/// - Smart Shape: vẽ rồi giữ yên ~400ms → nắn nét (xem [HoldDetector]).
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
  int? _pressedText;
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
        DrawingTool.hand => _Action.pan,
        DrawingTool.pen => _Action.draw,
        DrawingTool.eraser => _Action.erase,
        DrawingTool.text => _Action.textPress,
        _ => _Action.shape,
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

  Offset _world(PointerEvent e) => _c.camera.toWorld(e.localPosition);

  StrokePoint _toPoint(PointerEvent e) {
    final w = _world(e);
    var pressure = 0.5;
    if (_hasPressure(e)) {
      pressure = ((e.pressure - e.pressureMin) / (e.pressureMax - e.pressureMin))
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
    var action = _resolve(e);
    if (action == null) return;
    final world = _world(e);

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
        final kind = _c.tool.shapeKind;
        if (kind != null) _c.beginShape(kind, world);
      case _Action.pan:
        _c.panning = true;
      case _Action.textPress:
        _pressedText = _c.textIndexAt(world);
      case _Action.textMove:
      case _Action.resizeArray:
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
      case _Action.pan:
        _c.camera.panBy(e.localDelta);
      case _Action.textPress:
        final index = _pressedText;
        if (index != null &&
            (e.localPosition - _downScreen).distance > _tapSlop) {
          _action = _Action.textMove;
          _c.beginMoveText(index, _c.camera.toWorld(_downScreen));
          _c.moveTextTo(_world(e));
        }
      case _Action.textMove:
        _c.moveTextTo(_world(e));
      case _Action.resizeArray:
        _c.resizeArrayTo(_world(e),
            stretch: HardwareKeyboard.instance.isShiftPressed);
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
      case _Action.pan:
        _c.panning = false;
      case _Action.textPress:
        final cell = _pressedText == null ? _c.arrayCellAt(world) : null;
        if (cell != null) {
          _c.startCellEdit(cell.$1, cell.$2);
        } else {
          _c.startTextEdit(index: _pressedText, at: world);
        }
      case _Action.textMove:
        _c.endMoveText();
      case _Action.resizeArray:
        _c.endArrayResize();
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
      case _Action.pan:
        _c.panning = false;
      case _Action.textMove:
        _c.endMoveText();
      case _Action.resizeArray:
        _c.endArrayResize();
      case _Action.textPress:
      case null:
        break;
    }
    _reset();
  }

  void _reset() {
    _pointer = null;
    _action = null;
    _pressedText = null;
  }

  /// Rê chuột: đổi con trỏ khi nằm trên tay nắm cạnh phải Array.
  void _onHover(PointerHoverEvent e) {
    final tool = _c.tool;
    final usable = tool != DrawingTool.hand && tool != DrawingTool.eraser;
    _c.hoverResize = usable && _c.arrayRightEdgeAt(_world(e)) != null;
  }

  void _onSignal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    final keyboard = HardwareKeyboard.instance;
    final d = e.scrollDelta;
    if (keyboard.isControlPressed) {
      _c.camera.zoomAt(e.localPosition, math.exp(-d.dy * 0.0025));
    } else if (keyboard.isShiftPressed && d.dx == 0) {
      _c.camera.panBy(Offset(-d.dy, 0));
    } else {
      _c.camera.panBy(-d);
    }
  }

  // Touchpad chính xác (Precision Touchpad): 2 ngón kéo = pan, chụm = zoom.
  void _onPanZoomStart(PointerPanZoomStartEvent e) => _lastPanZoomScale = 1;

  void _onPanZoomUpdate(PointerPanZoomUpdateEvent e) {
    _c.camera.panBy(e.localPanDelta);
    final ratio = e.scale / _lastPanZoomScale;
    _lastPanZoomScale = e.scale;
    if (ratio != 1) _c.camera.zoomAt(e.localPosition, ratio);
  }

  MouseCursor get _cursor {
    if (_c.panning) return SystemMouseCursors.grabbing;
    if (_c.spaceHeld || _c.tool == DrawingTool.hand) {
      return SystemMouseCursors.grab;
    }
    if (_c.resizeCursor) return SystemMouseCursors.resizeLeftRight;
    if (_c.tool == DrawingTool.text) return SystemMouseCursors.text;
    return SystemMouseCursors.precise;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, child) =>
          MouseRegion(cursor: _cursor, child: child),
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
        child: widget.child,
      ),
    );
  }
}
