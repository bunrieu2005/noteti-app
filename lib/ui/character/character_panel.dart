// ignore_for_file: deprecated_member_use
import 'dart:math';

import 'package:flutter/material.dart';

import '../../canvas/character_assets.dart';
import '../../canvas/character_painter.dart';
import '../../character/character_gate.dart';
import '../../character/character_geometry.dart';
import '../../character/character_spec.dart';
import '../../character/character_studio.dart';
import '../../character/wardrobe.dart';
import '../../models/character_element.dart';
import '../../storage/file_actions.dart';
import '../classic/retro_box.dart';
import '../theme/noteti_theme.dart';
import 'character_thumb.dart';

/// Hình nhân vật vẽ vừa khung (ảnh PNG đè lên nếu là mẫu có ảnh).
class CharacterView extends StatelessWidget {
  const CharacterView(this.spec, {super.key, this.width, this.height});

  final CharacterSpec spec;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: CustomPaint(painter: _CharacterViewPainter(spec)),
      );
}

class _CharacterViewPainter extends CustomPainter {
  _CharacterViewPainter(this.spec) : super(repaint: CharacterAssets.instance);

  final CharacterSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    CharacterPainter.paint(canvas, spec, Offset.zero & size,
        image: CharacterAssets.instance.imageFor(spec));
  }

  @override
  bool shouldRepaint(_CharacterViewPainter old) => old.spec != spec;
}

/// Ô nhân vật kéo được: thả lên trang → chèn đúng chỗ thả.
class CharacterDraggable extends StatelessWidget {
  const CharacterDraggable(
      {super.key,
      required this.spec,
      required this.files,
      required this.child});

  final CharacterSpec spec;
  final FileActions files;
  final Widget child;

  /// Hình đang kéo to đúng bằng cỡ sẽ nằm trên trang ở mức zoom hiện tại.
  Widget _feedback() {
    final w = CharacterElement.defaultWidth * files.controller.camera.scale;
    final h = w * CharacterGeometry.height / CharacterGeometry.width;
    return Transform.translate(
      offset: Offset(-w / 2, -h / 2),
      child: Opacity(
        opacity: 0.85,
        child: CharacterView(spec, width: w, height: h),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Draggable<CharacterSpec>(
      data: spec,
      // Tâm hình nằm dưới con trỏ; điểm thả = vị trí con trỏ.
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Builder(builder: (_) => _feedback()),
      childWhenDragging: Opacity(opacity: 0.4, child: child),
      child: MouseRegion(cursor: SystemMouseCursors.grab, child: child),
    );
  }
}

/// Bảng "Nhân vật" — không modal, nằm cạnh phải vùng bảng: vẫn vẽ / cuộn
/// trang được khi bảng mở, kéo nhân vật thả thẳng vào trang.
///
/// Ở chế độ sửa ([CharacterStudio.editIndex]) mỗi lựa chọn áp ngay lên nhân
/// vật đang chọn trên trang (mỗi lần đổi = 1 bước Undo).
class CharacterPanel extends StatefulWidget {
  const CharacterPanel({super.key, required this.files});

  final FileActions files;

  static const double width = 340;

  @override
  State<CharacterPanel> createState() => _CharacterPanelState();
}

enum _Tab {
  face('Mặt', 40),
  hair('Tóc', 38),
  top('Áo', 34),
  bottom('Quần / váy', 66),
  shoes('Giày dép', 54),
  extra('Phụ kiện', 56);

  const _Tab(this.label, this.flex);
  final String label;

  /// Bề ngang tương đối — nhãn dài được ô rộng hơn.
  final int flex;
}

class _CharacterPanelState extends State<CharacterPanel> {
  _Tab _tab = _Tab.face;
  final Random _random = Random();

  CharacterStudio get _studio => widget.files.characterStudio;
  CharacterGate get _gate => CharacterGate.instance;

  void _set(CharacterSpec spec) {
    if (!_gate.allows(spec)) {
      _locked();
      return;
    }
    _studio.draft = spec;
    final index = _studio.editIndex;
    if (index != null && !widget.files.updateCharacter(index, spec)) {
      // Nhân vật trên trang đã bị xóa / hoàn tác → chuyển sang phối mới.
      _studio.openNew();
    }
  }

  void _locked() {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
      content: Text('Món này cần mở khóa.'),
      behavior: SnackBarBehavior.floating,
      duration: Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_studio, _gate]),
      builder: (context, _) {
        final spec = _studio.draft;
        final editing = _studio.editIndex != null;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: t.borderRadius,
            boxShadow: [
              t.soft?.popupShadow ??
                  const BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 16,
                    offset: Offset(0, 4),
                  ),
            ],
          ),
          child: Material(
            color: t.popupColor,
            shape: RoundedRectangleBorder(
                side: t.popupSide, borderRadius: t.borderRadius),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(
                  theme: t,
                  title: editing ? 'Sửa nhân vật' : 'Nhân vật',
                  onClose: _studio.close,
                ),
                _top(t, spec),
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      // Hàng tab dính trên cùng khi cuộn lưới hình.
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _TabsHeader(
                            child: ColoredBox(
                                color: t.popupColor, child: _tabs(t))),
                      ),
                      ..._tabBody(t, spec),
                      const SliverToBoxAdapter(child: SizedBox(height: 10)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Phần đầu cố định: khung xem trước lớn (kéo thả vào trang) +
  /// 2 ô Nam, Nữ + "Gợi ý set", dưới là hàng dáng của giới đang chọn.
  Widget _top(NotetiThemeData t, CharacterSpec spec) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_pad, 10, _pad, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 196,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Tooltip(
                  message: 'Kéo thả vào bất kỳ đâu trên trang',
                  child: CharacterDraggable(
                    spec: spec,
                    files: widget.files,
                    child: Container(
                      width: 186,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: t.frame,
                        borderRadius: t.borderRadius,
                        border:
                            Border.all(color: t.border.withValues(alpha: 0.35)),
                      ),
                      child: CharacterView(spec),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final g in Gender.values) ...[
                        Expanded(child: _baseCard(t, spec, g)),
                        const SizedBox(height: 6),
                      ],
                      RetroButton(
                        height: 30,
                        outlined: true,
                        tooltip: 'Phối thử ngẫu nhiên một bộ',
                        onPressed: () => _set(Wardrobe.suggest(spec, _random,
                            allows: _gate.allows)),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.casino_outlined, size: 16),
                            SizedBox(width: 5),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Gợi ý set',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _Section(theme: t, text: 'Dáng'),
          SizedBox(height: 74, child: _poses(t, spec)),
        ],
      ),
    );
  }

  /// Dáng đứng — mỗi giới một bộ riêng.
  Widget _poses(NotetiThemeData t, CharacterSpec spec) {
    final w = Wardrobe.of(spec.gender);
    final model =
        w.base.copyWith(skin: spec.skin, prop: Prop.none, sticker: false);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, pose) in w.poses.indexed) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(
            child: _ThumbCard(
              theme: t,
              name: pose.label,
              thumb: CharacterThumb(Wardrobe.withPose(model, pose)),
              selected: spec.pose == pose,
              onTap: () => _set(Wardrobe.withPose(spec, pose)),
            ),
          ),
        ],
      ],
    );
  }

  Widget _baseCard(NotetiThemeData t, CharacterSpec spec, Gender g) {
    final name = g == Gender.male ? 'Nam (Nò)' : 'Nữ (Tí)';
    final active = spec.gender == g;
    return _ThumbCard(
      theme: t,
      name: name,
      hint: active ? 'Bấm để về dáng mặc định' : null,
      label: g.label,
      thumb: CharacterThumb(Wardrobe.of(g).base.copyWith(sticker: false)),
      selected: active,
      onTap: () => _set(_studio.mixFor(g)),
    );
  }

  static Widget _box(Widget child) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: _pad),
        sliver: SliverToBoxAdapter(child: child),
      );

  static const double _pad = 10;
  static const double _gap = 6;

  /// Lưới thẻ dựng lười: chỉ dựng thẻ đang nằm trong tầm nhìn.
  static Widget _grid(int count, IndexedWidgetBuilder builder,
          {int columns = 4, double height = 70}) =>
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: _pad),
        sliver: SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: _gap,
            mainAxisSpacing: _gap,
            mainAxisExtent: height,
          ),
          itemCount: count,
          itemBuilder: builder,
        ),
      );

  Widget _tabs(NotetiThemeData t) => Padding(
        padding: const EdgeInsets.fromLTRB(_pad, 6, _pad, 4),
        child: Row(
          children: [
            for (final tab in _Tab.values) ...[
              Expanded(
                flex: tab.flex,
                child: RetroButton(
                  height: 26,
                  selected: _tab == tab,
                  onPressed: () => setState(() => _tab = tab),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child:
                        Text(tab.label, style: const TextStyle(fontSize: 12)),
                  ),
                ),
              ),
              if (tab != _Tab.values.last) const SizedBox(width: 4),
            ],
          ],
        ),
      );

  List<Widget> _tabBody(NotetiThemeData t, CharacterSpec spec) {
    final w = Wardrobe.of(spec.gender);
    // Người mẫu của thẻ hình: dáng nền của giới + tông da, màu đang chọn —
    // đổi món khác thì lệnh vẽ trong bộ đệm vẫn dùng lại được.
    final model = w.base.copyWith(
      skin: spec.skin,
      hairColor: spec.hairColor,
      prop: Prop.none,
      sticker: false,
    );

    Widget card(CharacterItem v, CharacterSpec thumb, ThumbFocus focus,
            bool selected, CharacterSpec next) =>
        _ThumbCard(
          theme: t,
          name: v.label,
          thumb: CharacterThumb(thumb, focus: focus),
          selected: selected,
          locked: !_gate.isUnlocked(v),
          onTap: () => _set(next),
        );

    List<Widget> options<T extends CharacterItem>(
            String title,
            List<T> values,
            T current,
            ThumbFocus focus,
            CharacterSpec base,
            CharacterSpec Function(CharacterSpec s, T v) apply) =>
        [
          _box(_Section(theme: t, text: title)),
          _grid(values.length, (_, i) {
            final v = values[i];
            return card(v, apply(base, v), focus, v == current, apply(spec, v));
          }),
        ];

    Widget swatches(String title, List<int> colors, int current,
            CharacterSpec Function(int c) apply,
            {List<String>? names}) =>
        _box(Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Section(theme: t, text: title),
            Wrap(
              spacing: 2,
              runSpacing: 2,
              children: [
                for (final (i, c) in colors.indexed)
                  _Swatch(
                    color: Color(c),
                    name: names?[i],
                    selected: c == current,
                    onTap: () => _set(apply(c)),
                  ),
              ],
            ),
          ],
        ));

    switch (_tab) {
      case _Tab.face:
        return [
          ...options('Biểu cảm', Expression.values, spec.expression,
              ThumbFocus.head, model, (s, v) => s.copyWith(expression: v)),
          ...options('Tông da', SkinTone.values, spec.skin, ThumbFocus.head,
              model, (s, v) => s.copyWith(skin: v)),
          if (w.hasLashes) ...[
            _box(_Section(theme: t, text: 'Mi mắt')),
            _grid(2, (_, i) {
              final on = i == 1;
              return _ThumbCard(
                theme: t,
                name: on ? 'Mi cong' : 'Không mi',
                thumb: CharacterThumb(model.copyWith(lashes: on),
                    focus: ThumbFocus.head),
                selected: spec.lashes == on,
                onTap: () => _set(spec.copyWith(lashes: on)),
              );
            }),
          ],
        ];
      case _Tab.hair:
        return [
          swatches(
              'Màu tóc',
              [for (final c in HairColor.values) c.argb],
              spec.hairColor.argb,
              (c) => spec.copyWith(
                  hairColor: HairColor.values.firstWhere((h) => h.argb == c)),
              names: [for (final c in HairColor.values) c.label]),
          ...options('Tóc trước', w.hairFronts, spec.hairFront, ThumbFocus.head,
              model, (s, v) => s.copyWith(hairFront: v)),
          if (w.hairBacks.isNotEmpty)
            ...options(
                'Tóc sau',
                w.hairBacks,
                spec.hairBack,
                ThumbFocus.hair,
                model.copyWith(hairFront: HairFront.thin),
                (s, v) => s.copyWith(hairBack: v)),
        ];
      case _Tab.top:
        return [
          swatches('Màu áo', clothColors, spec.topColor,
              (c) => spec.copyWith(topColor: c)),
          ...options(
              'Kiểu áo',
              w.tops,
              spec.top,
              ThumbFocus.top,
              model.copyWith(topColor: spec.topColor),
              // Áo dài luôn mặc thử với quần.
              (s, v) => s.copyWith(
                  top: v,
                  bottom: v == Top.aoDai ? Bottom.widePants : s.bottom)),
        ];
      case _Tab.bottom:
        return [
          swatches('Màu quần / váy', clothColors, spec.bottomColor,
              (c) => spec.copyWith(bottomColor: c)),
          ...options(
              'Kiểu quần / váy',
              w.bottoms,
              spec.bottom,
              ThumbFocus.bottom,
              model.copyWith(bottomColor: spec.bottomColor),
              (s, v) => s.copyWith(bottom: v)),
        ];
      case _Tab.shoes:
        // Quần ngắn + chân không giày để thấy trọn tất.
        final legs = model.copyWith(
          sockColor: spec.sockColor,
          bottom: Bottom.shorts,
          shoes: Shoes.barefoot,
        );
        return [
          swatches('Màu giày dép', shoeColors, spec.shoeColor,
              (c) => spec.copyWith(shoeColor: c)),
          ...options(
              'Kiểu giày dép',
              w.shoes,
              spec.shoes,
              ThumbFocus.feet,
              // Quần ngắn để thấy trọn cổ giày; mang luôn tất đang chọn để
              // xem phối có hợp không.
              model.copyWith(
                shoeColor: spec.shoeColor,
                bottom: Bottom.shorts,
                socks: spec.socks,
                sockColor: spec.sockColor,
              ),
              (s, v) => s.copyWith(shoes: v)),
          swatches('Màu tất', sockColors, spec.sockColor,
              (c) => spec.copyWith(sockColor: c)),
          _box(_Section(theme: t, text: 'Tất')),
          _grid(
              w.socks.length +
                  (w.accessories.contains(Accessory.legWarmers) ? 1 : 0),
              (_, i) {
            if (i == w.socks.length) {
              // Đeo chồng được lên tất thường → bật / tắt riêng.
              const a = Accessory.legWarmers;
              return card(a, legs.copyWith(accessories: {a}), ThumbFocus.feet,
                  spec.accessories.contains(a), spec.toggleAccessory(a));
            }
            final v = w.socks[i];
            return card(v, legs.copyWith(socks: v), ThumbFocus.feet,
                v == spec.socks, spec.copyWith(socks: v));
          }),
          if (spec.socks != Socks.none && spec.bottom.coversLegs)
            _box(Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Quần dài đang che tất — đổi sang short hoặc váy để thấy.',
                style: TextStyle(fontSize: 11, color: t.mutedText),
              ),
            )),
        ];
      case _Tab.extra:
        // Tất len nằm chung mục Tất ở tab Giày dép.
        final all = [
          for (final a in w.accessories)
            if (a != Accessory.legWarmers) a,
        ];
        return [
          swatches('Màu phụ kiện', accessoryColors, spec.accessoryColor,
              (c) => spec.copyWith(accessoryColor: c)),
          _box(_Section(theme: t, text: 'Phụ kiện (chọn nhiều)')),
          _grid(all.length, (_, i) {
            final a = all[i];
            return card(
                a,
                model.copyWith(
                  accessories: {a},
                  // Kính không đổi màu → khỏi vẽ lại thẻ khi đổi màu.
                  accessoryColor: a.isTintable ? spec.accessoryColor : null,
                ),
                a.isBodyWorn ? ThumbFocus.prop : ThumbFocus.head,
                spec.accessories.contains(a),
                spec.toggleAccessory(a));
          }),
          ...options('Đạo cụ', w.props, spec.prop, ThumbFocus.prop, model,
              Wardrobe.withProp),
          if (spec.prop == Prop.memeBoard)
            _box(Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Bấm đúp bảng meme trên trang để sửa chữ.',
                style: TextStyle(fontSize: 11, color: t.mutedText),
              ),
            )),
        ];
    }
  }
}

/// Hàng tab dính trên cùng.
class _TabsHeader extends SliverPersistentHeaderDelegate {
  const _TabsHeader({required this.child});

  final Widget child;

  @override
  double get minExtent => 36;

  @override
  double get maxExtent => 36;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) =>
      SizedBox.expand(child: child);

  @override
  bool shouldRebuild(_TabsHeader old) => true;
}

class _Header extends StatelessWidget {
  const _Header(
      {required this.theme, required this.title, required this.onClose});

  final NotetiThemeData theme;
  final String title;
  final VoidCallback onClose;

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
          Icon(Icons.face_retouching_natural, size: 16, color: theme.text),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: theme.text,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          RetroButton(
            width: 22,
            height: 20,
            tooltip: 'Đóng',
            onPressed: onClose,
            child: const Icon(Icons.close_rounded, size: 14),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.theme, required this.text});

  final NotetiThemeData theme;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 5),
      child: Row(
        children: [
          Text(
            text,
            style: TextStyle(
              color: theme.mutedText,
              fontSize: 11,
              fontWeight: FontWeight.w600,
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

/// Hồng dâu: trạng thái đang chọn của thẻ hình và ô màu.
const Color _berry = Color(0xFFF07F96);
const Color _berrySoft = Color(0xFFFFE3E8);

/// Nền giấy của thẻ — sáng ở mọi theme để nét than nâu luôn rõ.
const Color _cardPaper = Color(0xFFFFFBF5);

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
    this.name,
  });

  final Color color;
  final String? name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dot = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          width: 24,
          height: 24,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? _berry : Colors.transparent,
              width: 2,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: CharacterPainter.outline, width: 1.2),
            ),
          ),
        ),
      ),
    );
    final n = name;
    return n == null ? dot : Tooltip(message: n, child: dot);
  }
}

/// Thẻ hình của một lựa chọn: tên hiện khi rê chuột, đang chọn thì viền +
/// nền hồng dâu.
class _ThumbCard extends StatelessWidget {
  const _ThumbCard({
    required this.theme,
    required this.name,
    required this.thumb,
    required this.selected,
    required this.onTap,
    this.hint,
    this.label,
    this.locked = false,
  });

  final NotetiThemeData theme;
  final String name;
  final String? hint;

  /// Chữ cạnh hình (thẻ dáng Nam / Nữ).
  final String? label;
  final Widget thumb;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final message = locked
        ? '$name — cần mở khóa'
        : hint == null
            ? name
            : '$name\n$hint';
    final text = label;
    return Tooltip(
      message: message,
      waitDuration: const Duration(milliseconds: 350),
      child: Semantics(
        button: true,
        selected: selected,
        label: name,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              padding: EdgeInsets.all(selected ? 2 : 3),
              decoration: BoxDecoration(
                color: selected ? _berrySoft : _cardPaper,
                borderRadius: theme.borderRadius,
                border: Border.all(
                  color:
                      selected ? _berry : theme.border.withValues(alpha: 0.3),
                  width: selected ? 2 : 1,
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (text == null)
                    thumb
                  else
                    Row(
                      children: [
                        Expanded(flex: 3, child: SizedBox.expand(child: thumb)),
                        Expanded(
                          flex: 2,
                          child: Text(
                            text,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: CharacterPainter.outline,
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (locked)
                    const Align(
                      alignment: Alignment.topRight,
                      child: Icon(Icons.lock_outline,
                          size: 14, color: CharacterPainter.outline),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
