import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'drawing_controller.dart';

/// Cuộn canvas có hoạt ảnh:
///
/// - Bánh xe chuột (không giữ Ctrl): cộng dồn đích cuộn rồi trượt mượt tới đó
///   ([wheelDuration], easeOutCubic) thay vì nhảy nấc ~100px. Lăn liên tục →
///   đích tiếp tục cộng dồn, hoạt ảnh nối tiếp không giật. Shift → cuộn ngang.
/// - Ctrl + bánh xe: KHÔNG xử lý ở đây — [InputRouter] zoom; hoạt ảnh đang
///   chạy bị dừng để không giành camera với zoom.
/// - Nhảy trang ([PageJump]: thêm trang, bấm số trang, PageUp/PageDown).
///
/// Bấm chuột / bút / chạm (bắt đầu vẽ, kéo) → dừng hoạt ảnh ngay, để tọa độ
/// nét vẽ không bị trôi theo camera.
///
/// Trang đang chọn đi theo khung nhìn khi cuộn bánh xe; controller chỉ báo
/// thay đổi khi chỉ số trang thực sự đổi (xem [DrawingController.followView]).
class PageScroller extends StatefulWidget {
  const PageScroller(
      {super.key, required this.controller, required this.child});

  static const Duration wheelDuration = Duration(milliseconds: 150);
  static const Duration jumpDuration = Duration(milliseconds: 360);

  final DrawingController controller;
  final Widget child;

  @override
  State<PageScroller> createState() => _PageScrollerState();
}

class _PageScrollerState extends State<PageScroller>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this)
    ..addListener(_onTick);
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  double _scale = 1;

  /// Hoạt ảnh hiện tại do bánh xe (true) hay nhảy trang (false).
  bool _wheel = false;

  DrawingController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.pageJump.addListener(_onJump);
  }

  @override
  void didUpdateWidget(PageScroller oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.pageJump.removeListener(_onJump);
      widget.controller.pageJump.addListener(_onJump);
    }
  }

  @override
  void dispose() {
    _c.pageJump.removeListener(_onJump);
    _anim.dispose();
    super.dispose();
  }

  void _onJump() {
    final jump = _c.pageJump.value;
    if (jump == null) return;
    final cam = _c.camera;
    if (cam.viewport.isEmpty) {
      cam.scrollToPage(jump.page);
      return;
    }
    _animateTo(Offset(cam.offset.dx, cam.pageTopOffset(jump.page)),
        PageScroller.jumpDuration,
        wheel: false);
  }

  void _animateTo(Offset target, Duration duration, {required bool wheel}) {
    final cam = _c.camera;
    _from = cam.offset;
    _to = cam.clampedOffset(target);
    _scale = cam.scale;
    _wheel = wheel;
    if (_from == _to) {
      _anim.stop();
      return;
    }
    _anim
      ..duration = duration
      ..forward(from: 0);
  }

  void _onTick() {
    final cam = _c.camera;
    // Mức zoom đổi giữa chừng (Ctrl+= …) → đích cũ không còn đúng, dừng.
    if (cam.scale != _scale) {
      _anim.stop();
      return;
    }
    final t = Curves.easeOutCubic.transform(_anim.value);
    cam.scrollTo(Offset.lerp(_from, _to, t)!);
    if (_wheel) _c.followView();
  }

  void _stop() {
    if (_anim.isAnimating) _anim.stop();
  }

  void _onSignal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed) {
      _stop(); // zoom do InputRouter xử lý
      return;
    }
    var d = e.scrollDelta;
    if (keyboard.isShiftPressed && d.dx == 0) d = Offset(d.dy, 0);
    if (d == Offset.zero) return;
    // Đang trượt theo bánh xe → cộng dồn vào đích cũ (lăn nhanh vẫn đủ quãng).
    final base = _anim.isAnimating && _wheel ? _to : _c.camera.offset;
    _animateTo(base - d, PageScroller.wheelDuration, wheel: true);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerSignal: _onSignal,
      onPointerDown: (_) => _stop(),
      onPointerPanZoomStart: (_) => _stop(),
      child: widget.child,
    );
  }
}
