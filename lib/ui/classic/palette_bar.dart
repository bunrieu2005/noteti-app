// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../canvas/drawing_controller.dart';
import '../../storage/file_actions.dart';
import '../page_bar.dart';
import '../selection_toolbar.dart';
import '../theme/noteti_theme.dart';
import 'retro_box.dart';

/// Thanh dưới: màu đang chọn · độ dày nét · lưới bảng màu 2 hàng │ thanh
/// quản lý trang ([PageBar]).
class PaletteBar extends StatelessWidget {
  const PaletteBar({super.key, required this.controller, required this.files});

  static const double cell = 22;
  static const double gap = 3;

  /// Các mức độ dày nhanh (cũng là cỡ chữ cho chữ mới).
  static const List<double> widths = <double>[1, 2, 3, 5, 8, 12];

  /// Bề rộng phần không cuộn của thanh trang (nhãn, [+], xóa, Tổng quan)
  /// + vạch ngăn.
  static const double _pageControlsWidth = 245;

  final DrawingController controller;
  final FileActions files;

  /// Bề rộng tự nhiên của phần bảng màu (khớp bố cục trong [build]).
  static double _paletteWidth(int swatchCount) {
    const current = cell * 2 + gap;
    const widthGrid = 3 * (30 + gap);
    final swatchGrid = (swatchCount / 2).ceil() * (cell + gap);
    return current + 8 + widthGrid + 12 + swatchGrid;
  }

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    return RetroBar(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Số trang dùng phần còn lại; màn hẹp thì bảng màu cuộn ngang.
          final listMax = math.max(
            96.0,
            constraints.maxWidth -
                _paletteWidth(t.swatches.length) -
                _pageControlsWidth,
          );
          return Row(
            children: [
              Flexible(child: _palette(t)),
              Container(
                width: 1,
                height: cell * 2 + gap,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: t.border,
              ),
              PageBar(files: files, maxListWidth: listMax),
            ],
          );
        },
      ),
    );
  }

  Widget _palette(NotetiThemeData t) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CurrentColor(color: t.board.ink(controller.color)),
            const SizedBox(width: 8),
            _grid(
              columns: 3,
              children: [
                for (final w in widths)
                  _WidthCell(
                    width: w,
                    selected: (controller.width - w).abs() < 0.5,
                    onTap: () => controller.width = w,
                  ),
              ],
            ),
            const SizedBox(width: 12),
            _grid(
              columns: (t.swatches.length / 2).ceil(),
              children: [
                for (final argb in t.swatches)
                  _Swatch(
                    color: t.board.ink(argb),
                    selected: controller.color == argb,
                    onTap: () => controller.color = argb,
                  ),
              ],
            ),
            // Công cụ Chữ: chọn kiểu chữ cho chữ mới / chữ đang gõ.
            if (controller.tool == DrawingTool.text ||
                (controller.isEditingText && !controller.isEditingCode)) ...[
              const SizedBox(width: 12),
              TextFontButtons(controller: controller),
            ],
          ],
        ),
      ),
    );
  }

  /// Xếp [children] thành 2 hàng, mỗi hàng [columns] ô.
  static Widget _grid({required int columns, required List<Widget> children}) {
    Widget row(Iterable<Widget> cells) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in cells)
              Padding(padding: const EdgeInsets.only(right: gap), child: c),
          ],
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row(children.take(columns)),
        const SizedBox(height: gap),
        row(children.skip(columns)),
      ],
    );
  }
}

/// Ô lớn hiển thị màu đang chọn (cao bằng 2 hàng bảng màu).
class _CurrentColor extends StatelessWidget {
  const _CurrentColor({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    const size = PaletteBar.cell * 2 + PaletteBar.gap;
    return Tooltip(
      message: 'Màu đang chọn',
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: t.button,
          borderRadius: t.borderRadius,
          border: Border.fromBorderSide(t.borderSide),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(math.max(0, t.radius - 2)),
          ),
        ),
      ),
    );
  }
}

class _WidthCell extends StatelessWidget {
  const _WidthCell({
    required this.width,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    return RetroButton(
      width: 30,
      height: PaletteBar.cell,
      tooltip: 'Độ dày ${width.round()}',
      selected: selected,
      onPressed: onTap,
      // Vạch mẫu: dày đúng tỷ lệ, tối đa vừa ô.
      child: Container(
        width: 18,
        height: width.clamp(1, 12).toDouble(),
        decoration: BoxDecoration(
          color: selected ? t.onAccent : t.text,
          borderRadius: BorderRadius.circular(width / 2),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    final hex = color.toARGB32().toRadixString(16).substring(2).toUpperCase();
    return Tooltip(
      message: '#$hex',
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: AnimatedContainer(
              duration: kChromeFade,
              curve: kChromeCurve,
              width: PaletteBar.cell,
              height: PaletteBar.cell,
              decoration: BoxDecoration(
                color: color,
                borderRadius: t.borderRadius,
                border: Border.all(
                  color: selected ? t.activeBorder : t.border,
                  width: selected ? 2 : t.borderWidth,
                ),
              ),
              // Đang chọn: thêm vòng sáng bên trong để nổi trên mọi màu.
              child: selected
                  ? DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(math.max(0, t.radius - 2)),
                        border: Border.all(color: t.button, width: 2),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
