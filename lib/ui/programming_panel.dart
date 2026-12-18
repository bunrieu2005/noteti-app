// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../canvas/drawing_controller.dart';
import '../storage/file_actions.dart';
import 'classic/retro_box.dart';
import 'sim_picker.dart';
import 'theme/noteti_theme.dart';

/// Một mục trong bảng Khối lập trình. [action] null = chưa làm ("Sắp có").
class _Item {
  const _Item(this.icon, this.title, this.subtitle, {this.shortcut});

  final IconData icon;
  final String title;
  final String subtitle;
  final String? shortcut;
}

/// Mở bảng "Khối lập trình" nổi cạnh nút [anchorContext]:
///
/// - **Code**: khối code C / C++ / Python.
/// - **Mô phỏng cấu trúc dữ liệu**: mảng 1 chiều, bảng 2 chiều / QHĐ, ngăn
///   xếp / hàng đợi, danh sách liên kết, cây nhị phân, đồ thị.
/// - **Sắp có**: các khối chưa làm, hiện sẵn để thấy lộ trình.
///
/// Chọn một mục → đóng bảng rồi mới chạy lệnh (hộp thoại Mô phỏng mở sau).
/// Esc hoặc bấm ra ngoài → đóng.
Future<void> openProgrammingPanel(
  BuildContext anchorContext, {
  required DrawingController controller,
  required FileActions files,
}) async {
  final box = anchorContext.findRenderObject() as RenderBox?;
  if (box == null || !box.hasSize) return;
  final anchor = box.localToGlobal(Offset.zero) & box.size;

  final action = await showGeneralDialog<VoidCallback>(
    context: anchorContext,
    barrierDismissible: true,
    barrierLabel: 'Đóng Khối lập trình',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 120),
    pageBuilder: (context, _, __) => _PanelLayout(
      anchor: anchor,
      child: _ProgrammingPanel(
        codeSelected: controller.tool == DrawingTool.code,
        onCode: () => controller.tool = DrawingTool.code,
        onSim: (kind) => () => openSimPicker(anchorContext, files, kind: kind),
      ),
    ),
    transitionBuilder: (context, animation, _, child) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.97, end: 1).animate(animation),
        alignment: Alignment.topLeft,
        child: child,
      ),
    ),
  );
  if (anchorContext.mounted) action?.call();
}

/// Đặt bảng cạnh phải nút (cột công cụ bên trái) hoặc ngay dưới nút (thanh
/// nổi ở trên), luôn nằm gọn trong màn hình — nút ở thấp thì bảng tự đẩy lên.
class _PanelLayout extends StatelessWidget {
  const _PanelLayout({required this.anchor, required this.child});

  final Rect anchor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomSingleChildLayout(
      delegate: _PanelPosition(anchor),
      child: child,
    );
  }
}

class _PanelPosition extends SingleChildLayoutDelegate {
  _PanelPosition(this.anchor);

  static const double _gap = 8;

  final Rect anchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.min(_ProgrammingPanel.width,
            math.max(0, constraints.maxWidth - 2 * _gap)),
        maxHeight: math.max(0, constraints.maxHeight - 2 * _gap),
      );

  @override
  Offset getPositionForChild(Size size, Size child) {
    double fit(double v, double extent, double total) =>
        v.clamp(_gap, math.max(_gap, total - extent - _gap)).toDouble();
    final toRight = anchor.center.dx < size.width / 3 &&
        anchor.right + _gap + child.width <= size.width;
    if (toRight) {
      return Offset(
          anchor.right + _gap, fit(anchor.top, child.height, size.height));
    }
    return Offset(
      fit(anchor.center.dx - child.width / 2, child.width, size.width),
      fit(anchor.bottom + _gap, child.height, size.height),
    );
  }

  @override
  bool shouldRelayout(_PanelPosition oldDelegate) =>
      oldDelegate.anchor != anchor;
}

class _ProgrammingPanel extends StatelessWidget {
  const _ProgrammingPanel({
    required this.codeSelected,
    required this.onCode,
    required this.onSim,
  });

  static const double width = 400;
  static const double _pad = 10;
  static const double _gap = 6;
  static const double _tileHeight = 54;

  final bool codeSelected;
  final VoidCallback onCode;

  /// Lệnh mở hộp thoại Mô phỏng ở sẵn loại [kind].
  final VoidCallback Function(SimKind kind) onSim;

  static const _code = _Item(
      Icons.code, 'Khối code', 'C · C++ · Python, tô màu cú pháp',
      shortcut: 'K');
  static const _array = _Item(
      Icons.data_array, 'Mảng 1 chiều', 'Con trỏ i, j, mid · tô màu ô',
      shortcut: 'D');
  static const _matrix = _Item(
      Icons.grid_on, 'Bảng 2 chiều / QHĐ', 'R × C · ô cơ sở, đường đi, BFS');
  static const _stack =
      _Item(Icons.layers_outlined, 'Ngăn xếp / Hàng đợi', 'push · pop · front');
  static const _list =
      _Item(Icons.link, 'Danh sách liên kết', 'Nút + con trỏ next');
  static const _tree = _Item(
      Icons.account_tree_outlined, 'Cây nhị phân', 'Duyệt trước / giữa / sau');
  static const _graph =
      _Item(Icons.hub_outlined, 'Đồ thị', 'BFS · DFS · đường đi ngắn nhất');

  /// Các khối chưa làm — hiện mờ để thấy lộ trình.
  static const List<_Item> _soon = <_Item>[
    _Item(Icons.sort, 'Sắp xếp từng bước', 'Nổi bọt, chọn, chèn, nhanh'),
    _Item(Icons.schema_outlined, 'Lưu đồ thuật toán',
        'Bắt đầu · xử lý · rẽ nhánh'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    const tileWidth = (width - 2 * _pad - _gap) / 2;

    Widget tile(_Item item, VoidCallback? onTap, {bool selected = false}) {
      final soon = onTap == null;
      final shortcut = item.shortcut;
      return RetroButton(
        width: tileWidth,
        height: _tileHeight,
        selected: selected,
        tooltip: soon
            ? '${item.title} — sắp có'
            : shortcut == null
                ? item.title
                : '${item.title} ($shortcut)',
        // Đóng bảng, trả lệnh về cho [openProgrammingPanel] chạy sau.
        onPressed: soon ? null : () => Navigator.of(context).pop(onTap),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            Icon(item.icon, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    soon ? 'Sắp có' : item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: t.mutedText,
                      fontStyle: soon ? FontStyle.italic : FontStyle.normal,
                    ),
                  ),
                ],
              ),
            ),
            if (shortcut != null) _KeyCap(theme: t, label: shortcut),
          ],
        ),
      );
    }

    Widget grid(List<Widget> tiles) => Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: tiles,
        );

    final retro = t.radius == 0;
    return DecoratedBox(
      // Retro: bóng cứng lệch; theme bo góc: bóng mềm.
      decoration: BoxDecoration(
        borderRadius: t.borderRadius,
        boxShadow: [
          retro
              ? BoxShadow(
                  color: t.border.withValues(alpha: 0.35),
                  offset: const Offset(4, 4),
                )
              : const BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
        ],
      ),
      child: Material(
        color: t.frame,
        shape: RoundedRectangleBorder(
            side: t.borderSide, borderRadius: t.borderRadius),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(theme: t),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(_pad, 4, _pad, _pad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SectionTitle(theme: t, text: 'Code'),
                    grid([tile(_code, onCode, selected: codeSelected)]),
                    _SectionTitle(theme: t, text: 'Mô phỏng cấu trúc dữ liệu'),
                    grid([
                      tile(_array, onSim(SimKind.array)),
                      tile(_matrix, onSim(SimKind.matrix)),
                      tile(_stack, onSim(SimKind.stack)),
                      tile(_list, onSim(SimKind.list)),
                      tile(_tree, onSim(SimKind.tree)),
                      tile(_graph, onSim(SimKind.graph)),
                    ]),
                    _SectionTitle(theme: t, text: 'Sắp có'),
                    grid([for (final item in _soon) tile(item, null)]),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.theme});

  final NotetiThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: theme.button,
        border: Border(bottom: theme.borderSide),
      ),
      child: Row(
        children: [
          Icon(Icons.terminal, size: 16, color: theme.text),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Khối lập trình',
              style: TextStyle(
                color: theme.text,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          RetroButton(
            width: 22,
            height: 20,
            tooltip: 'Đóng (Esc)',
            onPressed: () => Navigator.of(context).pop(),
            child: const Icon(Icons.close, size: 14),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.theme, required this.text});

  final NotetiThemeData theme;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 5),
      child: Row(
        children: [
          Text(
            text,
            style: TextStyle(
              color: theme.mutedText,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 1,
              color: theme.border.withValues(alpha: 0.3),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ô phím tắt nhỏ ở mép phải mục.
class _KeyCap extends StatelessWidget {
  const _KeyCap({required this.theme, required this.label});

  final NotetiThemeData theme;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: theme.frame,
        borderRadius: BorderRadius.circular(math.min(theme.radius, 3)),
        border: Border.all(
          color: theme.border.withValues(alpha: 0.6),
          width: math.min(theme.borderWidth, 1),
        ),
      ),
      child: Text(label, style: TextStyle(fontSize: 10, color: theme.text)),
    );
  }
}
