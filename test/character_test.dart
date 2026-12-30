// ignore_for_file: deprecated_member_use
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/canvas/algebra_renderer.dart';
import 'package:noteti/canvas/character_painter.dart';
import 'package:noteti/canvas/drawing_canvas.dart';
import 'package:noteti/canvas/drawing_controller.dart';
import 'package:noteti/character/character_gate.dart';
import 'package:noteti/character/character_geometry.dart';
import 'package:noteti/character/character_presets.dart';
import 'package:noteti/character/character_rig.dart';
import 'package:noteti/character/character_spec.dart';
import 'package:noteti/character/character_studio.dart';
import 'package:noteti/character/corner_character.dart';
import 'package:noteti/character/wardrobe.dart';
import 'package:noteti/geometry/algebra_layout.dart';
import 'package:noteti/main.dart';
import 'package:noteti/models/character_element.dart';
import 'package:noteti/models/page_document.dart';
import 'package:noteti/models/text_node.dart';
import 'package:noteti/storage/algebra_codec.dart';
import 'package:noteti/storage/document_codec.dart';
import 'package:noteti/ui/character/character_corner.dart';
import 'package:noteti/ui/character/character_panel.dart';
import 'package:noteti/ui/classic/retro_box.dart';
import 'package:noteti/ui/theme/themes.dart';

const _female = CharacterSpec(
  gender: Gender.female,
  pose: Pose.tilt,
  hairFront: HairFront.thin,
  hairBack: HairBack.ponytail,
  hairColor: HairColor.honey,
  top: Top.cardigan,
  topColor: 0xFFBFE3C8,
  bottom: Bottom.skirt,
  bottomColor: 0xFF5C6F94,
  shoes: Shoes.highTop,
  shoeColor: 0xFFB8505A,
  socks: Socks.striped,
  sockColor: 0xFFF6C6C0,
  expression: Expression.surprised,
  lashes: true,
  accessories: {Accessory.bow, Accessory.glasses},
  prop: Prop.memeBoard,
  memeText: 'Đúng rồi!',
  sticker: false,
  flip: true,
);

void _paintSmoke(CharacterSpec spec) {
  final rec = ui.PictureRecorder();
  CharacterPainter.paint(
      Canvas(rec), spec, const Rect.fromLTWH(0, 0, 100, 115));
  rec.endRecording().dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CharacterSpec', () {
    test('JSON giữ nguyên mọi trường', () {
      final json = jsonDecode(jsonEncode(_female.toJson()));
      expect(CharacterSpec.fromJson(json), _female);
      expect(CharacterSpec.fromJson(const CharacterSpec().toJson()),
          const CharacterSpec());
    });

    test('Đọc lỏng tay: id lạ / thiếu / sai kiểu → mặc định', () {
      const d = CharacterSpec();
      expect(CharacterSpec.fromJson(null), d);
      expect(CharacterSpec.fromJson('x'), d);
      final s = CharacterSpec.fromJson({
        'gender': 'female',
        'hair': 'mohawk-2099',
        'expression': 'sleepy',
        'topColor': 'red',
        'accessories': ['bow', 'cape'],
        'sticker': 'no',
      });
      expect(s.gender, Gender.female);
      // File cũ chưa có dáng → đứng thẳng.
      expect(s.pose, Pose.stand);
      expect((s.shoes, s.shoeColor), (d.shoes, shoeColors.first));
      expect(s.socks, Socks.none);
      expect(s.hairFront, d.hairFront);
      expect(s.expression, d.expression);
      expect(s.topColor, d.topColor);
      expect(s.accessories, {Accessory.bow});
      expect(s.sticker, isTrue);
    });

    test('Bật / tắt phụ kiện, so sánh không phụ thuộc thứ tự', () {
      const s = CharacterSpec();
      final a =
          s.toggleAccessory(Accessory.bow).toggleAccessory(Accessory.clip);
      final b =
          s.toggleAccessory(Accessory.clip).toggleAccessory(Accessory.bow);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.toggleAccessory(Accessory.bow).accessories, {Accessory.clip});
    });

    test('Kính: mỗi lúc chỉ đeo một, phụ kiện khác giữ nguyên', () {
      final s = const CharacterSpec()
          .toggleAccessory(Accessory.headphones)
          .toggleAccessory(Accessory.glasses)
          .toggleAccessory(Accessory.sunglasses);
      expect(s.accessories, {Accessory.headphones, Accessory.sunglasses});
    });

    test('Túi đeo thay nhau, khăn quàng thay nhau', () {
      final s = const CharacterSpec()
          .toggleAccessory(Accessory.legWarmers)
          .toggleAccessory(Accessory.backpack)
          .toggleAccessory(Accessory.denimBag);
      expect(s.accessories, {Accessory.legWarmers, Accessory.denimBag});
      final scarf = s
          .toggleAccessory(Accessory.scarf)
          .toggleAccessory(Accessory.plaidScarf)
          .toggleAccessory(Accessory.miniBag);
      expect(scarf.accessories, {
        Accessory.legWarmers,
        Accessory.plaidScarf,
        Accessory.miniBag,
      });
    });

    test('File cũ chưa có màu phụ kiện: kẹp vàng, nơ hồng', () {
      int accent(List<String> acc) =>
          CharacterSpec.fromJson({'accessories': acc}).accessoryColor;
      expect(accent(['clip']), 0xFFF5D04A);
      expect(accent(['bow']), 0xFFF28CA0);
      final s = const CharacterSpec().copyWith(accessoryColor: 0xFF8DB4E8);
      expect(CharacterSpec.fromJson(s.toJson()), s);
    });

    test('Id trong từng nhóm không trùng', () {
      for (final List<CharacterItem> g in [
        Pose.values,
        HairFront.values,
        HairBack.values,
        HairColor.values,
        Top.values,
        Bottom.values,
        Shoes.values,
        Socks.values,
        Expression.values,
        Accessory.values,
        Prop.values,
      ]) {
        expect(g.map((v) => v.id).toSet(), hasLength(g.length));
      }
    });
  });

  group('Gate', () {
    test('Mặc định chưa bật khóa → mở 100%', () {
      expect(CharacterConfig.characterUnlockEnabled, isFalse);
      final g = CharacterGate();
      expect(g.isUnlocked(Prop.memeBoard), isTrue);
      expect(g.allows(_female), isTrue);
    });

    test('Bật khóa: món premium cần mở; unlock / * mở được', () async {
      final g = CharacterGate(lockingEnabled: true);
      expect(g.isUnlocked(Prop.pencil), isTrue);
      expect(g.isUnlocked(Prop.memeBoard), isFalse);
      expect(g.allows(_female), isFalse);
      expect(await g.redeem('ABC'), isFalse);
      var notified = 0;
      g.addListener(() => notified++);
      g.unlock([itemKey(Prop.memeBoard)]);
      expect(g.isUnlocked(Prop.memeBoard), isTrue);
      expect(g.isUnlocked(Top.sweater), isFalse);
      g.unlock(['*']);
      expect(g.isUnlocked(Top.sweater), isTrue);
      expect(notified, 2);
    });
  });

  group('Mẫu có sẵn', () {
    test('Tủ đồ tách theo giới; dáng nền và set gợi ý nằm trong tủ', () {
      const m = Wardrobe.male, f = Wardrobe.female;
      expect(m.hasLashes, isFalse);
      expect(f.hasLashes, isTrue);
      expect(m.hairBacks, isEmpty);
      expect(m.poses.toSet().intersection(f.poses.toSet()), {Pose.stand});
      for (final g in Gender.values) {
        final w = Wardrobe.of(g);
        expect(w.base.gender, g);
        expect(w.poses, hasLength(3));
        expect(w.tops, contains(Top.trackJacket));
        for (final (top, topColor, bottom, bottomColor) in w.outfits) {
          expect(w.tops, contains(top));
          expect(w.bottoms, contains(bottom));
          expect(clothColors, containsAll({topColor, bottomColor}));
        }
      }
    });

    test('Gợi ý set: chỉ bốc trong tủ giới + dáng, giữ da / lật', () {
      final random = Random(1);
      for (final g in Gender.values) {
        final w = Wardrobe.of(g);
        for (final pose in w.poses) {
          var s = Wardrobe.withPose(w.base, pose)
              .copyWith(skin: SkinTone.tan, flip: true, sticker: false);
          for (var i = 0; i < 40; i++) {
            final next = Wardrobe.suggest(s, random);
            expect(next, isNot(s));
            expect((next.gender, next.pose, next.skin, next.flip, next.sticker),
                (g, pose, SkinTone.tan, true, false));
            expect(w.hairFronts, contains(next.hairFront));
            expect(w.tops, contains(next.top));
            expect(w.bottoms, contains(next.bottom));
            expect(w.shoes, contains(next.shoes));
            expect(w.socks, contains(next.socks));
            expect(next.shoes, isNot(Shoes.barefoot));
            expect(w.accessories, containsAll(next.accessories));
            expect(w.props, contains(next.prop));
            expect(Wardrobe.fitsPose(next.prop, pose), isTrue);
            expect(next.lashes, w.hasLashes);
            s = next;
          }
        }
      }
      const base = CharacterSpec();
      expect(Wardrobe.suggest(base, random, allows: (_) => false), base);
    });

    test('Dáng và đạo cụ luôn hợp nhau', () {
      const s = CharacterSpec(prop: Prop.none);
      expect(Wardrobe.withPose(s, Pose.hold).prop, Prop.pencil);
      final pocket = Wardrobe.withPose(s, Pose.pocket);
      expect(pocket.prop, Prop.none);
      // Bảng meme cần 2 tay → rút tay khỏi túi.
      expect(Wardrobe.withProp(pocket, Prop.memeBoard).pose, Pose.stand);
      expect(Wardrobe.withProp(pocket, Prop.cup).pose, Pose.pocket);
    });

    test('Điểm neo: vai Nam rộng hơn Nữ, eo Nữ thắt, tay theo dáng', () {
      final m = CharacterRig.of(Wardrobe.male.base);
      final f = CharacterRig.of(Wardrobe.female.base);
      expect(m.shoulderHalf, greaterThan(f.shoulderHalf));
      expect(f.waistHalf, lessThan(f.hemHalf));
      final p = CharacterRig.of(
          const CharacterSpec(pose: Pose.pocket, prop: Prop.none));
      expect((p.left.pocket, p.right.pocket), (true, true));
    });

    test('Ảnh PNG chỉ dùng khi spec trùng mẫu (lật / viền không tính)', () {
      const sig = CharacterPresets.signature;
      expect(CharacterPresets.assetMatch(sig)?.id, 'no-signature');
      expect(CharacterPresets.assetMatch(sig.copyWith(flip: true)), isNotNull);
      expect(
          CharacterPresets.assetMatch(sig.copyWith(sticker: false)), isNotNull);
      expect(
          CharacterPresets.assetMatch(
              sig.copyWith(expression: Expression.happy)),
          isNull);
    });

    test('Bộ vẽ chạy được với mọi mẫu, kiểu tóc, biểu cảm, đạo cụ', () {
      for (final p in CharacterPresets.all) {
        _paintSmoke(p.spec);
        _paintSmoke(p.spec.copyWith(flip: true, sticker: false));
      }
      for (final h in HairFront.values) {
        for (final b in HairBack.values) {
          _paintSmoke(CharacterSpec(hairFront: h, hairBack: b));
        }
      }
      for (final e in Expression.values) {
        for (final p in Prop.values) {
          _paintSmoke(CharacterSpec(expression: e, prop: p, lashes: true));
        }
      }
      for (final g in Gender.values) {
        for (final pose in Pose.values) {
          for (final p in Prop.values) {
            _paintSmoke(CharacterSpec(gender: g, pose: pose, prop: p));
          }
        }
      }
      for (final x in Shoes.values) {
        for (final color in shoeColors) {
          _paintSmoke(CharacterSpec(shoes: x, shoeColor: color));
        }
        for (final k in Socks.values) {
          _paintSmoke(CharacterSpec(shoes: x, socks: k, bottom: Bottom.shorts));
        }
      }
      for (final t in Top.values) {
        for (final b in Bottom.values) {
          _paintSmoke(CharacterSpec(
              gender: b.index.isEven ? Gender.male : Gender.female,
              top: t,
              bottom: b,
              accessories: Accessory.values.toSet()));
        }
      }
    });

    test('Khớp tay: mọi dáng × áo × đạo cụ đều vẽ được', () {
      for (final g in Gender.values) {
        for (final pose in Pose.values) {
          for (final top in Top.values) {
            for (final prop in [Prop.none, Prop.tote, Prop.notebook]) {
              _paintSmoke(CharacterSpec(
                  gender: g, pose: pose, top: top, prop: prop, sticker: true));
            }
          }
        }
      }
    });

    test('Điểm neo vai đối xứng ở mọi dáng và áo', () {
      for (final g in Gender.values) {
        for (final pose in Pose.values) {
          for (final top in Top.values) {
            final r =
                CharacterRig.of(CharacterSpec(gender: g, pose: pose, top: top));
            expect(r.left.shoulder.$1 + r.right.shoulder.$1, 100);
            expect(r.left.shoulder.$2, r.right.shoulder.$2);
          }
        }
      }
    });
  });

  group('CharacterElement', () {
    test('Khung tỉ lệ 100 : 115; bong bóng dài khung lên trên', () {
      final e = CharacterElement.create(_female, x: 100, y: 300, width: 200);
      expect(e.height, closeTo(230, 1e-9));
      expect(e.lockAspect, isTrue);
      final b = e.withBubble('Chào!');
      expect(b.hasBubble, isTrue);
      expect(b.bottom, closeTo(e.bottom, 1e-9));
      expect(b.characterHeight, closeTo(230, 1e-9));
      expect(b.y, lessThan(e.y));
      final back = b.withBubble(null);
      expect(back.hasBubble, isFalse);
      expect(back.y, closeTo(e.y, 1e-9));
      expect(back.height, closeTo(e.height, 1e-9));
    });

    test('Ô sửa: bong bóng (khi có) + chữ bảng meme', () {
      final plain = CharacterElement.create(const CharacterSpec());
      expect(algebraSlots(plain), isEmpty);
      final e = CharacterElement.create(_female).withBubble('');
      final ids = algebraSlots(e).map((s) => s.id).toList();
      expect(ids, [CharacterElement.bubbleSlot, CharacterElement.memeSlot]);
      final typed = e
          .withSlot(CharacterElement.bubbleSlot, ' Hi ')
          .withSlot(CharacterElement.memeSlot, 'Ez');
      expect(typed.bubble, 'Hi');
      expect(typed.spec.memeText, 'Ez');
      // Bong bóng nằm trên vùng nhân vật.
      final l = CharacterLayout(typed);
      expect(l.bubble.bottom, lessThanOrEqualTo(l.character.y));
    });

    test('Lưu / mở: codec phần tử và file .noteti', () {
      final e = CharacterElement.create(_female, x: 40, y: 400)
          .withBubble('Đúng rồi nè')
          .toggleBubbleSide();
      final back = decodeAlgebra(
          jsonDecode(jsonEncode(encodeAlgebra(e))) as Map<String, Object?>);
      expect(back, isA<CharacterElement>());
      final c = back as CharacterElement;
      expect(c.spec, e.spec);
      expect(c.bubble, e.bubble);
      expect(c.bubbleRight, e.bubbleRight);
      expect(c.height, closeTo(e.height, 0.01));

      const corner = CornerCharacter(
          spec: _female, position: CornerPosition.topLeft, collapsed: true);
      final doc = decodeDocument(encodeDocument(NotetiDocument(
        pages: [
          PageDocument(elements: [e])
        ],
        corner: corner,
      )));
      expect(doc.corner, corner);
      final saved = doc.pages.single.elements.single as CharacterElement;
      expect(saved.spec, e.spec);
      expect(saved.bubble, 'Đúng rồi nè');
      // File cũ không có "corner".
      expect(
          decodeDocument(
              encodeDocument(NotetiDocument(pages: [PageDocument()]))).corner,
          isNull);
    });

    test('Kéo cạnh phải: đổi cỡ giữ tỉ lệ; Undo / Redo', () {
      final c = DrawingController()
        ..insertAlgebra(CharacterElement.create(const CharacterSpec(),
            x: 100, y: 100, width: 180));
      final before = c.elements.single as CharacterElement;
      final start = Offset(before.right, before.y + before.height / 2);
      c.beginDrag(0, start, SelectionHandle.rightEdge);
      c.dragTo(start + const Offset(60, 0));
      c.endDrag();
      final after = c.elements.single as CharacterElement;
      expect(after.width, greaterThan(before.width));
      expect(after.height / after.width, closeTo(1.15, 1e-6));
      c.undo();
      expect((c.elements.single as CharacterElement).width, before.width);
      c.redo();
      expect((c.elements.single as CharacterElement).width, after.width);
    });

    test('Bong bóng giãn theo chữ, có giới hạn; nhân vật đứng yên', () {
      const long = 'Hôm nay lớp mình học phương trình bậc hai nhé các bạn, '
          'nhớ mang theo máy tính, thước kẻ và làm hết bài tập về nhà nha!';
      for (final right in [true, false]) {
        final c = DrawingController();
        var e = CharacterElement.create(const CharacterSpec(), x: 500, y: 400)
            .withBubble('');
        if (!right) e = e.toggleBubbleSide();
        c.insertAlgebra(e);
        e = c.elements.single as CharacterElement;
        c.startAlgebraSlotEdit(0, CharacterElement.bubbleSlot);
        CharacterElement now() => c.elements.single as CharacterElement;
        void still() {
          expect(now().characterX, closeTo(e.characterX, 1e-6));
          expect(now().characterWidth, closeTo(e.characterWidth, 1e-6));
          expect(now().characterHeight, closeTo(e.characterHeight, 1e-6));
          expect(now().bottom, closeTo(e.bottom, 1e-6));
        }

        c.textInput.text = 'Hi';
        expect(now().bubbleWidth, e.bubbleWidth);
        c.textInput.text = long;
        expect(now().bubbleWidth, greaterThan(e.bubbleWidth));
        still();
        c.textInput.text = long * 4;
        expect(now().bubbleWidth, CharacterGeometry.bubbleMaxWidth);
        expect(now().bubbleHeight, CharacterGeometry.bubbleMaxHeight);
        still();
        // Bong bóng nằm trọn trong khung.
        final b = CharacterLayout(now()).bubble;
        expect(b.x, greaterThanOrEqualTo(now().x - 1e-6));
        expect(b.right, lessThanOrEqualTo(now().right + 1e-6));
        // Xóa bớt chữ → co lại.
        c.textInput.text = 'Hi';
        expect(now().bubbleWidth, e.bubbleWidth);

        // Đổi kiểu chữ khi đang gõ; cả lượt gõ = 1 bước Undo.
        c.textInput.text = long;
        c.textFont = TextFont.mono;
        expect(c.isEditingText, isTrue);
        expect(c.textFont, TextFont.mono);
        c.commitTextEdit();
        expect((now().bubble, now().bubbleFont), (long, TextFont.mono));
        expect(c.textFont, TextFont.sans);
        final saved = decodeAlgebra(jsonDecode(jsonEncode(encodeAlgebra(now())))
            as Map<String, Object?>) as CharacterElement;
        expect(saved.bubbleFont, TextFont.mono);
        expect(saved.bubbleWidth, now().bubbleWidth);
        expect(saved.characterX, closeTo(now().characterX, 0.1));
        c.undo();
        expect(identical(now(), e), isTrue);
        c.dispose();
      }
    });

    test('Bong bóng: file cũ thiếu cỡ / kiểu chữ → như trước', () {
      final e = CharacterElement.create(_female, width: 200).withBubble('Hi');
      final m = encodeAlgebra(e)
        ..remove('bubbleSize')
        ..remove('bubbleFont');
      final old = decodeAlgebra(m) as CharacterElement;
      expect(old.bubbleFont, TextFont.hand);
      expect(old.characterHeight, closeTo(230, 0.1));
      expect(old.characterWidth, closeTo(200, 0.1));
    });

    test('Vẽ qua AlgebraRenderer (có bong bóng, ẩn ô đang sửa)', () {
      final e = CharacterElement.create(_female).withBubble('Hello');
      for (final hidden in [null, 0, 1]) {
        final rec = ui.PictureRecorder();
        AlgebraRenderer.paint(Canvas(rec), e, NotetiThemes.defaultTheme.board,
            hiddenSlot: hidden);
        rec.endRecording().dispose();
      }
    });
  });

  test('CharacterStudio: mở mới / sửa / đóng', () {
    final s = CharacterStudio();
    expect(s.isOpen, isFalse);
    s.openEdit(3, _female);
    expect((s.isOpen, s.editIndex, s.draft), (true, 3, _female));
    s.openNew();
    expect(s.editIndex, isNull);
    expect(s.draft, _female);
    s.toggle();
    expect(s.isOpen, isFalse);
  });

  group('Giao diện', () {
    testWidgets(
        'Phím C mở bảng Nhân vật; kéo thả → nhân vật trên trang, '
        'thanh nổi; Đưa lên góc → nhân vật góc bảng', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester
          .pumpWidget(const NotetiApp(initialTheme: NotetiThemes.minimalLight));
      await tester.pump();
      expect(find.byType(CharacterPanel), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pump();
      expect(find.byType(CharacterPanel), findsOneWidget);

      for (final gone in [
        'Chèn vào trang',
        'Đặt ở góc bảng',
        'Lật',
        'Viền sticker',
      ]) {
        expect(find.text(gone), findsNothing);
      }

      // Kéo khung xem trước thả vào trang.
      final drag = await tester.startGesture(
          tester.getCenter(find.byType(CharacterDraggable).first));
      await drag.moveTo(const Offset(700, 420));
      await tester.pump();
      await drag.moveTo(const Offset(500, 450));
      await tester.pump();
      await drag.up();
      await tester.pump();
      final c =
          tester.widget<DrawingCanvas>(find.byType(DrawingCanvas)).controller;
      expect(c.elements.single, isA<CharacterElement>());
      expect(c.selectedIndex, 0);
      expect(find.text('Sửa nhân vật…'), findsOneWidget);

      // Bật bong bóng từ thanh nổi → khung dài lên, mở ô gõ chữ.
      await tester.tap(find.text('Bong bóng'));
      await tester.pump();
      expect((c.elements.single as CharacterElement).hasBubble, isTrue);
      expect(c.isEditingText, isTrue);
      // Gõ → khung giãn; bấm nút kiểu chữ không làm ô gõ bị đóng.
      final before = (c.elements.single as CharacterElement).width;
      await tester.enterText(
          find.byType(EditableText).last, 'Xin chào cả lớp, học bài mới nhé!');
      await tester.pump();
      expect(
          (c.elements.single as CharacterElement).width, greaterThan(before));
      await tester.tap(find.text('Mono').first);
      await tester.pump();
      expect(c.isEditingText, isTrue);
      expect((c.elements.single as CharacterElement).bubbleFont, TextFont.mono);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(c.isEditingText, isFalse);
      await tester.pump();

      // Sửa nhân vật → chọn biểu cảm trong bảng áp thẳng lên trang.
      await tester.tap(find.text('Sửa nhân vật…'));
      await tester.pump();
      await tester.tap(find.byTooltip('Cười híp'));
      await tester.pump();
      expect((c.elements.single as CharacterElement).spec.expression,
          Expression.happy);
      c.undo();
      expect((c.elements.single as CharacterElement).spec.expression,
          isNot(Expression.happy));

      expect(find.byType(CharacterView), findsWidgets);

      // Mọi tab dựng lưới thẻ hình được; đổi tóc + màu bằng thẻ.
      for (final tab in ['Áo', 'Quần / váy', 'Giày dép', 'Phụ kiện', 'Tóc']) {
        await tester.tap(find.text(tab));
        await tester.pump();
        final button = tester.widget<RetroButton>(find
            .ancestor(of: find.text(tab), matching: find.byType(RetroButton))
            .first);
        expect(button.selected, isTrue);
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byTooltip('Rẽ ngôi giữa (curtain)'));
      await tester.pump();
      await tester.tap(find.byTooltip('Đen tuyền'));
      await tester.pump();
      final edited = (c.elements.single as CharacterElement).spec;
      expect(edited.hairFront, HairFront.curtain);
      expect(edited.hairColor, HairColor.black);

      // Gợi ý set: đổi cả bộ, vẫn 1 bước Undo.
      await tester.tap(find.text('Gợi ý set'));
      await tester.pump();
      final random = (c.elements.single as CharacterElement).spec;
      expect(random, isNot(edited));
      expect(random.gender, Gender.male);
      c.undo();
      expect((c.elements.single as CharacterElement).spec, edited);

      // Sang Nữ rồi về Nam: bộ đang phối còn nguyên; bấm lại → dáng nền.
      CharacterSpec now() => (c.elements.single as CharacterElement).spec;
      await tester.tap(find.text('Nữ'));
      await tester.pump();
      expect(now(), Wardrobe.female.base);
      // Dáng, mi mắt chỉ có bên Nữ; dáng Nam không hiện.
      expect(find.byTooltip('Đút túi ngầu'), findsNothing);
      await tester.tap(find.byTooltip('Nghiêng người vẫy tay'));
      await tester.pump();
      expect(now().pose, Pose.wave);
      expect(find.byTooltip('Đút túi bước nhẹ'), findsOneWidget);
      expect(find.byTooltip('Chống cằm'), findsNothing);
      await tester.tap(find.text('Mặt'));
      await tester.pump();
      expect(find.text('Mi mắt'), findsOneWidget);
      await tester.tap(find.text('Nam'));
      await tester.pump();
      expect(now(), random);
      expect(find.text('Mi mắt'), findsNothing);
      expect(find.byTooltip('Nghiêng người vẫy tay'), findsNothing);
      await tester.tap(find.byTooltip('Đút túi ngầu'));
      await tester.pump();
      expect(now().pose, Pose.pocket);
      await tester.tap(find.text('Nam'));
      await tester.pump();
      expect(now(), Wardrobe.male.base);

      // Không còn ô thả ở góc; thả sát góc bảng vẫn chèn lên trang, cỡ nhỏ.
      final again = await tester.startGesture(
          tester.getCenter(find.byType(CharacterDraggable).first));
      await again.moveTo(const Offset(700, 420));
      await tester.pump();
      expect(find.text('Góc bảng'), findsNothing);
      await again.moveTo(const Offset(150, 620));
      await tester.pump();
      await again.up();
      await tester.pump();
      expect(c.elements, hasLength(2));
      expect((c.elements.last as CharacterElement).width,
          CharacterElement.defaultWidth);
      expect(
          find.descendant(
              of: find.byType(CharacterCorner),
              matching: find.byType(CharacterView)),
          findsNothing);
      await tester.tap(find.text('Đưa lên góc'));
      await tester.pump();
      final corner = find.byType(CharacterCorner);
      expect(find.descendant(of: corner, matching: find.byType(CharacterView)),
          findsOneWidget);
    });
  });
}
