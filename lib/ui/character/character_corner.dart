// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../character/character_spec.dart';
import '../../character/corner_character.dart';
import '../../storage/file_actions.dart';
import '../app_settings.dart';
import '../classic/retro_box.dart';
import '../theme/noteti_theme.dart';
import 'character_panel.dart';

/// Nhân vật trang trí ở góc vùng bảng (ngoài trang vở — không vào file
/// xuất PNG). Rê chuột hiện nút: đổi góc, thu gọn, sửa, ẩn. Kéo nhân vật
/// thả vào trang → chèn một bản lên trang.
class CharacterCorner extends StatefulWidget {
  const CharacterCorner(
      {super.key,
      required this.settings,
      required this.files,
      required this.boardWidth});

  final AppSettings settings;
  final FileActions files;
  final double boardWidth;

  /// Cỡ nhân vật ở góc (đầy đủ / thu gọn).
  static const Size size = Size(104, 119.6);
  static const double collapsedSize = 40;

  /// Cách mép (chừa thanh công cụ nổi / thanh trang).
  static const EdgeInsets margin = EdgeInsets.fromLTRB(14, 64, 14, 60);

  /// Cách mép phải: né sang trái bảng Nhân vật khi bảng đang mở (đủ chỗ).
  static double rightInset(FileActions files, double boardWidth) {
    const shift = CharacterPanel.width + 10;
    final room = boardWidth - margin.horizontal - shift - 2 * size.width;
    return margin.right +
        (files.characterStudio.isOpen && room > 0 ? shift : 0);
  }

  @override
  State<CharacterCorner> createState() => _CharacterCornerState();
}

class _CharacterCornerState extends State<CharacterCorner> {
  bool _hover = false;

  AppSettings get _s => widget.settings;

  void _update(CornerCharacter Function(CornerCharacter c) f) {
    final c = _s.corner;
    if (c != null) _s.corner = f(c);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_s, widget.files.characterStudio]),
      builder: (context, _) {
        final corner = _s.corner;
        if (corner == null || !corner.visible) return const SizedBox.shrink();
        final pos = corner.position;
        const m = CharacterCorner.margin;
        final t = NotetiThemeData.of(context);
        final body =
            corner.collapsed ? _collapsed(t, corner) : _full(t, corner);
        return Positioned(
          left: pos.isLeft ? m.left : null,
          right: pos.isLeft
              ? null
              : CharacterCorner.rightInset(widget.files, widget.boardWidth),
          top: pos.isTop ? m.top : null,
          bottom: pos.isTop ? null : m.bottom,
          child: body,
        );
      },
    );
  }

  Widget _collapsed(NotetiThemeData t, CornerCharacter corner) {
    const d = CharacterCorner.collapsedSize;
    return Tooltip(
      message: 'Mở nhân vật góc',
      child: GestureDetector(
        onTap: () => _update((c) => c.copyWith(collapsed: false)),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            width: d,
            height: d,
            decoration: BoxDecoration(
              color: t.popupColor,
              shape: BoxShape.circle,
              border: Border.all(color: t.border, width: t.borderWidth),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 6,
                    offset: Offset(0, 2)),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            // Chỉ lấy phần đầu: phóng to rồi cắt.
            child: OverflowBox(
              maxWidth: d * 1.6,
              maxHeight: d * 1.84,
              alignment: const Alignment(0, 0.9),
              child:
                  CharacterView(corner.spec, width: d * 1.6, height: d * 1.84),
            ),
          ),
        ),
      ),
    );
  }

  Widget _full(NotetiThemeData t, CornerCharacter corner) {
    final pos = corner.position;
    const size = CharacterCorner.size;
    // Quay mặt vào trong bảng.
    final spec = corner.spec.copyWith(flip: !pos.isLeft);
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _small('Đổi góc', Icons.open_with, () {
          const all = CornerPosition.values;
          _update((c) =>
              c.copyWith(position: all[(c.position.index + 1) % all.length]));
        }),
        _small('Sửa nhân vật', Icons.edit_outlined, () {
          widget.files.characterStudio
            ..draft = corner.spec
            ..openNew();
        }),
        _small('Thu gọn', Icons.unfold_less,
            () => _update((c) => c.copyWith(collapsed: true))),
        _small('Ẩn nhân vật góc', Icons.visibility_off_outlined,
            () => _update((c) => c.copyWith(visible: false))),
      ],
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            pos.isLeft ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          if (!pos.isTop) _fade(buttons),
          Tooltip(
            message: 'Kéo thả vào trang để chèn · thả vào góc khác để dời',
            waitDuration: const Duration(milliseconds: 800),
            child: CharacterDraggable(
              spec: corner.spec,
              child:
                  CharacterView(spec, width: size.width, height: size.height),
            ),
          ),
          if (pos.isTop) _fade(buttons),
        ],
      ),
    );
  }

  Widget _fade(Widget child) => AnimatedOpacity(
        opacity: _hover ? 1 : 0,
        duration: const Duration(milliseconds: 120),
        child: IgnorePointer(ignoring: !_hover, child: child),
      );

  Widget _small(String tooltip, IconData icon, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.all(1),
        child: RetroButton(
          width: 24,
          height: 22,
          tooltip: tooltip,
          onPressed: onTap,
          child: Icon(icon, size: 14),
        ),
      );
}

/// 4 ô thả ở góc bảng, chỉ hiện khi đang kéo một nhân vật: thả vào → nhân
/// vật trang trí góc đó.
class CharacterCornerTargets extends StatelessWidget {
  const CharacterCornerTargets(
      {super.key,
      required this.settings,
      required this.files,
      required this.boardWidth});

  final AppSettings settings;
  final FileActions files;
  final double boardWidth;

  static const Color _berry = Color(0xFFF07F96);

  void _drop(CharacterSpec spec, CornerPosition pos) {
    settings.corner =
        CornerCharacter(spec: spec.copyWith(flip: false), position: pos);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(
          [CharacterDraggable.dragging, files.characterStudio]),
      builder: (context, _) {
        if (!CharacterDraggable.dragging.value) return const SizedBox.shrink();
        const m = CharacterCorner.margin;
        return Padding(
          padding: EdgeInsets.fromLTRB(m.left, m.top,
              CharacterCorner.rightInset(files, boardWidth), m.bottom),
          child: Stack(
            children: [
              for (final pos in CornerPosition.values)
                Align(
                  alignment: Alignment(pos.isLeft ? -1 : 1, pos.isTop ? -1 : 1),
                  child: DragTarget<CharacterSpec>(
                    onAcceptWithDetails: (d) => _drop(d.data, pos),
                    builder: (context, hover, _) => Container(
                      key: ValueKey(pos),
                      width: 84,
                      height: 84,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _berry.withValues(
                            alpha: hover.isEmpty ? 0.12 : 0.35),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: _berry, width: hover.isEmpty ? 1.5 : 3),
                      ),
                      child: const Text('Góc bảng',
                          style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFB8505A))),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
