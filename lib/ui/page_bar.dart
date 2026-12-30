// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../canvas/drawing_controller.dart';
import '../storage/file_actions.dart';
import 'classic/retro_box.dart';
import 'theme/noteti_theme.dart';

/// Thanh quản lý trang nằm ngang:
/// `Trang [1] [2] [3] … [+]  [🗑]  [▦ Tổng quan]`.
///
/// - Bấm số → chọn trang đó và cuộn canvas tới (đang ở Tổng quan → đóng
///   Tổng quan, hiện thẳng trang đó).
/// - [+] → thêm trang mới sau trang cuối và chuyển sang nó.
/// - 🗑 → xóa trang đang chọn; chỉ bật khi có ≥ 2 trang, trang có nét thì
///   hỏi xác nhận trước ([FileActions.deletePage]).
/// - Tổng quan → bật/tắt lưới thu nhỏ mọi trang
///   ([DrawingController.overview]).
///
/// Danh sách số trang cuộn ngang khi dài hơn [maxListWidth], và tự cuộn để
/// trang đang chọn luôn nhìn thấy.
class PageBar extends StatefulWidget {
  const PageBar({super.key, required this.files, this.maxListWidth = 360});

  final FileActions files;
  final double maxListWidth;

  @override
  State<PageBar> createState() => _PageBarState();
}

class _PageBarState extends State<PageBar> {
  static const double _height = 22;

  final GlobalKey _activeKey = GlobalKey(debugLabel: 'active-page');
  int _shownActive = -1;
  int _shownCount = -1;

  DrawingController get _c => widget.files.controller;

  /// Trang đang chọn / số trang đổi → cuộn danh sách cho thấy nút đang chọn.
  void _revealActive(int active, int count) {
    if (active == _shownActive && count == _shownCount) return;
    _shownActive = active;
    _shownCount = count;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _activeKey.currentContext;
      if (!mounted || ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.5,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final count = _c.pageCount;
        final active = _c.activePageIndex;
        _revealActive(active, count);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Trang',
                style: TextStyle(color: t.mutedText, fontSize: 11.5)),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.maxListWidth),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < count; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 3),
                        child: RetroButton(
                          key: i == active ? _activeKey : null,
                          // Rộng theo số chữ số để [10], [100] không chật.
                          width: 18.0 + 8 * '${i + 1}'.length,
                          height: _height,
                          tooltip: 'Trang ${i + 1}',
                          selected: i == active,
                          onPressed: () => _c.goToPage(i),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              // Theme "mềm": độ đậm do nút quyết định.
                              fontWeight: t.soft != null
                                  ? null
                                  : i == active
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            RetroButton(
              width: 26,
              height: _height,
              tooltip: 'Thêm trang',
              onPressed: _c.addPage,
              child: const Icon(Icons.add_rounded, size: 16),
            ),
            const SizedBox(width: 8),
            RetroButton(
              width: 26,
              height: _height,
              tooltip: count >= 2
                  ? 'Xóa trang ${active + 1}'
                  : 'Cần ít nhất 2 trang để xóa',
              onPressed: count >= 2 ? widget.files.deleteActivePage : null,
              child: const Icon(Icons.delete_outline_rounded, size: 16),
            ),
            const SizedBox(width: 8),
            RetroButton(
              height: _height,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              tooltip: _c.overview
                  ? 'Đóng Tổng quan, quay lại viết (Esc)'
                  : 'Tổng quan: xem lưới mọi trang',
              selected: _c.overview,
              onPressed: () => _c.overview = !_c.overview,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.grid_view_rounded, size: 15),
                  SizedBox(width: 4),
                  Text('Tổng quan'),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
