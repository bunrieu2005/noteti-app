import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../models/stroke_point.dart';
import 'drawing_controller.dart';

enum _Action { draw, erase, shape, pan, textPress, textMove }

/// Nhận pointer thô qua [Listener], phân nhánh theo thiết bị và công cụ.
///
/// - mouse: nút trái dùng công cụ hiện tại; chuột giữa hoặc Space+kéo → pan.
/// - stylus: theo công cụ hiện tại, đọc lực nhấn.
/// - invertedStylus (đầu tẩy của bút): luôn là tẩy.
/// - touch: dùng công cụ khi chưa thấy bút; khi đã thấy bút thì ngón tay chỉ
///   kéo bảng (palm rejection).
/// - Cuộn chuột: Ctrl → zoom quanh con trỏ; thường → pan dọc; Shift → pan ngang.
class InputRouter extends StatefulWidget {
  const InputRouter({super.key, required this.controller, required this.child});

  final DrawingController controller;
  final Widget child;

  @override
  State<InputRouter> createState() => _InputRouterState();
}

class _InputRouterState extends State<InputRouter> {
  /// Kéo quá ngưỡng này (px màn hình) trên chữ thì thành "di chuyển chữ".
  static const double _dragSlop = 4;

  int? _pointer;
  _Action? _action;
  bool _stylusSeen = false;
  Offset _downScreen = Offset.zero;
  int? _pressedText;
  double _lastPanZoomScale = 1;

  DrawingController get _c => widget.controller;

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

  void _onDown(PointerDownEvent e) {
    if (_pointer != null) return; // chỉ theo dõi 1 con trỏ tại một thời điểm
    if (_c.isEditingText) {
      _c.commitTextEdit(); // bấm ra ngoài ô chữ = xác nhận
      return;
    }
    final action = _resolve(e);
    if (action == null) return;
    _pointer = e.pointer;
    _action = action;
    _downScreen = e.localPosition;
    switch (action) {
      case _Action.draw:
        _c.beginStroke(_toPoint(e), pressureSensitive: _hasPressure(e));
      case _Action.erase:
        _c.beginErase(_world(e));
      case _Action.shape:
        final kind = _c.tool.shapeKind;
        if (kind != null) _c.beginShape(kind, _world(e));
      case _Action.pan:
        _c.panning = true;
      case _Action.textPress:
        _pressedText = _c.textIndexAt(_world(e));
      case _Action.textMove:
        break;
    }
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    switch (_action) {
      case _Action.draw:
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
            (e.localPosition - _downScreen).distance > _dragSlop) {
          _action = _Action.textMove;
          _c.beginMoveText(index, _c.camera.toWorld(_downScreen));
          _c.moveTextTo(_world(e));
        }
      case _Action.textMove:
        _c.moveTextTo(_world(e));
      case null:
        break;
    }
  }

  void _onUp(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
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
        _c.startTextEdit(index: _pressedText, at: _world(e));
      case _Action.textMove:
        _c.endMoveText();
      case null:
        break;
    }
    _reset();
  }

  void _onCancel(PointerCancelEvent e) {
    if (e.pointer != _pointer) return;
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
        onPointerSignal: _onSignal,
        onPointerPanZoomStart: _onPanZoomStart,
        onPointerPanZoomUpdate: _onPanZoomUpdate,
        child: widget.child,
      ),
    );
  }
}
