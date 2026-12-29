import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';

import 'page_layout.dart';

/// Camera của cuốn vở: screen = document × [scale] + [offset].
///
/// - Mặc định co trang **vừa chiều rộng** vùng canvas ([fitScale]); đổi kích
///   thước cửa sổ thì tự co theo, giữ nguyên mức zoom tương đối.
/// - Ctrl + cuộn vẫn zoom được trong [minZoom]..[maxZoom] × [fitScale].
/// - Cuộn bị giới hạn trong dải trang (+ lề [margin]).
class Camera extends ChangeNotifier {
  /// Giới hạn tuyệt đối khi chưa biết kích thước vùng canvas.
  static const double minScale = 0.1;
  static const double maxScale = 8;

  /// Giới hạn zoom so với mức "vừa trang".
  static const double minZoom = 0.25;
  static const double maxZoom = 4;

  /// Lề mỏng quanh trang (pixel màn hình) — trang gần như sát khung.
  static const double margin = 10;

  Offset _offset = Offset.zero;
  double _scale = 1;
  Size _viewport = Size.zero;
  PageStack _pages = PageStack.uniform(1);
  bool _fitted = false;
  int? _pendingPage;
  bool _notifyScheduled = false;
  bool _disposed = false;

  /// Vị trí trên màn hình của gốc tọa độ tài liệu.
  Offset get offset => _offset;
  double get scale => _scale;

  /// Kích thước vùng canvas (tọa độ cục bộ của canvas).
  Size get viewport => _viewport;

  /// Tâm vùng canvas — tâm zoom cho phím tắt và nút −/+.
  Offset get viewportCenter => _viewport.center(Offset.zero);

  /// Tỉ lệ để trang vừa sát chiều rộng vùng canvas (chỉ trừ lề mỏng).
  double get fitScale => _viewport.width <= 0
      ? 1
      : math.max(0.02, (_viewport.width - 2 * margin) / PageLayout.pageWidth);

  /// Mức zoom hiển thị: 100% = vừa trang.
  int get zoomPercent => (_scale / fitScale * 100).round();

  /// [zoomPercent] dạng lắng nghe được — chỉ báo khi % thực sự đổi, nên ô
  /// zoom không dựng lại theo từng pixel cuộn.
  ValueListenable<int> get zoom => _zoom;
  final ValueNotifier<int> _zoom = ValueNotifier<int>(100);

  @override
  void notifyListeners() {
    _zoom.value = zoomPercent;
    super.notifyListeners();
  }

  double get _minScale => _viewport.isEmpty ? minScale : fitScale * minZoom;
  double get _maxScale => _viewport.isEmpty ? maxScale : fitScale * maxZoom;

  Offset toWorld(Offset screen) => (screen - _offset) / _scale;
  Offset toScreen(Offset world) => world * _scale + _offset;

  Rect toScreenRect(Rect world) =>
      Rect.fromPoints(toScreen(world.topLeft), toScreen(world.bottomRight));

  /// Vùng tài liệu đang nhìn thấy trong khung [size].
  Rect visibleWorld(Size size) => Rect.fromPoints(
      toWorld(Offset.zero), toWorld(size.bottomRight(Offset.zero)));

  /// Số trang hiện có (mọi trang cao chuẩn) — để giới hạn cuộn.
  set pageCount(int value) {
    if (value == _pages.count) return;
    pages = PageStack.uniform(value);
  }

  /// Dải trang (chiều cao từng trang) — để giới hạn cuộn / cuộn tới trang.
  PageStack get pages => _pages;

  set pages(PageStack value) {
    if (identical(value, _pages)) return;
    _pages = value;
    _clampAndNotify();
  }

  /// Gọi mỗi lần layout. Không notify ngay (đang trong layout) mà dời sang
  /// sau frame.
  void setViewport(Size size) {
    if (size == _viewport) return;
    final old = _viewport;
    final relative = _scale / fitScale;
    final topY = old.isEmpty ? 0.0 : toWorld(Offset.zero).dy;
    _viewport = size;
    if (size.isEmpty) return;

    if (!_fitted) {
      _fitted = true;
      _scale = fitScale;
      _offset = const Offset(0, margin);
      final page = _pendingPage;
      _pendingPage = null;
      if (page != null) _scrollTo(page);
    } else {
      // Giữ mức zoom tương đối và dòng đang ở mép trên.
      _scale = (relative * fitScale).clamp(_minScale, _maxScale);
      _offset = Offset(_offset.dx, -topY * _scale);
    }
    _clamp();
    _scheduleNotify();
  }

  void panBy(Offset screenDelta) {
    if (screenDelta == Offset.zero) return;
    _offset += screenDelta;
    _clampAndNotify();
  }

  /// Zoom quanh [focal] (tọa độ màn hình) — điểm dưới con trỏ đứng yên.
  void zoomAt(Offset focal, double factor) => _setScale(_scale * factor, focal);

  /// Về mức "vừa trang", giữ nguyên điểm tại [focal].
  void resetZoom(Offset focal) => _setScale(fitScale, focal);

  /// Đặt thẳng vị trí & tỉ lệ.
  void setView(Offset offset, double scale) {
    _offset = offset;
    _scale = scale.clamp(_minScale, _maxScale);
    _clampAndNotify(force: true);
  }

  /// Vừa trang và cuộn để trang [index] nằm ở trên cùng. Chưa có kích thước
  /// vùng canvas → làm khi có.
  void showPage(int index) {
    if (_viewport.isEmpty) {
      _pendingPage = index;
      return;
    }
    _scale = fitScale;
    _scrollTo(index);
    _clampAndNotify(force: true);
  }

  /// Cuộn (giữ mức zoom) để trang [index] nằm ở trên cùng.
  void scrollToPage(int index) {
    if (_viewport.isEmpty) {
      _pendingPage = index;
      return;
    }
    _scrollTo(index);
    _clampAndNotify(force: true);
  }

  /// Vị trí cuộn ([offset].dy) đưa trang [index] lên trên cùng (đã giới hạn).
  double pageTopOffset(int index) {
    final keep = _offset;
    _scrollTo(index);
    _clamp();
    final dy = _offset.dy;
    _offset = keep;
    return dy;
  }

  /// Đặt vị trí cuộn dọc (dùng cho hoạt ảnh cuộn).
  void setScrollY(double dy) => scrollTo(Offset(_offset.dx, dy));

  /// Đặt vị trí cuộn (đã giới hạn); chỉ notify khi thực sự dịch chuyển.
  void scrollTo(Offset offset) {
    final next = clampedOffset(offset);
    if (next == _offset) return;
    _offset = next;
    notifyListeners();
  }

  /// [offset] sau khi giới hạn trong dải trang ở mức zoom hiện tại.
  Offset clampedOffset(Offset offset) {
    final keep = _offset;
    _offset = offset;
    _clamp();
    final result = _offset;
    _offset = keep;
    return result;
  }

  void _scrollTo(int index) {
    _offset = Offset(_offset.dx,
        margin - _pages.top(index.clamp(0, _pages.count - 1)) * _scale);
  }

  void _setScale(double target, Offset focal) {
    final next = target.clamp(_minScale, _maxScale);
    if (next == _scale) return;
    final world = toWorld(focal);
    _scale = next;
    _offset = focal - world * _scale;
    _clampAndNotify(force: true);
  }

  /// Giữ dải trang trong tầm nhìn: trang hẹp hơn khung → căn giữa ngang;
  /// không cuộn quá trang đầu / trang cuối.
  void _clamp() {
    if (_viewport.isEmpty) return;
    final w = PageLayout.pageWidth * _scale;
    final double dx;
    if (w + 2 * margin <= _viewport.width) {
      dx = (_viewport.width - w) / 2;
    } else {
      dx = _offset.dx.clamp(_viewport.width - w - margin, margin);
    }
    final h = _pages.contentHeight * _scale;
    final minDy = _viewport.height - h - margin;
    final dy = minDy >= margin ? margin : _offset.dy.clamp(minDy, margin);
    _offset = Offset(dx, dy);
  }

  void _clampAndNotify({bool force = false}) {
    final before = _offset;
    _clamp();
    if (force || _offset != before) notifyListeners();
  }

  void _scheduleNotify() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _notifyScheduled = false;
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _zoom.dispose();
    super.dispose();
  }
}
