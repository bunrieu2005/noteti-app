part of 'selection_toolbar.dart';

/// Thanh nổi của nhân vật trên trang:
/// [Sửa nhân vật…] | [Bong bóng] [⇄] | [Lật] [Viền sticker] | [Đưa lên góc]
/// | [Xóa].
List<Widget> _characterButtons(BuildContext context, DrawingController c,
    FileActions files, CharacterElement e, Widget delete) {
  final index = c.selectedIndex!;
  void update(CharacterElement Function(CharacterElement e) f) =>
      c.updateSelectedAlgebra((e) => f(e as CharacterElement));
  return [
    _Action(
      icon: Icons.face_retouching_natural,
      label: 'Sửa nhân vật…',
      tooltip: 'Mở bảng Nhân vật để đổi tóc, áo, biểu cảm, đạo cụ… '
          '(bấm đúp nhân vật)',
      onPressed: () => files.characterStudio.openEdit(index, e.spec),
    ),
    const _Divider(),
    _Toggle(
      label: 'Bong bóng',
      tooltip: 'Bật / tắt bong bóng thoại ngắn (bấm đúp bong bóng để sửa chữ)',
      value: e.hasBubble,
      onPressed: () {
        if (e.hasBubble) {
          update((e) => e.withBubble(null));
        } else {
          update((e) => e.withBubble(''));
          c.startAlgebraSlotEdit(index, CharacterElement.bubbleSlot);
        }
      },
    ),
    if (e.hasBubble)
      _Button(
        icon: Icons.swap_horiz,
        tooltip: 'Đổi phía bong bóng',
        onPressed: () => update((e) => e.toggleBubbleSide()),
      ),
    const _Divider(),
    _Button(
      icon: Icons.flip,
      tooltip: 'Lật ngang',
      onPressed: () =>
          update((e) => e.withSpec(e.spec.copyWith(flip: !e.spec.flip))),
    ),
    _Toggle(
      label: 'Viền sticker',
      tooltip: 'Viền trắng quanh dáng như sticker dán vở',
      value: e.spec.sticker,
      onPressed: () =>
          update((e) => e.withSpec(e.spec.copyWith(sticker: !e.spec.sticker))),
    ),
    const _Divider(),
    _Action(
      icon: Icons.picture_in_picture_alt_outlined,
      label: 'Đưa lên góc',
      tooltip: 'Đặt nhân vật này làm trang trí ở góc bảng',
      onPressed: () {
        final s = files.settings;
        final spec = e.spec.copyWith(flip: false);
        s.corner = s.corner == null
            ? CornerCharacter(spec: spec)
            : s.corner!.copyWith(spec: spec, visible: true, collapsed: false);
      },
    ),
    const _Divider(),
    delete,
  ];
}
