import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../character/character_geometry.dart';
import '../character/character_rig.dart';
import '../character/character_spec.dart';
import '../models/text_node.dart';
import 'element_renderer.dart';

/// Bộ vẽ nhân vật chibi theo DNA của Nò: đầu to bè ngang (~60% chiều cao),
/// nét cọ sáp hạt mịn nâu sẫm ấm, má hồng bầu, miệng ω, mắt chấm có chấm
/// sáng, mày lệch lém lỉnh.
///
/// Vẽ trong không gian thiết kế 100 × 115 ([CharacterGeometry]) rồi co vào
/// khung. Mỗi spec ghi hình (Picture) một lần, lần sau phát lại — kéo / zoom
/// không phải dựng lại path.
///
/// Thứ tự lớp: viền sticker → tóc sau → thân (tay, chân) → quần / váy → áo
/// → đầu (tai, mặt) → biểu cảm (má, mắt, mày, mi, miệng) → tóc mái / chỏm
/// → phụ kiện → đạo cụ (+ bàn tay cầm).
abstract final class CharacterPainter {
  static const Color outline = Color(0xFF3A292D);
  static const Color blush = Color(0xFFF7C2CE);
  static const Color pencilYellow = Color(0xFFF5D04A);
  static const Color eraserPink = Color(0xFFF4A5B5);
  static const Color paper = Color(0xFFFFFDF8);
  static const Color bookBlue = Color(0xFF8DB4E8);

  /// Độ dày nét viền (đơn vị thiết kế ≈ 3% bề ngang đầu).
  static const double line = 2.5;

  static const double _w = CharacterGeometry.width;
  static const double _h = CharacterGeometry.height;

  // ------------------------------------------------------------ Công khai

  /// Vẽ [spec] vừa trong [box] (giữ tỉ lệ, căn giữa, chạm đáy).
  /// [image]: ảnh PNG đè lên (nếu có) thay cho bản vẽ code.
  static void paint(Canvas canvas, CharacterSpec spec, Rect box,
      {ui.Image? image}) {
    if (box.isEmpty) return;
    if (image != null) {
      _paintImage(canvas, image, box, flip: spec.flip);
      return;
    }
    final s = math.min(box.width / _w, box.height / _h);
    canvas
      ..save()
      ..translate(box.center.dx - _w / 2 * s, box.bottom - _h * s)
      ..scale(s);
    canvas.drawPicture(_picture(spec));
    canvas.restore();
  }

  /// Vẽ phần [crop] (không gian thiết kế) vừa trong [size] — cho thẻ hình
  /// thu nhỏ. [headless]: bỏ đầu + tóc để thấy trọn áo quần.
  static void paintCrop(Canvas canvas, CharacterSpec spec, Rect crop, Size size,
      {bool headless = false}) {
    final s = math.min(size.width / crop.width, size.height / crop.height);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2 - crop.center.dx * s,
          size.height / 2 - crop.center.dy * s)
      ..scale(s);
    canvas.drawPicture(_picture(spec, headless: headless));
    canvas.restore();
  }

  static void _paintImage(Canvas canvas, ui.Image image, Rect box,
      {required bool flip}) {
    final iw = image.width.toDouble(), ih = image.height.toDouble();
    final s = math.min(box.width / iw, box.height / ih);
    final dst = Rect.fromLTWH(
        box.center.dx - iw * s / 2, box.bottom - ih * s, iw * s, ih * s);
    canvas.save();
    if (flip) {
      canvas
        ..translate(dst.center.dx, 0)
        ..scale(-1, 1)
        ..translate(-dst.center.dx, 0);
    }
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, iw, ih),
      dst,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  // -------------------------------------------------------- Bộ đệm hình

  /// Lệnh vẽ đã ghi (vector, không phải ảnh): đủ cho trang + mọi thẻ của
  /// một tab, cuộn đi cuộn lại không dựng lại nét.
  static const int _cacheSize = 160;

  static final LinkedHashMap<(CharacterSpec, bool), ui.Picture> _cache =
      LinkedHashMap<(CharacterSpec, bool), ui.Picture>();

  static ui.Picture _picture(CharacterSpec spec, {bool headless = false}) {
    final key = (spec, headless);
    final hit = _cache.remove(key);
    if (hit != null) {
      _cache[key] = hit;
      return hit;
    }
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    if (spec.flip) {
      c
        ..translate(_w, 0)
        ..scale(-1, 1);
    }
    _Drawer(c, spec, headless: headless).draw();
    final pic = rec.endRecording();
    _cache[key] = pic;
    // Không dispose hình cũ: có thể vẫn nằm trong lớp vẽ của khung trước.
    if (_cache.length > _cacheSize) _cache.remove(_cache.keys.first);
    return pic;
  }
}

/// Vẽ một nhân vật trong không gian thiết kế.
class _Drawer {
  _Drawer(this.c, this.s, {this.headless = false});

  final Canvas c;
  final CharacterSpec s;
  final bool headless;

  static const Color _outline = CharacterPainter.outline;

  /// Điểm neo theo giới + dáng.
  late final CharacterRig rig = CharacterRig.of(s);
  bool get _female => s.gender == Gender.female;

  static Offset _o(Anchor a) => Offset(a.$1, a.$2);

  Color get _skin => Color(s.skin.argb);
  Color get _hair => Color(s.hairColor.argb);
  Color get _top => Color(s.topColor);
  Color get _bottom => Color(s.bottomColor);
  Color get _accent => Color(s.accessoryColor);

  /// Màu nét chi tiết trên nền [base]: nền tối → nét sáng để còn thấy.
  static Color _detail(Color base) => base.computeLuminance() < 0.12
      ? Color.lerp(base, const Color(0xFFFFFFFF), 0.42)!
      : _outline;

  bool get _longSleeve =>
      s.top != Top.tee && s.top != Top.graphicTee && s.top != Top.layerTop;

  bool _has(Accessory a) => s.accessories.contains(a);

  static const Color _white = Color(0xFFFFFFFF);
  static const Color _ink2k = Color(0xFF2E2D33);
  static const Color _shirtStripe = Color(0xFF8DA3C4);
  static const Color _heartRed = Color(0xFFD9505F);

  // ------------------------------------------------------- Nét sáp

  /// Đường viền hơi rung (cố định theo [seed]) như nét bút sáp.
  static Path _wobble(Path src, int seed, {double amp = 0.3}) {
    final out = Path();
    for (final m in src.computeMetrics()) {
      final n = math.max(4, (m.length / 1.6).ceil());
      for (var i = 0; i <= n; i++) {
        final d = m.length * i / n;
        final t = m.getTangentForOffset(d);
        if (t == null) continue;
        final nx = -t.vector.dy, ny = t.vector.dx;
        final k = math.sin(d * 0.83 + seed) * 0.6 +
            math.sin(d * 0.31 + seed * 1.7) * 0.4;
        final p = t.position + Offset(nx, ny) * (k * amp);
        if (i == 0) {
          out.moveTo(p.dx, p.dy);
        } else {
          out.lineTo(p.dx, p.dy);
        }
      }
      if (m.isClosed) out.close();
    }
    return out;
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  static Paint _fillPaint(Color color) => Paint()
    ..color = color
    ..isAntiAlias = true;

  /// Kéo dài hình theo chiều dọc mà không làm méo bề dày nét (quần, váy).
  Float64List? _map;
  Path _mapped(Path p) => _map == null ? p : p.transform(_map!);

  /// Bù bề dày nét khi đầu bị thu nhỏ → nét đầu và thân đều nhau.
  double _inkScale = 1;

  /// Quần / váy vẽ theo khung y 95–110, kéo lên tới eo sau khi thân nâng.
  ///
  /// y 95 → eo của thân trên, y 110 → 108.5 (chừa mũi giày).
  static final double _legK = (108.5 - CharacterGeometry.bodyToFrameY(95)) / 15;
  static final Float64List _legMap = _affine(1, _legK, 0, 108.5 - 110 * _legK);

  /// Nét viền sáp: lượt chính + lượt hạt mảnh lệch nhẹ.
  void _ink(Path p,
      {int seed = 1,
      double width = CharacterPainter.line,
      Color color = _outline}) {
    final w = _wobble(_mapped(p), seed);
    width *= _inkScale;
    c.drawPath(w, _stroke(color, width));
    c.drawPath(
      w.shift(const Offset(0.35, 0.3)),
      _stroke(color.withValues(alpha: 0.32), width * 0.45),
    );
  }

  /// Tô (hơi lệch khỏi viền như tô tay) rồi viền.
  void _shape(Path p, Color fill, {int seed = 1, double? width}) {
    c.drawPath(_mapped(p).shift(const Offset(0.25, 0.35)), _fillPaint(fill));
    _ink(p, seed: seed, width: width ?? CharacterPainter.line);
  }

  void _fill(Path p, Color color) => c.drawPath(p, _fillPaint(color));

  /// Viên nang (tay, chân) giữa [a] và [b], bán kính [r].
  static Path _capsule(Offset a, Offset b, double r) {
    final d = b - a;
    final len = d.distance;
    if (len < 1e-6) {
      return Path()..addOval(Rect.fromCircle(center: a, radius: r));
    }
    final n = Offset(-d.dy, d.dx) / len * r;
    return Path()
      ..moveTo(a.dx + n.dx, a.dy + n.dy)
      ..lineTo(b.dx + n.dx, b.dy + n.dy)
      ..arcToPoint(b - n, radius: Radius.circular(r), clockwise: false)
      ..lineTo(a.dx - n.dx, a.dy - n.dy)
      ..arcToPoint(a + n, radius: Radius.circular(r), clockwise: false)
      ..close();
  }

  /// Ma trận co giãn + dời (x' = sx·x + tx, y' = sy·y + ty).
  static Float64List _affine(double sx, double sy, double tx, double ty) =>
      Float64List.fromList(
          [sx, 0, 0, 0, 0, sy, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1]);

  static Path _oval(double cx, double cy, double rx, double ry) => Path()
    ..addOval(
        Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2));

  // ----------------------------------------------------- Hình cơ bản

  /// Đầu bè ngang, đỉnh hơi dẹt.
  static final Path head = Path()
    ..moveTo(50, 8)
    ..cubicTo(80, 8, 95, 20, 95, 44)
    ..cubicTo(95, 65, 76, 76, 50, 76)
    ..cubicTo(24, 76, 5, 65, 5, 44)
    ..cubicTo(5, 20, 20, 8, 50, 8)
    ..close();

  /// Thân Nam: vai mở ngang, thân thẳng.
  static final Path torso = Path()
    ..moveTo(34, 70)
    ..lineTo(66, 70)
    ..quadraticBezierTo(77.5, 71.5, 78, 83)
    ..lineTo(77.5, 101)
    ..quadraticBezierTo(77.5, 104, 74.5, 104)
    ..lineTo(25.5, 104)
    ..quadraticBezierTo(22.5, 104, 22.5, 101)
    ..lineTo(22, 83)
    ..quadraticBezierTo(22.5, 71.5, 34, 70)
    ..close();

  /// Thân Nữ: vai thon, eo thắt, hông nở nhẹ.
  static final Path torsoFemale = Path()
    ..moveTo(38, 70)
    ..lineTo(62, 70)
    ..quadraticBezierTo(70.5, 71.5, 71.5, 80)
    ..cubicTo(71.5, 85, 68, 87, 68, 91)
    ..cubicTo(68, 95, 73, 97, 74, 102)
    ..quadraticBezierTo(74.2, 104, 72, 104)
    ..lineTo(28, 104)
    ..quadraticBezierTo(25.8, 104, 26, 102)
    ..cubicTo(27, 97, 32, 95, 32, 91)
    ..cubicTo(32, 87, 28.5, 85, 28.5, 80)
    ..quadraticBezierTo(29.5, 71.5, 38, 70)
    ..close();

  /// Áo dài: ôm eo rồi thả tà dài gần chấm giày.
  static final Path _aoDaiTorso = Path()
    ..moveTo(38, 70)
    ..lineTo(62, 70)
    ..quadraticBezierTo(70.5, 71.5, 71.5, 80)
    ..cubicTo(71.5, 85, 68, 87, 68, 91)
    ..cubicTo(68.5, 98, 72, 108, 72, 125)
    ..quadraticBezierTo(50, 128, 28, 125)
    ..cubicTo(28, 108, 31.5, 98, 32, 91)
    ..cubicTo(32, 87, 28.5, 85, 28.5, 80)
    ..quadraticBezierTo(29.5, 71.5, 38, 70)
    ..close();

  /// Thân áo dáng rộng (cardigan rộng, hoodie box, khoác dạ).
  static final Path boxTorso = Path()
    ..moveTo(34, 70)
    ..lineTo(66, 70)
    ..quadraticBezierTo(80, 72, 82, 85)
    ..lineTo(84, 101)
    ..quadraticBezierTo(84, 105, 80, 105)
    ..lineTo(20, 105)
    ..quadraticBezierTo(16, 105, 16, 101)
    ..lineTo(18, 85)
    ..quadraticBezierTo(20, 72, 34, 70)
    ..close();
  static final Path _boxTorsoFemale =
      boxTorso.transform(_affine(0.85, 1, 7.5, 0));

  bool get _boxy => s.top.isBoxy;

  Path get _torso => s.top == Top.aoDai
      ? _aoDaiTorso
      : _boxy
          ? (_female ? _boxTorsoFemale : boxTorso)
          : (_female ? torsoFemale : torso);

  // ----------------------------------------------------------- Tay

  // Tay là một ống liền chạy theo trục vai → khuỷu (bo cong) → bàn tay. Ống
  // tay áo và da tay dùng chung trục nên không bao giờ lệch nhau.

  /// Cổ tay áo dài dừng cách tâm bàn tay một khoảng cố định ở mọi dáng.
  static const double _cuffGap = 4.8;
  static const double _shortSleeve = 9.5;

  static ui.PathMetric _axis(ArmRig a) {
    final sh = _o(a.shoulder), hand = _o(a.hand);
    final p = Path()..moveTo(sh.dx, sh.dy);
    final e = a.elbow;
    if (e != null) {
      final el = _o(e);
      Offset toward(Offset to) {
        final d = to - el;
        return el + d / d.distance * math.min(10, d.distance * 0.6);
      }

      final p0 = toward(sh), p1 = toward(hand);
      p
        ..lineTo(p0.dx, p0.dy)
        ..quadraticBezierTo(el.dx, el.dy, p1.dx, p1.dy);
    }
    p.lineTo(hand.dx, hand.dy);
    return p.computeMetrics().first;
  }

  /// Độ dài phần tay nhìn thấy: tay đút túi dừng ở miệng túi.
  static double _armEnd(ArmRig a, ui.PathMetric m) =>
      a.pocket && a.front ? m.length - 5 : m.length;

  /// Ống quanh trục [m] từ đầu tới [end], bán kính [r0] → [r1], hai đầu cắt
  /// phẳng. `ink` là đường viền; [joint] = nối liền vào thân: bỏ nét ở phần
  /// vai nằm trong thân áo, chỉ chừa nếp nách.
  (Path fill, Path ink) _tube(ui.PathMetric m, double end, double r0, double r1,
      {bool joint = false}) {
    const n = 80;
    final step = end / n;
    final axis = [
      for (var i = 0; i <= n; i++) m.getTangentForOffset(step * i)!,
    ];
    double radius(int i) => r0 + (r1 - r0) * i / n;
    Offset edge(int i, double sign) {
      final t = axis[i];
      return t.position +
          Offset(-t.vector.dy, t.vector.dx) * (radius(i) * sign);
    }

    // Phần tô = hợp các lát tròn + hai đầu phẳng, cùng chiều nên không thủng
    // dù tay gập sát tới đâu.
    final fill = Path();
    for (var i = 0; i <= n; i++) {
      final r = radius(i), d = step * i;
      if (d >= r && end - d >= r) {
        fill.addOval(Rect.fromCircle(center: axis[i].position, radius: r));
      }
      if (i < n && (d <= r + step || end - d <= r + 2 * step)) {
        fill.addPolygon(
            [edge(i, -1), edge(i + 1, -1), edge(i + 1, 1), edge(i, 1)], true);
      }
    }

    // Viền: cẳng tay nằm trên bắp tay nên điểm bị đoạn sau che thì ẩn; điểm
    // bị đoạn ngay trước che là mép trong khuỷu tự cắt, cũng ẩn.
    bool hidden(int i, Offset p) {
      for (var k = 0; k <= n; k++) {
        if (k < i && (i - k) * step > 2.2 * r0) continue;
        if ((axis[k].position - p).distance < radius(i) - 0.35) return true;
      }
      return false;
    }

    final body = _torso;
    final sh = axis.first.position;
    // Pháp tuyến dương hướng lên khi trục chạy sang trái.
    final upperSign = axis.first.vector.dx < 0 ? 1.0 : -1.0;
    List<(int, Offset)> side(double sign) {
      final all = [for (var i = 0; i <= n; i++) (i, edge(i, sign))];
      var from = 0;
      if (joint) {
        // Mép trên vai: ẩn tới khi ra khỏi thân. Mép nách: ẩn sát vai thôi.
        final k = all.indexWhere((e) =>
            !body.contains(e.$2) ||
            (sign != upperSign && (e.$2 - sh).distance > r0 * 1.4));
        from = k < 0 ? n : math.max(0, k - 1);
      }
      return [
        for (final e in all.skip(from))
          if (!hidden(e.$1, e.$2)) e,
      ];
    }

    final ring = [...side(1), ...side(-1).reversed];
    final ink = Path();
    for (final (k, (i, p)) in ring.indexed) {
      final (pi, q) = k == 0 ? (i, p) : ring[k - 1];
      // Đoạn bị che dài → nhấc bút, không kẻ dây cung ngang tay.
      final gap = (i - pi).abs() > 1 && (p - q).distance > 3;
      k == 0 || gap ? ink.moveTo(p.dx, p.dy) : ink.lineTo(p.dx, p.dy);
    }
    if (!joint && ring.length > 1) {
      final p = ring.first.$2;
      ink.lineTo(p.dx, p.dy);
    }
    return (fill, ink);
  }

  /// Bán kính ống tay ở vai và ở cổ tay áo.
  (double, double) get _sleeveRadii {
    final wide = _boxy || s.top == Top.blouse;
    final r = rig.armRadius;
    return (r + (wide ? 2.2 : 1.4), r + (wide ? 1.6 : 0.7));
  }

  double _sleeveEnd(ArmRig a, ui.PathMetric m) => _longSleeve
      ? math.min(_armEnd(a, m), m.length - _cuffGap)
      : math.min(_shortSleeve, m.length * 0.6);

  /// Tay áo khác màu thân → phải thấy đường ráp vai.
  bool get _seamed => switch (s.top) {
        Top.varsity ||
        Top.knitVest ||
        Top.layeredVest ||
        Top.trackJacket =>
          true,
        _ => false,
      };

  /// Hình bao cả cánh tay (da + tay áo) cho viền sticker.
  List<Path> _armSilhouette(ArmRig a) {
    final m = _axis(a);
    final (r0, r1) = _sleeveRadii;
    return [
      _tube(m, _armEnd(a, m), rig.armRadius, rig.armRadius).$1,
      _tube(m, _sleeveEnd(a, m), r0, r1).$1,
    ];
  }

  void _sleeve(ArmRig a) {
    final m = _axis(a);
    final end = _sleeveEnd(a, m);
    final (r0, r1) = _sleeveRadii;
    final joint = a.front && !_seamed;
    final (fill, ink) = _tube(m, end, r0, r1, joint: joint);
    // Varsity tay kem, gile lộ tay sơ mi trắng.
    final color = switch (s.top) {
      Top.varsity => _cream,
      Top.uniform || Top.knitVest || Top.layeredVest => _white,
      _ => _top,
    };
    if (joint) {
      // Chồng thêm một miếng vai để che đường viền thân bên dưới.
      final sh = _o(a.shoulder);
      c
        ..save()
        ..clipPath(_torso);
      _fill(_oval(sh.dx, sh.dy, r0, r0), color);
      c.restore();
    }
    _fill(fill, color);
    c
      ..save()
      ..clipPath(fill);
    _sleeveDetails(m, end, r0);
    c.restore();
    _ink(ink, seed: 51);
  }

  /// Họa tiết chạy theo trục tay (đã cắt trong ống tay áo).
  void _sleeveDetails(ui.PathMetric m, double end, double r) {
    ui.Tangent at(double d) => m.getTangentForOffset(d)!;
    Offset side(ui.Tangent t) => Offset(-t.vector.dy, t.vector.dx);
    Path along(double off) {
      final p = Path();
      for (var i = 0; i <= 20; i++) {
        final t = at(end * i / 20);
        final q = t.position + side(t) * off;
        i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
      }
      return p;
    }

    switch (s.top) {
      case Top.puffer:
        // Đường chần phao ngang tay.
        for (var d = 5.0; d < end - 2; d += 6) {
          final t = at(d);
          final n = side(t) * (r + 1), q = t.position + t.vector * 2;
          final p0 = t.position - n, p1 = t.position + n;
          _ink(
              Path()
                ..moveTo(p0.dx, p0.dy)
                ..quadraticBezierTo(q.dx, q.dy, p1.dx, p1.dy),
              seed: 250,
              width: 1.2,
              color: _detail(_top));
        }
      case Top.layeredVest:
        for (final k in [-2.4, 0.0, 2.4]) {
          c.drawPath(along(k), _stroke(_shirtStripe, 0.8));
        }
      case Top.raglan:
        // Chấm bi so le.
        for (var k = 0; k * 3.4 + 2 < end; k++) {
          final t = at(k * 3.4 + 2);
          final q = t.position + side(t) * (k.isEven ? 2.0 : -2.0);
          _fill(_oval(q.dx, q.dy, 0.95, 0.95), _white);
        }
      case Top.trackJacket:
        // Sọc đôi trắng.
        c
          ..drawPath(along(0), _stroke(_white, 4.2))
          ..drawPath(along(0), _stroke(_top, 1.4));
      default:
        break;
    }
  }

  /// Da cánh tay — mảnh hơn bàn tay một chút để bàn tay che trọn cổ tay.
  void _armSkin(ArmRig a) {
    final m = _axis(a);
    final r = rig.armRadius - 1.1;
    final (fill, ink) = _tube(m, _armEnd(a, m), r, r);
    _fill(fill, _skin);
    _ink(ink, seed: 32);
  }

  /// Tay gập vẽ đè lên thân áo (trước đầu tóc, nên vai không lấn lên cằm).
  void _frontArms() {
    for (final a in [rig.left, rig.right]) {
      if (!a.front) continue;
      _armSkin(a);
      _sleeve(a);
      if (!a.pocket) continue;
      // Miệng túi: vạch vuông góc cẳng tay, dài hơn ống tay một chút.
      final m = _axis(a);
      final t = m.getTangentForOffset(_armEnd(a, m))!;
      final n = Offset(-t.vector.dy, t.vector.dx) * (_sleeveRadii.$2 + 0.8);
      final p0 = t.position - n, p1 = t.position + n;
      _ink(
          Path()
            ..moveTo(p0.dx, p0.dy)
            ..lineTo(p1.dx, p1.dy),
          seed: 77,
          width: 2.2);
    }
  }

  Color get _bodyColor => switch (s.top) {
        Top.uniform => _white,
        Top.raglan => const Color(0xFFE6E3E4),
        _ => _top,
      };

  // --------------------------------------------------------- Vẽ

  void draw() {
    final lean = rig.bodyLean;
    if (lean != 0) {
      c
        ..save()
        ..translate(50, 111)
        ..rotate(lean)
        ..translate(-50, -111);
    }
    if (s.sticker) _sticker();
    if (!headless) _tilted(_hairBack);
    _legs();
    _lifted(() {
      if (_has(Accessory.backpack)) {
        _shape(_packPath(), _accent, seed: 190);
      }
      _body();
    });
    _map = _legMap;
    _bottoms();
    _map = null;
    // Quần dài: tất len xỏ ngoài ống quần.
    if (_has(Accessory.legWarmers) && _longPants) _legWarmers();
    _lifted(() {
      _topWear();
      _neckWorn();
      _frontArms();
      _bodyWorn();
    });
    if (!headless) {
      _tilted(() {
        _head();
        _face();
        _hairFront();
        // Mày vẽ đè lên mái: mái dài vẫn thấy biểu cảm.
        _brows(s.expression);
        _accessories();
      });
    }
    _lifted(() {
      final (dx, dy) = rig.propShift;
      c
        ..save()
        ..translate(dx, dy);
      _prop();
      c.restore();
      _handsLayer();
    });
    if (lean != 0) c.restore();
  }

  /// Vẽ trong hệ thân trên (co nhỏ + nâng lên để chân dài ra).
  void _lifted(VoidCallback paint) {
    const k = CharacterGeometry.bodyScale;
    c
      ..save()
      ..translate(50, CharacterGeometry.shoulderY - CharacterGeometry.bodyLift)
      ..scale(k)
      ..translate(-50, -CharacterGeometry.shoulderY);
    _inkScale = 1 / k;
    paint();
    _inkScale = 1;
    c.restore();
  }

  /// Vẽ trong hệ đầu: thu nhỏ + nghiêng quanh cổ.
  void _tilted(VoidCallback paint) {
    const k = CharacterGeometry.headScale;
    final n = _o(CharacterRig.neck);
    c
      ..save()
      ..translate(n.dx, n.dy - CharacterGeometry.bodyLift)
      ..rotate(rig.headTilt)
      ..scale(k)
      ..translate(-n.dx, -n.dy);
    _inkScale = 1 / k;
    paint();
    _inkScale = 1;
    c.restore();
  }

  /// Dáng tổng (để vẽ viền sticker): phần đầu (nghiêng theo cổ) và phần thân.
  List<Path> _headSilhouette() => [
        head,
        _oval(7, 48, 7, 7),
        _oval(93, 48, 7, 7),
        ..._hairBackPaths(),
        ..._tufts(),
        if (_spills) _cap(),
        if (s.accessories.contains(Accessory.bow)) _bowPath(),
        if (s.accessories.contains(Accessory.clawClip)) _clawPath(),
        if (s.accessories.contains(Accessory.headphones)) ...[
          _headphoneBand(),
          ..._earCups(),
        ],
      ];

  List<Path> _bodySilhouette() {
    final (dx, dy) = rig.propShift;
    return [
      _torso,
      ..._armSilhouette(rig.left),
      ..._armSilhouette(rig.right),
      for (final a in [rig.left, rig.right])
        if (a.open) _openHand(_o(a.hand)),
      if (_has(Accessory.scarf)) _scarfTail(),
      if (_has(Accessory.plaidScarf)) _plaidTail(),
      if (_has(Accessory.miniBag)) _miniBagPath(),
      if (_has(Accessory.backpack)) _packPath(),
      if (_has(Accessory.denimBag)) ...[_bagPath(), _charmPath()],
      for (final p in _propSilhouette()) p.shift(Offset(dx, dy)),
    ];
  }

  List<Path> _legSilhouette() {
    final (fl, fr) = rig.feet;
    final wide = s.bottom == Bottom.widePants ||
        s.bottom == Bottom.flare ||
        _has(Accessory.legWarmers);
    return [
      for (final x in [fl, fr]) ...[
        _capsule(Offset(x, 80), Offset(x, wide ? 102 : 110), wide ? 9 : 7),
        _oval(x, 111, wide ? 11 : 10, 4.6),
      ],
      if (s.bottom == Bottom.skirt) _skirtPath.transform(_legMap),
      if (s.bottom == Bottom.aLine) _aLinePath.transform(_legMap),
      if (s.bottom == Bottom.floralMidi) _midiPath.transform(_legMap),
      if (s.bottom == Bottom.tieredSkirt) _tierPath(2).transform(_legMap),
    ];
  }

  void _sticker() {
    final white = _fillPaint(const Color(0xFFFFFFFF));
    final edge = _stroke(const Color(0xFFFFFFFF), 7);
    final shadow = _stroke(const Color(0x22000000), 7.5);
    void each(void Function(Path p) draw) {
      _tilted(() => _headSilhouette().forEach(draw));
      _legSilhouette().forEach(draw);
      _lifted(() => _bodySilhouette().forEach(draw));
    }

    each((p) => c.drawPath(p.shift(const Offset(0.6, 1.2)), shadow));
    each((p) => c
      ..drawPath(p, edge)
      ..drawPath(p, white));
  }

  // ------------------------------------------------------- Tóc sau

  List<Path> _hairBackPaths() => switch (s.hairBack) {
        // Mullet: phần gáy dài tự có dù không chọn tóc sau.
        HairBack.none => [if (s.hairFront == HairFront.wolfcut) _nape()],
        HairBack.longLayer => [
            Path.combine(
              PathOperation.union,
              _oval(50, 42, 49, 35),
              Path()
                ..moveTo(1, 42)
                ..quadraticBezierTo(-1, 74, -1, 96)
                ..quadraticBezierTo(5, 95, 9, 90)
                ..quadraticBezierTo(10, 98, 15, 102)
                ..quadraticBezierTo(20, 98, 22, 91)
                ..lineTo(78, 91)
                ..quadraticBezierTo(80, 98, 85, 102)
                ..quadraticBezierTo(90, 98, 91, 90)
                ..quadraticBezierTo(95, 95, 101, 96)
                ..quadraticBezierTo(101, 74, 99, 42)
                ..close(),
            ),
          ],
        HairBack.bob => [
            Path.combine(
              PathOperation.union,
              _oval(50, 42, 49, 35),
              Path()
                ..addRRect(
                    RRect.fromLTRBR(2, 40, 98, 72, const Radius.circular(14))),
            ),
          ],
        HairBack.long => [
            Path.combine(
              PathOperation.union,
              _oval(50, 42, 49, 35),
              Path()
                ..addRRect(
                    RRect.fromLTRBR(1, 40, 99, 94, const Radius.circular(16))),
            ),
          ],
        HairBack.ponytail => [
            Path()
              ..moveTo(78, 13)
              ..cubicTo(95, 8, 101, 26, 98, 48)
              ..cubicTo(96, 56, 93, 60, 90, 62)
              ..cubicTo(93, 48, 92, 30, 82, 24)
              ..close(),
          ],
        HairBack.halfTwin => [
            Path.combine(
              PathOperation.union,
              _oval(50, 42, 49, 35),
              Path()
                ..addRRect(
                    RRect.fromLTRBR(4, 40, 96, 92, const Radius.circular(14))),
            ),
            for (final dx in [-1.0, 1.0])
              Path()
                ..moveTo(50 + dx * 34, 12)
                ..cubicTo(50 + dx * 52, 4, 50 + dx * 60, 40, 50 + dx * 52, 80)
                ..cubicTo(50 + dx * 48, 70, 50 + dx * 42, 60, 50 + dx * 43, 44)
                ..cubicTo(50 + dx * 43, 34, 50 + dx * 40, 26, 50 + dx * 33, 22)
                ..close(),
          ],
        HairBack.twinTails => [
            _tail(left: true),
            _tail(left: false),
          ],
        HairBack.bun => [
            Path()
              ..moveTo(50, 0)
              ..cubicTo(56, 3, 61, 7, 60, 13)
              ..cubicTo(59, 19, 41, 19, 40, 13)
              ..cubicTo(39, 7, 44, 3, 50, 0)
              ..close(),
          ],
      };

  /// Lọn gáy tỉa nhọn của mullet / wolfcut.
  static Path _nape() => Path()
    ..moveTo(10, 56)
    ..quadraticBezierTo(8, 74, 1, 82)
    ..quadraticBezierTo(9, 83, 14, 79)
    ..quadraticBezierTo(14, 86, 10, 91)
    ..quadraticBezierTo(20, 90, 25, 82)
    ..lineTo(75, 82)
    ..quadraticBezierTo(80, 90, 90, 91)
    ..quadraticBezierTo(86, 86, 86, 79)
    ..quadraticBezierTo(91, 83, 99, 82)
    ..quadraticBezierTo(92, 74, 90, 56)
    ..close();

  static Path _tail({required bool left}) {
    final p = Path()
      ..moveTo(8, 50)
      ..cubicTo(-2, 56, -3, 74, 4, 86)
      ..cubicTo(8, 80, 14, 66, 13, 54)
      ..close();
    if (left) return p;
    return p.transform(_affine(-1, 1, 100, 0));
  }

  void _hairBack() {
    for (final (i, p) in _hairBackPaths().indexed) {
      _shape(p, _hair, seed: 20 + i);
    }
    if (s.hairBack == HairBack.longLayer) {
      // Vài nét lọn tỉa hai bên.
      for (final dx in [-1.0, 1.0]) {
        for (final (x, y0, y1) in const [
          (43.0, 70.0, 88.0),
          (39.0, 78.0, 95.0)
        ]) {
          _ink(
              Path()
                ..moveTo(50 + dx * x, y0)
                ..quadraticBezierTo(
                    50 + dx * (x + 2), (y0 + y1) / 2, 50 + dx * (x - 1), y1),
              seed: 28,
              width: 1.1,
              color: _detail(_hair));
        }
      }
    }
    if (s.hairBack == HairBack.halfTwin) {
      for (final x in [15.0, 85.0]) {
        _shape(_oval(x, 15, 3.6, 3.4), CharacterPainter.eraserPink,
            seed: 25, width: 1.6);
      }
    }
    if (s.hairBack == HairBack.twinTails) {
      // Dây buộc tóc.
      for (final x in [9.0, 91.0]) {
        _shape(_oval(x, 53, 3.2, 2.6), CharacterPainter.eraserPink,
            seed: 25, width: 1.6);
      }
    }
    if (s.hairBack == HairBack.ponytail) {
      // Dây buộc đuôi ngựa.
      _shape(_oval(82, 17, 3.4, 2.8), CharacterPainter.eraserPink,
          seed: 27, width: 1.6);
    }
    if (s.hairBack == HairBack.bun) {
      _ink(
          Path()
            ..moveTo(45, 8)
            ..quadraticBezierTo(50, 11, 55, 8),
          seed: 26,
          width: 1.3);
    }
  }

  // ----------------------------------------------------------- Thân

  Color get _shoeColor => Color(s.shoeColor);

  /// Mũ giày nhìn chính diện: cổ giày ôm cổ chân tại [top], xòe ra mũi.
  static Path _upper(double x, double top) => _footLine(x, top)
    ..quadraticBezierTo(x, top + 2.6, x - 6.8, top)
    ..close();

  /// Đường viền bàn chân để hở phía cổ chân.
  static Path _footLine(double x, double top) => Path()
    ..moveTo(x - 6.8, top)
    ..quadraticBezierTo(x - 6.8, (top + 109) / 2 + 1, x - 8.8, 109.6)
    ..quadraticBezierTo(x - 10, 114.4, x - 8, 114.6)
    ..lineTo(x + 8, 114.6)
    ..quadraticBezierTo(x + 10, 114.4, x + 8.8, 109.6)
    ..quadraticBezierTo(x + 6.8, (top + 109) / 2 + 1, x + 6.8, top);

  static Path _sole(double x, double top, [double half = 9.6]) => Path()
    ..addRRect(RRect.fromLTRBR(
        x - half, top, x + half, 115.2, const Radius.circular(1.6)));

  static Path _bar(double x, double y, double half, [double sag = 0]) => Path()
    ..moveTo(x - half, y)
    ..quadraticBezierTo(x, y + sag * 2, x + half, y);

  /// Độ cao cổ giày — tất luôn được kéo cao hơn mức này để ló ra.
  double get _shoeTop => switch (s.shoes) {
        Shoes.boots => 101.4,
        Shoes.highTop => 102.4,
        Shoes.platform => 103.8,
        Shoes.sneakers => 105.4,
        Shoes.basic || Shoes.loafers => 106.8,
        Shoes.maryJane ||
        Shoes.sandals ||
        Shoes.slippers ||
        Shoes.barefoot =>
          107.0,
      };

  /// Màu bàn chân lộ ra: tất nếu có đi, không thì da.
  Color get _footColor => s.socks == Socks.none ? _skin : Color(s.sockColor);

  void _sock(double x) {
    if (s.socks == Socks.none) return;
    final wanted = switch (s.socks) {
      Socks.none || Socks.ankle || Socks.frill => 102.6,
      Socks.crew || Socks.striped => 99.2,
      Socks.knee => 95.6,
      Socks.tights => 78.0,
    };
    final top = math.min(wanted, _shoeTop - 3);
    final color = Color(s.sockColor);
    final line = _detail(color);
    _shape(
        Path()
          ..addRRect(RRect.fromLTRBR(
              x - 6.2, top, x + 6.2, 111, const Radius.circular(1.6))),
        color,
        seed: 240,
        width: 2);
    switch (s.socks) {
      case Socks.striped:
        final stripe = color.computeLuminance() > 0.6 ? _heartRed : _white;
        for (final dy in [1.9, 3.9]) {
          c.drawPath(_bar(x, top + dy, 5), _stroke(stripe, 1.1));
        }
      case Socks.crew || Socks.knee:
        // Bo cổ tất.
        _ink(_bar(x, top + 2.2, 5), seed: 241, width: 0.9, color: line);
      case Socks.frill:
        final frill = Path()..moveTo(x - 7.6, top - 1);
        for (var k = 0; k < 4; k++) {
          final x0 = x - 7.6 + k * 3.8;
          frill.quadraticBezierTo(x0 + 1.9, top - 2.2, x0 + 3.8, top - 1);
        }
        frill.lineTo(x + 8.2, top + 1);
        for (var k = 0; k < 4; k++) {
          final x0 = x + 8.2 - k * 4.1;
          frill.quadraticBezierTo(x0 - 2.05, top + 3.2, x0 - 4.1, top + 1);
        }
        _shape(frill..close(), color, seed: 242, width: 1.3);
      case Socks.ankle:
        if (line != _outline) {
          _ink(_bar(x, top + 1.6, 5), seed: 241, width: 0.8, color: line);
        }
      case Socks.none || Socks.tights:
        break;
    }
  }

  /// Bàn chân không giày (nền cho sandal, dép lê, búp bê, chân trần) — liền
  /// màu với cẳng chân / tất, không có nét cắt ngang cổ chân.
  void _foot(double x) =>
      _shape(_footLine(x, _shoeTop), _footColor, seed: 230, width: 2);

  /// Quai ngang có viền.
  void _strap(double x, double y, double half, double w, Color color) {
    final p = _bar(x, y, half, 0.5);
    c
      ..drawPath(p, _stroke(_outline, w + 1.7))
      ..drawPath(p, _stroke(color, w));
  }

  void _shoe(double x) {
    final color = _shoeColor;
    final line = _detail(color);
    // Đế / dây trắng chìm trên giày trắng → chuyển sang kem / nét đậm.
    final rubber = color == _white ? const Color(0xFFEDE4DC) : _white;
    final lace = color.computeLuminance() > 0.7 ? _outline : _white;
    final top = _shoeTop;

    void upper() {
      _shape(_upper(x, top), color, seed: 232, width: 2);
      // Giày tối: viền cổ sáng để tách khỏi tất / ống chân tối.
      if (line != _outline) {
        _ink(_bar(x, top + 1.9, 5.4, 0.6), seed: 239, width: 0.8, color: line);
      }
    }

    void laces(List<double> ys) {
      for (final y in ys) {
        _ink(_bar(x, y, 2.9, 0.2), seed: 233, width: 1.2, color: lace);
      }
    }

    switch (s.shoes) {
      case Shoes.basic:
        upper();
      case Shoes.sneakers:
        upper();
        laces([108.2, 110.4]);
        _shape(_sole(x, 112.3), rubber, seed: 234, width: 1.6);
      case Shoes.highTop:
        upper();
        laces([105.2, 107.3, 109.4]);
        // Mũi cao su.
        _shape(_oval(x, 112, 5.2, 1.9), rubber, seed: 235, width: 1.1);
        _shape(_sole(x, 113), rubber, seed: 234, width: 1.4);
      case Shoes.loafers:
        upper();
        _strap(x, 110.4, 6.2, 1.3, color);
        _shape(_sole(x, 113.6, 9.2), _ink2k, seed: 234, width: 1);
      case Shoes.maryJane:
        _foot(x);
        // Thân giày khoét sâu lộ mu chân, một quai ngang.
        _shape(
            Path()
              ..moveTo(x - 8.4, 108.4)
              ..quadraticBezierTo(x - 10.2, 114.8, x - 8, 115)
              ..lineTo(x + 8, 115)
              ..quadraticBezierTo(x + 10.2, 114.8, x + 8.4, 108.4)
              ..quadraticBezierTo(x + 5.5, 112, x, 112)
              ..quadraticBezierTo(x - 5.5, 112, x - 8.4, 108.4)
              ..close(),
            color,
            seed: 232,
            width: 1.8);
        _strap(x, 108.4, 7.4, 1.5, color);
      case Shoes.platform:
        upper();
        laces([106.4, 108.4]);
        _shape(_sole(x, 110.4, 10), rubber, seed: 234, width: 1.8);
      case Shoes.boots:
        upper();
        // Nếp gập cổ chân.
        _ink(_bar(x, 108.6, 4.6, 0.7), seed: 233, width: 1.1, color: line);
        _shape(_sole(x, 113), _ink2k, seed: 234, width: 1.2);
      case Shoes.sandals:
        _foot(x);
        _shape(_sole(x, 113.4), color, seed: 234, width: 1.4);
        _strap(x, 107, 6.4, 1.4, color);
        _strap(x, 110.8, 8.2, 2.2, color);
      case Shoes.slippers:
        _foot(x);
        _shape(_sole(x, 113.4), color, seed: 234, width: 1.4);
        _shape(
            Path()
              ..moveTo(x - 9.2, 113.2)
              ..quadraticBezierTo(x - 9, 108.8, x, 108.6)
              ..quadraticBezierTo(x + 9, 108.8, x + 9.2, 113.2)
              ..close(),
            color,
            seed: 232,
            width: 1.8);
      case Shoes.barefoot:
        _foot(x);
        if (s.socks != Socks.none) break;
        for (final dx in [-4.0, 0.0, 4.0]) {
          _ink(
              Path()
                ..moveTo(x + dx, 112.4)
                ..lineTo(x + dx, 114),
              seed: 233,
              width: 1);
        }
    }
  }

  /// Chân trần: đùi hơi đầy, thon dần xuống cổ chân.
  Path _leg(double x) => (_female ? _legPath(x, 0.92) : _legPath(x, 1));

  static Path _legPath(double x, double k) => Path()
    ..moveTo(x - 6.8 * k, 78)
    ..lineTo(x + 6.8 * k, 78)
    ..quadraticBezierTo(x + 6.9 * k, 97, x + 5.5 * k, 110)
    ..lineTo(x - 5.5 * k, 110)
    ..quadraticBezierTo(x - 6.9 * k, 97, x - 6.8 * k, 78)
    ..close();

  /// Chân + giày.
  void _legs() {
    final (fl, fr) = rig.feet;
    for (final x in [fl, fr]) {
      _onFoot(x, () {
        _shape(_leg(x), _skin, seed: 30);
        _sock(x);
        _shoe(x);
      });
    }
    if (_has(Accessory.legWarmers) && !_longPants) _legWarmers();
  }

  /// Vẽ trong hệ của chân [x] (chân sau được nâng lên khi bước).
  void _onFoot(double x, VoidCallback paint) {
    final lift = x == rig.feet.$1 ? rig.backFootLift : 0.0;
    if (lift == 0) return paint();
    c
      ..save()
      ..translate(0, -lift);
    paint();
    c.restore();
  }

  void _body() {
    // Tay (tay áo dài vẽ đè ở lớp áo; tay gập vẽ sau cùng).
    for (final a in [rig.left, rig.right]) {
      if (!a.front) _armSkin(a);
    }
    _shape(_torso, _skin, seed: 34);
  }

  // ------------------------------------------------------ Quần / váy

  static final Path _skirtPath = Path()
    ..moveTo(32, 97)
    ..lineTo(68, 97)
    ..lineTo(78, 103.2)
    ..quadraticBezierTo(50, 104.8, 22, 103.2)
    ..close();

  /// Váy dài tới cổ chân.
  static final Path _midiPath = Path()
    ..moveTo(32, 97)
    ..lineTo(68, 97)
    ..quadraticBezierTo(73, 101, 76, 107)
    ..quadraticBezierTo(50, 108.8, 24, 107)
    ..quadraticBezierTo(27, 101, 32, 97)
    ..close();

  static final Path _aLinePath = Path()
    ..moveTo(32, 97)
    ..lineTo(68, 97)
    ..quadraticBezierTo(74, 99.8, 79, 103.6)
    ..quadraticBezierTo(50, 105.4, 21, 103.6)
    ..quadraticBezierTo(26, 99.8, 32, 97)
    ..close();

  bool get _longPants => s.bottom.coversLegs;

  /// Tầng bèo thứ [i] (0 = trên cùng) của váy tầng.
  static Path _tierPath(int i) {
    final y = 100.3 + i * 1.7, half = 24.0 + i * 2;
    final p = Path()
      ..moveTo(32, 97)
      ..lineTo(68, 97)
      ..lineTo(50 + half, y);
    const n = 7;
    final w = half * 2 / n;
    for (var k = 0; k < n; k++) {
      final x = 50 + half - w * k;
      p.quadraticBezierTo(x - w / 2, y + 1.9, x - w, y);
    }
    return p..close();
  }

  /// Tất len ống xếp nếp, phủ mu giày.
  void _legWarmers() {
    final (fl, fr) = rig.feet;
    // Cùng mục Tất trong bảng chọn → dùng màu tất.
    final color = Color(s.sockColor);
    final line = _detail(color);
    for (final x in [fl, fr]) {
      _onFoot(x, () {
        _shape(
            Path()
              ..moveTo(x - 7, 95)
              ..lineTo(x + 7, 95)
              ..quadraticBezierTo(x + 7.4, 101, x + 8.6, 105.6)
              ..quadraticBezierTo(x, 108.6, x - 8.6, 105.6)
              ..quadraticBezierTo(x - 7.4, 101, x - 7, 95)
              ..close(),
            color,
            seed: 191,
            width: 2);
        for (final y in [98.2, 101.2, 104.2]) {
          _ink(
              Path()
                ..moveTo(x - 6, y)
                ..quadraticBezierTo(x, y + 1.6, x + 6, y),
              seed: 192,
              width: 0.9,
              color: line);
        }
      });
    }
  }

  void _bottoms() {
    final (fl, fr) = rig.feet;
    switch (s.bottom) {
      case Bottom.pants:
        for (final x in [fl, fr]) {
          _shape(
              Path()
                ..addRRect(RRect.fromLTRBR(
                    x - 7, 96, x + 7, 109.5, const Radius.circular(3))),
              _bottom,
              seed: 40);
        }
      case Bottom.khaki:
        // Ống đứng, ly giữa, gấu lơ-vê.
        for (final x in [fl, fr]) {
          _shape(
              Path()
                ..addRRect(RRect.fromLTRBR(
                    x - 7.4, 96, x + 7.4, 109.5, const Radius.circular(1.5))),
              _bottom,
              seed: 46);
          final line = _detail(_bottom);
          _ink(
              Path()
                ..moveTo(x, 97)
                ..lineTo(x, 106),
              seed: 47,
              width: 0.9,
              color: line);
          _ink(
              Path()
                ..moveTo(x - 6.5, 106.8)
                ..lineTo(x + 6.5, 106.8),
              seed: 48,
              width: 1.1,
              color: line);
        }
      case Bottom.floralMidi:
        _shape(_midiPath, _bottom, seed: 251);
        // Hoa li ti (hệ khung — không bị kéo giãn theo váy).
        final petal = _bottom.computeLuminance() > 0.75
            ? CharacterPainter.eraserPink
            : _white;
        c
          ..save()
          ..clipPath(_midiPath.transform(_legMap));
        for (final (i, (x, y)) in const [
          (33.0, 88.5),
          (43.0, 86.5),
          (52.0, 89.5),
          (62.0, 86.8),
          (69.0, 91.5),
          (37.0, 94.5),
          (46.5, 96.0),
          (57.0, 95.0),
          (30.5, 99.5),
          (65.0, 98.8),
          (52.0, 101.2),
          (41.0, 101.0),
        ].indexed) {
          for (var k = 0; k < 5; k++) {
            final a = k * math.pi * 2 / 5 + i;
            _fill(
                _oval(
                    x + math.cos(a) * 1.25, y + math.sin(a) * 1.25, 0.95, 0.95),
                petal);
          }
          _fill(_oval(x, y, 0.75, 0.75), CharacterPainter.pencilYellow);
          _fill(_oval(x + 3, y + 1.6, 1.1, 0.6), const Color(0xFF7DA884));
        }
        c.restore();
      case Bottom.aLine:
        _shape(_aLinePath, _bottom, seed: 49);
        // Đường chỉ gấu váy.
        _ink(
            Path()
              ..moveTo(23, 102.4)
              ..quadraticBezierTo(50, 104.1, 77, 102.4),
            seed: 43,
            width: 0.9,
            color: _detail(_bottom));
      case Bottom.flare:
        for (final (x, dir) in [(fl, -1.0), (fr, 1.0)]) {
          final out = dir > 0 ? 12.0 : 8.5, inn = dir > 0 ? 8.5 : 12.0;
          _shape(
              Path()
                ..moveTo(x - 7, 95)
                ..lineTo(x + 7, 95)
                ..quadraticBezierTo(x + 5, 104, x + out, 110.5)
                ..lineTo(x - inn, 110.5)
                ..quadraticBezierTo(x - 5, 104, x - 7, 95)
                ..close(),
              _bottom,
              seed: 193);
          // Mảng bạc màu ở gối + chỉ gấu.
          _fill(_oval(x, 103, 2.6, 1.9), _white.withValues(alpha: 0.28));
          _ink(
              Path()
                ..moveTo(x - inn + 2, 109.4)
                ..lineTo(x + out - 2, 109.4),
              seed: 194,
              width: 0.9,
              color: _detail(_bottom));
        }
      case Bottom.denimShorts:
        for (final x in [fl, fr]) {
          _shape(
              Path()
                ..moveTo(x - 7.6, 96)
                ..lineTo(x + 7.6, 96)
                ..lineTo(x + 8.2, 101.9)
                ..lineTo(x - 8.2, 101.9)
                ..close(),
              _bottom,
              seed: 195);
          // Tua gấu trắng + vết rách.
          for (var k = -3; k <= 3; k++) {
            _ink(
                Path()
                  ..moveTo(x + k * 2.2, 101.5)
                  ..lineTo(x + k * 2.2 + 0.4, 102.7),
                seed: 196,
                width: 1.1,
                color: _white);
          }
          _ink(
              Path()
                ..moveTo(x - 2.5, 100.6)
                ..lineTo(x + 2.5, 100.5),
              seed: 197,
              width: 1.2,
              color: _white);
        }
      case Bottom.tieredSkirt:
        for (var i = 2; i >= 0; i--) {
          _shape(_tierPath(i), _bottom, seed: 198 + i, width: 2);
          // Vải tối: nét sáng để thấy từng tầng.
          if (_detail(_bottom) != _outline) {
            _ink(_tierPath(i),
                seed: 198 + i, width: 0.8, color: _detail(_bottom));
          }
        }
      case Bottom.shorts:
        for (final x in [fl, fr]) {
          _shape(
              Path()
                ..addRRect(RRect.fromLTRBR(
                    x - 7.5, 96, x + 7.5, 102, const Radius.circular(3))),
              _bottom,
              seed: 41);
        }
      case Bottom.widePants:
        for (final (x, dir) in [(fl, -1.0), (fr, 1.0)]) {
          _shape(
              Path()
                ..moveTo(x - 7, 95)
                ..lineTo(x + 7, 95)
                ..lineTo(x + (dir > 0 ? 12 : 9), 110.5)
                ..lineTo(x - (dir > 0 ? 9 : 12), 110.5)
                ..close(),
              _bottom,
              seed: 44);
          // Ly quần.
          _ink(
              Path()
                ..moveTo(x + dir * 1.5, 97)
                ..lineTo(x + dir * 2.5, 109),
              seed: 45,
              width: 1,
              color: _detail(_bottom));
        }
      case Bottom.skirt:
        _shape(_skirtPath, _bottom, seed: 42);
        // Nếp xếp ly.
        for (final (a, b) in const [
          (35.0, 30.0),
          (43.0, 40.0),
          (50.0, 50.0),
          (57.0, 60.0),
          (65.0, 70.0)
        ]) {
          _ink(
              Path()
                ..moveTo(a, 97)
                ..lineTo(b, 103.6),
              seed: 43,
              width: 1.1);
        }
    }
  }

  // ------------------------------------------------------------ Áo

  void _topWear() {
    final body = _bodyColor;
    if (s.top == Top.hoodie || s.top == Top.hoodieBox) {
      // Mũ trùm sau gáy.
      _shape(_oval(50, 74, 27, 7), _top, seed: 50);
    }
    for (final a in [rig.left, rig.right]) {
      if (!a.front) _sleeve(a);
    }
    _shape(_torso, body, seed: 52);
    _topDetails();
  }

  /// Họa tiết áo, cắt gọn trong thân (thân Nữ thon hơn thân Nam).
  void _topDetails() {
    c
      ..save()
      ..clipPath(_torso);
    final line = _detail(_top);

    switch (s.top) {
      case Top.tee:
        break;
      case Top.shirt:
        for (final dx in [-1.0, 1.0]) {
          _shape(
              Path()
                ..moveTo(50, 83)
                ..lineTo(50 + dx * 12, 74)
                ..lineTo(50 + dx * 4, 73)
                ..close(),
              const Color(0xFFFFFFFF),
              seed: 53,
              width: 1.6);
        }
        for (final y in [88.0, 94.0, 100.0]) {
          _fill(_oval(50, y, 1.1, 1.1), _outline);
        }
      case Top.hoodie:
        _shape(
            Path()
              ..addRRect(
                  RRect.fromLTRBR(37, 89, 63, 101, const Radius.circular(4))),
            _top,
            seed: 54,
            width: 1.6);
        for (final dx in [-5.0, 5.0]) {
          _ink(
              Path()
                ..moveTo(50 + dx, 77)
                ..lineTo(50 + dx * 1.1, 86),
              seed: 55,
              width: 1.2);
        }
      case Top.uniform:
        // Cổ thủy thủ màu [topColor] + nơ đỏ.
        _shape(
            Path()
              ..moveTo(27, 73)
              ..lineTo(73, 73)
              ..lineTo(63, 80)
              ..lineTo(50, 92)
              ..lineTo(37, 80)
              ..close(),
            _top,
            seed: 56,
            width: 1.8);
        _shape(
            Path()
              ..moveTo(50, 89)
              ..lineTo(44, 85)
              ..lineTo(44, 93)
              ..close()
              ..moveTo(50, 89)
              ..lineTo(56, 85)
              ..lineTo(56, 93)
              ..close(),
            const Color(0xFFE86A7A),
            seed: 57,
            width: 1.4);
      case Top.cardigan:
        _shape(
            Path()
              ..moveTo(42, 74)
              ..lineTo(58, 74)
              ..lineTo(50, 94)
              ..close(),
            const Color(0xFFFFFFFF),
            seed: 58,
            width: 1.6);
        _ink(
            Path()
              ..moveTo(50, 94)
              ..lineTo(50, 104),
            seed: 59,
            width: 1.4);
        for (final y in [96.0, 101.0]) {
          _fill(_oval(47.5, y, 1.1, 1.1), _outline);
        }
      case Top.blazer:
        _shirtV(94);
        // Cà vạt.
        _shape(
            Path()
              ..moveTo(48.2, 77)
              ..lineTo(51.8, 77)
              ..lineTo(53, 87)
              ..lineTo(50, 91)
              ..lineTo(47, 87)
              ..close(),
            const Color(0xFFB8505A),
            seed: 63,
            width: 1.3);
        _lapels(94, 12);
        _ink(
            Path()
              ..moveTo(50, 94)
              ..lineTo(50, 104),
            seed: 64,
            width: 1.3,
            color: line);
        for (final y in [96.5, 101.0]) {
          _fill(_oval(52.8, y, 1.1, 1.1), CharacterPainter.pencilYellow);
        }
        // Huy hiệu trường.
        _shape(_oval(66, 90, 2.6, 3), CharacterPainter.pencilYellow,
            seed: 65, width: 1.1);
      case Top.varsity:
        // Hàng cúc bấm, bo gấu kẻ sọc, ngôi sao ngực.
        _ink(
            Path()
              ..moveTo(50, 76)
              ..lineTo(50, 103),
            seed: 64,
            width: 1.3,
            color: line);
        for (final y in [82.0, 88.0, 94.0]) {
          _fill(_oval(50, y, 1.4, 1.4), _cream);
        }
        for (final y in [98.6, 101.6]) {
          c.drawPath(
              _wobble(
                  Path()
                    ..moveTo(24, y)
                    ..lineTo(76, y),
                  66),
              _stroke(_cream, 1.3));
        }
        _shape(_star(const Offset(36, 88), 4.6), CharacterPainter.pencilYellow,
            seed: 67, width: 1.2);
      case Top.leather:
        // Áo thun trắng bên trong + ve áo bản to + khóa kéo chéo.
        _shape(
            Path()
              ..moveTo(41, 72)
              ..lineTo(59, 72)
              ..lineTo(56, 103)
              ..lineTo(46, 103)
              ..close(),
            const Color(0xFFFFFFFF),
            seed: 68,
            width: 1.4);
        _lapels(89, 17);
        for (final dx in [-1.0, 1.0]) {
          // Khóa túi + đinh tán bạc.
          _ink(
              Path()
                ..moveTo(50 + dx * 13, 97)
                ..lineTo(50 + dx * 21, 93),
              seed: 69,
              width: 1.4,
              color: const Color(0xFFC9CCD4));
          _fill(_oval(50 + dx * 13, 79.5, 1, 1), const Color(0xFFC9CCD4));
        }
      case Top.cardiganWide:
        _shirtV(93);
        _ink(
            Path()
              ..moveTo(50, 93)
              ..lineTo(50, 104),
            seed: 64,
            width: 1.4,
            color: line);
        for (final y in [95.0, 100.5]) {
          _shape(_oval(46.6, y, 1.7, 1.7), _cream, seed: 65, width: 0.9);
        }
        for (final x in [24.0, 61.0]) {
          _ink(
              Path()
                ..moveTo(x, 93)
                ..lineTo(x, 100)
                ..lineTo(x + 13, 100)
                ..lineTo(x + 13, 93)
                ..close(),
              seed: 66,
              width: 1.1,
              color: line);
        }
      case Top.hoodieBox:
        // Sọc ngực sáng, túi kangaroo to, dây rút.
        _fill(Path()..addRect(const Rect.fromLTRB(10, 84, 90, 89)),
            const Color(0xB3FFFFFF));
        _ink(_torso, seed: 52);
        _ink(
            Path()
              ..moveTo(38, 93)
              ..lineTo(62, 93)
              ..lineTo(68, 101)
              ..lineTo(32, 101)
              ..close(),
            seed: 64,
            width: 1.4,
            color: line);
        for (final dx in [-5.0, 5.0]) {
          _ink(
              Path()
                ..moveTo(50 + dx, 76)
                ..lineTo(50 + dx * 1.2, 87),
              seed: 65,
              width: 1.5,
              color: _outline);
        }
      case Top.blouse:
        // Cổ tròn trắng, nơ nhỏ, hàng cúc, gấu bèo.
        for (final dx in [-1.0, 1.0]) {
          _shape(_oval(50 + dx * 8, 78, 8, 4.6), const Color(0xFFFFFFFF),
              seed: 64, width: 1.4);
        }
        _shape(
            Path()
              ..moveTo(50, 82)
              ..lineTo(44, 79)
              ..lineTo(44.5, 86)
              ..close()
              ..moveTo(50, 82)
              ..lineTo(56, 79)
              ..lineTo(55.5, 86)
              ..close(),
            const Color(0xFFB8505A),
            seed: 65,
            width: 1.2);
        for (final y in [89.0, 94.0]) {
          _fill(_oval(50, y, 1.1, 1.1), line);
        }
        final frill = Path()..moveTo(23, 98);
        for (var x = 23.0; x < 77; x += 6) {
          frill.quadraticBezierTo(x + 3, 102, x + 6, 98);
        }
        _ink(frill, seed: 66, width: 1.2, color: line);
      case Top.sweater:
        // Bo gấu áo.
        _ink(
            Path()
              ..moveTo(23, 99)
              ..lineTo(77, 99),
            seed: 60,
            width: 1.2);
        for (var x = 27.0; x < 76; x += 4.5) {
          _ink(
              Path()
                ..moveTo(x, 100)
                ..lineTo(x, 103),
              seed: 61,
              width: 0.9);
        }
        // Họa tiết trái tim nhỏ.
        _shape(_heart(50, 88, 4), const Color(0xFFF7C2CE),
            seed: 62, width: 1.2);
      case Top.trackJacket:
        // Đồng phục VN: cầu vai trắng vát chéo, viền đỏ, khóa kéo, cổ đứng.
        final yoke = Path()
          ..moveTo(10, 66)
          ..lineTo(90, 66)
          ..lineTo(90, 82)
          ..lineTo(50, 90)
          ..lineTo(10, 82)
          ..close();
        _fill(yoke, const Color(0xFFFFFFFF));
        final chevron = Path()
          ..moveTo(10, 82)
          ..lineTo(50, 90)
          ..lineTo(90, 82);
        c.drawPath(_wobble(chevron, 63), _stroke(const Color(0xFFD9606C), 2));
        _ink(
            Path()
              ..moveTo(50, 78)
              ..lineTo(50, 104),
            seed: 64,
            width: 1.4,
            color: line);
        for (final dx in [-1.0, 1.0]) {
          _shape(
              Path()
                ..moveTo(50, 81)
                ..lineTo(50 + dx * 13, 77)
                ..lineTo(50 + dx * 13, 72)
                ..lineTo(50, 72)
                ..close(),
              _top,
              seed: 65,
              width: 1.4);
        }
        // Phù hiệu trường.
        _shape(
            Path()
              ..addRRect(
                  RRect.fromLTRBR(58, 91.5, 67, 97, const Radius.circular(1))),
            const Color(0xFFFFFFFF),
            seed: 66,
            width: 1.1);
      case Top.vNeck || Top.knitVest:
        _shirtV(88);
        final v = Path()
          ..moveTo(38.5, 72)
          ..lineTo(50, 91)
          ..lineTo(61.5, 72);
        c.drawPath(_wobble(v, 63), _stroke(_cream, 1.6));
        // Vặn thừng hai bên + bo gấu.
        for (final x in [37.0, 63.0]) {
          final cable = Path()..moveTo(x, 82);
          for (var y = 82.0; y < 98; y += 4) {
            final k = ((y - 82) ~/ 4).isEven ? 2.2 : -2.2;
            cable.quadraticBezierTo(x + k, y + 2, x, y + 4);
          }
          _ink(cable, seed: 64, width: 1.1, color: line);
        }
        _ink(
            Path()
              ..moveTo(18, 99.4)
              ..lineTo(82, 99.4),
            seed: 60,
            width: 1.1,
            color: line);
        for (var x = 24.0; x < 78; x += 4.5) {
          _ink(
              Path()
                ..moveTo(x, 100.4)
                ..lineTo(x, 103),
              seed: 61,
              width: 0.9,
              color: line);
        }
      case Top.aoDai:
        // Cổ đứng, vạt chéo cài khuy, nhánh hoa trên tà.
        _shape(
            Path()
              ..addRRect(
                  RRect.fromLTRBR(41, 72, 59, 80, const Radius.circular(2))),
            _top,
            seed: 63,
            width: 1.5);
        _ink(
            Path()
              ..moveTo(50, 80)
              ..quadraticBezierTo(62, 81, 72, 91),
            seed: 64,
            width: 1.3,
            color: line);
        for (final (x, y) in const [(56.0, 81.3), (62.0, 83.8), (67.0, 87.2)]) {
          _fill(_oval(x, y, 1.1, 1.1), CharacterPainter.pencilYellow);
        }
        _ink(
            Path()
              ..moveTo(36, 107)
              ..quadraticBezierTo(37, 99, 45, 94),
            seed: 65,
            width: 1,
            color: const Color(0xFF7DA884));
        for (final (x, y, r) in const [
          (45.0, 93.5, 2.3),
          (38.5, 99.0, 2.0),
          (43.0, 102.0, 1.7),
        ]) {
          for (var k = 0; k < 5; k++) {
            final a = k * math.pi * 2 / 5;
            _fill(
                _oval(x + math.cos(a) * r * 0.75, y + math.sin(a) * r * 0.75,
                    r * 0.6, r * 0.6),
                const Color(0xFFFFFFFF));
          }
          _fill(_oval(x, y, r * 0.42, r * 0.42), CharacterPainter.pencilYellow);
        }
      case Top.raglan:
        // Thân xám, cổ bo màu tay áo, tim đỏ giữa ngực.
        for (final dx in [-1.0, 1.0]) {
          _shape(
              Path()
                ..moveTo(50 + dx * 13, 66)
                ..quadraticBezierTo(50 + dx * 18, 80, 50 + dx * 27, 89)
                ..lineTo(50 + dx * 40, 89)
                ..lineTo(50 + dx * 40, 66)
                ..close(),
              _top,
              seed: 201,
              width: 1.4);
        }
        c.drawPath(
            Path()
              ..moveTo(36, 74)
              ..quadraticBezierTo(50, 82, 64, 74),
            _stroke(_top, 2.8));
        _shape(_heart(50, 90.5, 5), _heartRed, seed: 202, width: 1.4);
      case Top.graphicTee:
        // Hình in: mặt mèo ω cười trên nền tối.
        _shape(
            Path()
              ..addRRect(RRect.fromLTRBR(
                  36.5, 81, 63.5, 98.5, const Radius.circular(2))),
            _top.computeLuminance() < 0.12 ? _cream : _ink2k,
            seed: 203,
            width: 1.2);
        final cat = Path()
          ..moveTo(42, 90)
          ..lineTo(42.5, 83)
          ..lineTo(46.5, 86)
          ..lineTo(53.5, 86)
          ..lineTo(57.5, 83)
          ..lineTo(58, 90)
          ..quadraticBezierTo(57, 96.6, 50, 96.6)
          ..quadraticBezierTo(43, 96.6, 42, 90)
          ..close();
        _shape(cat, CharacterPainter.blush, seed: 204, width: 1.1);
        for (final x in [46.5, 53.5]) {
          _fill(_oval(x, 90.2, 0.9, 1.1), _outline);
        }
        _ink(
            Path()
              ..moveTo(47.4, 92.4)
              ..quadraticBezierTo(48.7, 94.4, 50, 92.4)
              ..quadraticBezierTo(51.3, 94.4, 52.6, 92.4),
            seed: 205,
            width: 0.9);
      case Top.layerTop:
        // Áo lót lớp tối bên trong lộ ở cổ và gấu, charm sao.
        final inner = _top.computeLuminance() < 0.12 ? _cream : _ink2k;
        _shape(
            Path()
              ..moveTo(33, 66)
              ..quadraticBezierTo(34, 88, 50, 88.5)
              ..quadraticBezierTo(66, 88, 67, 66)
              ..close(),
            inner,
            seed: 206,
            width: 1.6);
        _shape(
            Path()
              ..moveTo(10, 99.5)
              ..quadraticBezierTo(50, 101.5, 90, 99.5)
              ..lineTo(90, 110)
              ..lineTo(10, 110)
              ..close(),
            inner,
            seed: 207,
            width: 1.4);
        _fill(_star(const Offset(50, 93.8), 4.2), _outline);
        _fill(
            _star(const Offset(50, 93.8), 2.7), CharacterPainter.pencilYellow);
      case Top.chunkyKnit:
        _shirtV(85);
        _ink(
            Path()
              ..moveTo(50, 85)
              ..lineTo(50, 106),
            seed: 252,
            width: 1.4,
            color: line);
        // Nẹp cổ dày + cúc to.
        for (final dx in [-1.0, 1.0]) {
          _ink(
              Path()
                ..moveTo(50 + dx * 14, 72)
                ..lineTo(50 + dx * 3.6, 86.5)
                ..lineTo(50 + dx * 3.6, 106),
              seed: 253,
              width: 1.1,
              color: line);
        }
        for (final y in [89.0, 95.0, 101.0]) {
          _fill(_oval(50, y, 1.9, 1.9), _outline);
          _fill(_oval(50, y, 1.2, 1.2), const Color(0xFFE3B98A));
        }
        // Mũi đan chữ v so le.
        for (var r = 0; r < 4; r++) {
          for (var k = 0; k < 5; k++) {
            for (final dx in [-1.0, 1.0]) {
              final x = 50 + dx * (9 + k * 5.4 + (r.isOdd ? 2.7 : 0));
              final y = 80.0 + r * 5;
              _ink(
                  Path()
                    ..moveTo(x - 1.3, y)
                    ..lineTo(x, y + 1.7)
                    ..lineTo(x + 1.3, y),
                  seed: 254,
                  width: 0.9,
                  color: line);
            }
          }
        }
        _ink(_bar(50, 100.6, 36), seed: 255, width: 1.1, color: line);
      case Top.puffer:
        // Các múi phao + khóa kéo + cổ đứng.
        for (final y in [83.5, 91.0, 98.5]) {
          for (final dx in [-1.0, 1.0]) {
            _ink(
                Path()
                  ..moveTo(50, y)
                  ..quadraticBezierTo(50 + dx * 18, y + 3.4, 50 + dx * 38, y),
                seed: 256,
                width: 1.4,
                color: line);
          }
        }
        _ink(
            Path()
              ..moveTo(50, 78)
              ..lineTo(50, 106),
            seed: 257,
            width: 1.8,
            color: line);
        for (final dx in [-1.0, 1.0]) {
          _shape(
              Path()
                ..moveTo(50, 81.5)
                ..lineTo(50 + dx * 15, 78.5)
                ..lineTo(50 + dx * 15, 70)
                ..lineTo(50, 70)
                ..close(),
              _top,
              seed: 258,
              width: 1.5);
        }
      case Top.layeredVest:
        // Sơ mi sọc lộ ở cổ và gấu, gile ngoài, nơ dây buông.
        final hem = Path()..addRect(const Rect.fromLTRB(10, 98.5, 90, 110));
        final collar = Path()
          ..moveTo(39, 70)
          ..lineTo(61, 70)
          ..lineTo(50, 87)
          ..close();
        for (final p in [hem, collar]) {
          _fill(p, _white);
          c
            ..save()
            ..clipPath(p);
          for (var x = 24.0; x < 78; x += 3) {
            c.drawLine(
                Offset(x, 66), Offset(x, 110), _stroke(_shirtStripe, 0.8));
          }
          c.restore();
          _ink(p, seed: 259, width: 1.5);
        }
        for (final y in [90.0, 95.0]) {
          _fill(_oval(50, y, 1.1, 1.1), line);
        }
        final ribbon = _top.computeLuminance() < 0.12 ? _heartRed : _ink2k;
        for (final dx in [-1.0, 1.0]) {
          _ink(
              Path()
                ..moveTo(50, 80.5)
                ..lineTo(50 + dx * 2.6, 89),
              seed: 260,
              width: 1.6,
              color: ribbon);
          _shape(
              Path()
                ..moveTo(50, 80)
                ..lineTo(50 + dx * 6, 77)
                ..lineTo(50 + dx * 6, 83)
                ..close(),
              ribbon,
              seed: 261,
              width: 1);
        }
      case Top.shortCoat:
        // Cổ bẻ to, hai hàng cúc, nắp túi.
        _ink(
            Path()
              ..moveTo(50, 84)
              ..lineTo(50, 105),
            seed: 64,
            width: 1.3,
            color: line);
        for (final dx in [-1.0, 1.0]) {
          _shape(
              Path()
                ..moveTo(50, 88)
                ..lineTo(50 + dx * 20, 82)
                ..lineTo(50 + dx * 17, 72)
                ..lineTo(50 + dx * 5, 72)
                ..close(),
              _top,
              seed: 65,
              width: 1.6);
          for (final y in [92.0, 98.5]) {
            _shape(_oval(50 + dx * 6, y, 1.9, 1.9), const Color(0xFF8A6E5A),
                seed: 66, width: 1);
          }
          _ink(
              Path()
                ..moveTo(50 + dx * 15, 95)
                ..lineTo(50 + dx * 26, 95),
              seed: 67,
              width: 1.4,
              color: line);
        }
    }
    c.restore();
  }

  // ------------------------------------------- Phụ kiện đeo trên thân

  /// Vòng cổ, dây tai nghe — nằm dưới cẳng tay gập trước ngực.
  void _neckWorn() {
    if (_has(Accessory.necklace)) {
      final string = Path()
        ..moveTo(38, 73)
        ..quadraticBezierTo(42, 87, 50, 89)
        ..quadraticBezierTo(58, 87, 62, 73);
      for (final m in string.computeMetrics()) {
        for (var d = 0.0; d <= m.length; d += 3.1) {
          final q = m.getTangentForOffset(d)!.position;
          _fill(_oval(q.dx, q.dy, 1.7, 1.7), _outline);
          _fill(_oval(q.dx, q.dy, 1, 1), _accent);
        }
      }
      _shape(_heart(50, 91.5, 2.8), _accent, seed: 213, width: 1.1);
    }
    if (_has(Accessory.earphones)) {
      _cord(Path()
        ..moveTo(33, 72)
        ..quadraticBezierTo(36, 84, 50, 90)
        ..quadraticBezierTo(64, 84, 67, 72)
        ..moveTo(50, 90)
        ..quadraticBezierTo(48, 97, 56, 99)
        ..quadraticBezierTo(62, 100, 64, 103));
      _shape(_oval(50, 90, 1.5, 1.9), _accent, seed: 214, width: 1);
    }
  }

  /// Quai ba lô, túi, khăn — nằm trên vai áo.
  void _bodyWorn() {
    if (_has(Accessory.backpack)) {
      // Hai quai ba lô.
      for (final dx in [-1.0, 1.0]) {
        _shape(
            Path()
              ..moveTo(50 + dx * 13, 70)
              ..lineTo(50 + dx * 18.5, 70)
              ..lineTo(50 + dx * 19.5, 93)
              ..lineTo(50 + dx * 14.5, 93)
              ..close(),
            _accent,
            seed: 210,
            width: 1.6);
        _ink(
            Path()
              ..moveTo(50 + dx * 17, 93.5)
              ..lineTo(50 + dx * 17.6, 101),
            seed: 211,
            width: 1.6);
      }
    }
    if (_has(Accessory.miniBag)) _miniBag();
    if (_has(Accessory.scarf)) _scarf();
    if (_has(Accessory.plaidScarf)) _plaidScarf();
    if (_has(Accessory.denimBag)) _denimBag();
  }

  /// Dây mảnh có viền để nổi trên mọi màu áo.
  void _cord(Path p) {
    c
      ..drawPath(p, _stroke(_outline, 2.3 * _inkScale))
      ..drawPath(p, _stroke(_accent, 1.1 * _inkScale));
  }

  static Path _packPath() => Path()
    ..addRRect(RRect.fromLTRBR(17, 72, 83, 101, const Radius.circular(9)));

  static Path _bagPath() => Path()
    ..moveTo(13, 91)
    ..quadraticBezierTo(25, 87.5, 38, 91)
    ..quadraticBezierTo(41, 100, 38, 106)
    ..quadraticBezierTo(25, 110, 12, 106)
    ..quadraticBezierTo(10, 98, 13, 91)
    ..close();

  static Path _charmPath() => Path()
    ..moveTo(36, 101)
    ..cubicTo(43, 103, 42.5, 113, 37.5, 117)
    ..cubicTo(32, 113, 31.5, 105, 36, 101)
    ..close();

  void _denimBag() {
    final line = _detail(_accent);
    final strap = Path()
      ..moveTo(66, 72)
      ..lineTo(36, 92);
    c
      ..drawPath(_wobble(strap, 215), _stroke(_outline, 5.6))
      ..drawPath(strap, _stroke(_accent, 2.6));
    _shape(_bagPath(), _accent, seed: 216, width: 2);
    _ink(
        Path()
          ..moveTo(13, 95.5)
          ..quadraticBezierTo(25, 99, 38, 95.5),
        seed: 217,
        width: 1.2,
        color: line);
    _shape(
        Path()
          ..addRRect(
              RRect.fromLTRBR(20, 99.5, 31, 105.5, const Radius.circular(1))),
        _accent,
        seed: 218,
        width: 1);
    // Đuôi bông sọc nâu.
    final charm = _charmPath();
    _fill(charm, const Color(0xFFE3B98A));
    c
      ..save()
      ..clipPath(charm);
    for (final y in [104.0, 108.5, 113.0]) {
      c.drawPath(
          Path()
            ..moveTo(30, y)
            ..quadraticBezierTo(37, y + 2, 45, y),
          _stroke(const Color(0xFF8A6E5A), 1.8));
    }
    c.restore();
    _ink(charm, seed: 219, width: 1.5);
  }

  // ------------------------------------------------------------ Khăn

  static Path _plaidTail() => Path()
    ..moveTo(44, 79)
    ..lineTo(55, 79)
    ..lineTo(56, 100)
    ..lineTo(43, 100)
    ..close();

  /// Khăn caro: nền kem, sọc ngang dọc theo màu phụ kiện, tua ở đuôi.
  void _plaidScarf() {
    final wrap = _capsule(const Offset(34, 77.5), const Offset(66, 77.5), 5.8);
    for (final p in [_plaidTail(), wrap]) {
      _fill(p, _cream);
      c
        ..save()
        ..clipPath(p);
      final band = _stroke(_accent.withValues(alpha: 0.6), 2);
      final hair = _stroke(_accent, 0.7);
      for (var x = 29.0; x < 74; x += 5.4) {
        c
          ..drawLine(Offset(x, 70), Offset(x, 102), band)
          ..drawLine(Offset(x + 2.7, 70), Offset(x + 2.7, 102), hair);
      }
      for (var y = 74.5; y < 102; y += 5.4) {
        c
          ..drawLine(Offset(26, y), Offset(74, y), band)
          ..drawLine(Offset(26, y + 2.7), Offset(74, y + 2.7), hair);
      }
      c.restore();
      _ink(p, seed: 262, width: 1.9);
    }
    for (var x = 44.5; x < 56; x += 2.6) {
      _ink(
          Path()
            ..moveTo(x, 100.4)
            ..lineTo(x, 102.8),
          seed: 263,
          width: 1.1);
    }
  }

  static Path _miniBagPath() => Path()
    ..addRRect(RRect.fromLTRBR(60, 90, 79, 104, const Radius.circular(3)));

  /// Túi nhỏ đeo chéo: quai từ vai trái sang hông phải.
  void _miniBag() {
    final strap = Path()
      ..moveTo(35, 72)
      ..lineTo(65, 92);
    c
      ..drawPath(_wobble(strap, 264), _stroke(_outline, 4))
      ..drawPath(strap, _stroke(_accent, 1.8));
    _shape(_miniBagPath(), _accent, seed: 265, width: 1.9);
    final line = _detail(_accent);
    _ink(
        Path()
          ..moveTo(60.5, 92)
          ..quadraticBezierTo(69.5, 101, 78.5, 92),
        seed: 266,
        width: 1.2,
        color: line);
    _fill(_oval(69.5, 97, 1.4, 1.4), CharacterPainter.pencilYellow);
  }

  static Path _scarfTail() => Path()
    ..moveTo(57, 79)
    ..lineTo(67, 78)
    ..lineTo(69, 95)
    ..lineTo(59, 96)
    ..close();

  void _scarf() {
    _shape(_scarfTail(), _accent, seed: 73, width: 1.8);
    final line = _detail(_accent);
    for (final y in [87.0, 90.5]) {
      _ink(
          Path()
            ..moveTo(58.6, y)
            ..lineTo(67.6, y - 0.6),
          seed: 74,
          width: 1.1,
          color: line);
    }
    _shape(
        _capsule(const Offset(33, 77.5), const Offset(67, 77.5), 5.4), _accent,
        seed: 75, width: 2);
    for (final x in [38.0, 50.0, 61.0]) {
      _ink(
          Path()
            ..moveTo(x, 79)
            ..lineTo(x + 2, 82),
          seed: 76,
          width: 1,
          color: line);
    }
  }

  static const Color _cream = Color(0xFFFBF3E4);

  /// Khoảng áo trắng hình chữ V giữa ngực, đáy ở [bottom].
  void _shirtV(double bottom) => _shape(
      Path()
        ..moveTo(40, 72)
        ..lineTo(60, 72)
        ..lineTo(50, bottom)
        ..close(),
      const Color(0xFFFFFFFF),
      seed: 58,
      width: 1.5);

  /// Hai ve áo khoác gặp nhau ở [bottom], xòe rộng [w].
  void _lapels(double bottom, double w) {
    for (final dx in [-1.0, 1.0]) {
      final p = Path()
        ..moveTo(50 + dx * 8, 72)
        ..lineTo(50 + dx * (w + 1), 74)
        ..lineTo(50 + dx * w, 82)
        ..lineTo(50 + dx * (w - 3.5), 83)
        ..lineTo(50 + dx * (w - 2), 86)
        ..lineTo(50 + dx * 1.5, bottom)
        ..close();
      _shape(p, _top, seed: 70, width: 1.5);
      // Nền tối: thêm nét sáng để thấy ve áo.
      final line = _detail(_top);
      if (line != _outline) _ink(p, seed: 70, width: 0.9, color: line);
    }
  }

  static Path _star(Offset o, double r) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final q = o + Offset(math.cos(a), math.sin(a)) * (i.isEven ? r : r * 0.5);
      i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    return p..close();
  }

  static Path _heart(double cx, double cy, double r) => Path()
    ..moveTo(cx, cy + r)
    ..cubicTo(cx - r * 1.6, cy - r * 0.2, cx - r * 0.6, cy - r * 1.4, cx,
        cy - r * 0.4)
    ..cubicTo(
        cx + r * 0.6, cy - r * 1.4, cx + r * 1.6, cy - r * 0.2, cx, cy + r)
    ..close();

  // ----------------------------------------------------------- Đầu

  void _head() {
    // Tai.
    for (final (x, dir) in [(7.0, 1.0), (93.0, -1.0)]) {
      _shape(_oval(x, 48, 6.5, 6.5), _skin, seed: 70);
      _ink(
          Path()
            ..addArc(
                Rect.fromCircle(center: Offset(x + dir * 0.6, 48), radius: 3),
                dir > 0 ? math.pi * 0.6 : -math.pi * 0.4,
                math.pi * 0.8),
          seed: 71,
          width: 1.1);
    }
    _shape(head, _skin, seed: 72);
  }

  // ------------------------------------------------------ Biểu cảm

  static const Offset _eyeL = Offset(33, 51);
  static const Offset _eyeR = Offset(67, 51);

  void _face() {
    final e = s.expression;
    _cheeks();
    switch (e) {
      case Expression.happy:
        _arcEyes();
      case Expression.surprised:
        _dotEyes(r: 4.4);
      case Expression.cheeky || Expression.smile:
        _dotEyes();
      case Expression.cool:
        _coolEyes();
      case Expression.focus:
        _dotEyes(r: 3.4, look: const Offset(0, 1));
      case Expression.meme:
        _squintEyes();
    }
    if (s.lashes && e != Expression.meme) _lashes();
    _mouth(e);
  }

  void _cheeks() {
    for (final x in [21.0, 79.0]) {
      // Má mềm: vài lớp oval nhạt chồng nhau (không dùng blur để phóng to
      // vẫn mịn).
      for (var k = 0; k < 4; k++) {
        _fill(_oval(x, 60, 9.5 - k * 1.3, 5.4 - k * 0.7),
            CharacterPainter.blush.withValues(alpha: 0.28));
      }
    }
  }

  void _dotEyes({double r = 3.7, Offset look = Offset.zero}) {
    for (final p in [_eyeL, _eyeR]) {
      final q = p + look;
      _fill(_oval(q.dx, q.dy, r, r * 1.05), _outline);
      // Chấm sáng.
      _fill(_oval(q.dx - r * 0.32, q.dy - r * 0.38, r * 0.32, r * 0.32),
          const Color(0xFFFFFFFF));
    }
  }

  /// Mắt cười híp ^ ^.
  void _arcEyes() {
    for (final p in [_eyeL, _eyeR]) {
      final path = Path()..moveTo(p.dx - 4, p.dy + 1.5);
      path.quadraticBezierTo(p.dx, p.dy - 4.5, p.dx + 4, p.dy + 1.5);
      _ink(path, seed: 82, width: 2.2);
    }
  }

  /// Mắt lạnh lùng: mí trên sụp ngang nửa con ngươi.
  void _coolEyes() {
    for (final (p, dir) in [(_eyeL, -1.0), (_eyeR, 1.0)]) {
      final y = p.dy - 0.8;
      c
        ..save()
        ..clipRect(Rect.fromLTRB(p.dx - 8, y, p.dx + 8, p.dy + 8));
      _fill(_oval(p.dx, p.dy, 3.9, 4.1), _outline);
      _fill(_oval(p.dx - 1.2, p.dy + 0.9, 1, 1), const Color(0xFFFFFFFF));
      c.restore();
      _ink(
          Path()
            ..moveTo(p.dx - dir * 5, y + 0.6)
            ..lineTo(p.dx + dir * 5.4, y - 0.6),
          seed: 82,
          width: 1.9);
    }
  }

  /// Mắt nhắm tịt > <.
  void _squintEyes() {
    for (final (p, dir) in [(_eyeL, 1.0), (_eyeR, -1.0)]) {
      _ink(
          Path()
            ..moveTo(p.dx - dir * 3.6, p.dy - 3.6)
            ..lineTo(p.dx + dir * 3.6, p.dy)
            ..lineTo(p.dx - dir * 3.6, p.dy + 3.6),
          seed: 82,
          width: 2.2);
    }
  }

  void _brows(Expression e) {
    // (x1, y1, x2, y2, độ cong) cho mày trái / phải.
    final (l, r) = switch (e) {
      // Mày lệch lém lỉnh — signature.
      Expression.cheeky => (
          (27.0, 41.5, 38.0, 41.5, 0.8),
          (61.0, 39.5, 71.0, 35.5, -1.2)
        ),
      Expression.surprised => (
          (27.0, 39.0, 38.0, 39.0, -2.2),
          (62.0, 39.0, 73.0, 39.0, -2.2)
        ),
      Expression.happy => (
          (27.0, 41.0, 38.0, 41.0, -1.6),
          (62.0, 41.0, 73.0, 41.0, -1.6)
        ),
      Expression.smile => (
          (27.0, 42.0, 38.0, 41.0, -1.2),
          (62.0, 41.0, 73.0, 42.0, -1.2)
        ),
      Expression.cool => (
          (26.0, 42.0, 38.5, 44.8, -0.4),
          (61.5, 44.8, 74.0, 42.0, -0.4)
        ),
      Expression.focus => (
          (27.0, 40.5, 38.0, 43.8, 0.4),
          (62.0, 43.8, 73.0, 40.5, 0.4)
        ),
      Expression.meme => (
          (26.0, 40.5, 37.0, 38.0, -1.4),
          (63.0, 38.0, 74.0, 40.5, -1.4)
        ),
    };
    for (final (x1, y1, x2, y2, bend) in [l, r]) {
      _ink(
          Path()
            ..moveTo(x1, y1)
            ..quadraticBezierTo((x1 + x2) / 2, (y1 + y2) / 2 + bend, x2, y2),
          seed: 83,
          width: 1.7);
    }
  }

  void _lashes() {
    for (final (p, dir) in [(_eyeL, -1.0), (_eyeR, 1.0)]) {
      for (var i = 0; i < 3; i++) {
        final a = p + Offset(dir * (3.0 + i * 0.4), -2.4 + i * 1.6);
        _ink(
            Path()
              ..moveTo(a.dx, a.dy)
              ..quadraticBezierTo(a.dx + dir * 1.6, a.dy - 1.2,
                  a.dx + dir * 2.8, a.dy - 0.4 - i * 0.3),
            seed: 84 + i,
            width: 0.9);
      }
    }
  }

  void _mouth(Expression e) {
    const cx = 50.0, y = 60.0;
    if (e == Expression.surprised) {
      _shape(_oval(cx, y + 1, 2.4, 2.9), const Color(0xFFB86B78),
          seed: 90, width: 1.5);
      return;
    }
    if (e == Expression.meme) {
      // ω cười há: khoang miệng hồng dưới nét ω.
      _shape(
          Path()
            ..moveTo(cx - 5, y + 1)
            ..quadraticBezierTo(cx, y + 3, cx + 5, y + 1)
            ..cubicTo(cx + 4.5, y + 9.5, cx - 4.5, y + 9.5, cx - 5, y + 1)
            ..close(),
          const Color(0xFFE58A98),
          seed: 90,
          width: 1.4);
    }
    if (e == Expression.cool) {
      // ω nhếch một bên.
      _ink(
          Path()
            ..moveTo(cx - 4.4, y + 1.2)
            ..quadraticBezierTo(cx - 2, y + 3.8, cx, y - 0.2)
            ..quadraticBezierTo(cx + 2.8, y + 3, cx + 5.4, y - 1.6),
          seed: 92,
          width: 1.6);
      return;
    }
    // Miệng ω nhỏ cân đối.
    final k = switch (e) {
      Expression.happy || Expression.meme => 1.25,
      Expression.smile => 1.45,
      Expression.focus => 0.75,
      _ => 1.0,
    };
    _ink(
        Path()
          ..moveTo(cx - 5 * k, y - 0.6)
          ..quadraticBezierTo(cx - 2.5 * k, y + 3.4 * k, cx, y - 0.2)
          ..quadraticBezierTo(cx + 2.5 * k, y + 3.4 * k, cx + 5 * k, y - 0.6),
        seed: 92,
        width: 1.6);
  }

  // ------------------------------------------------------- Tóc trước

  /// Mép chân tóc trên trán (đường đi từ trái sang phải).
  Path _hairline() => switch (s.hairFront) {
        HairFront.buzz || HairFront.spiky => Path()
          ..moveTo(4, 47)
          ..cubicTo(9, 36, 18, 31, 30, 31)
          ..cubicTo(40, 31, 45, 33.5, 50, 32.5)
          ..cubicTo(55, 33.5, 60, 31, 70, 31)
          ..cubicTo(82, 31, 91, 36, 96, 47),
        // Mái bay rẽ giữa: hai lọn cong ôm thái dương, hở trán hình chữ V.
        HairFront.curtain => Path()
          ..moveTo(4, 50)
          ..cubicTo(7, 40, 15, 34.5, 25, 34)
          ..cubicTo(36, 33.5, 45, 30, 50, 25)
          ..cubicTo(55, 30, 64, 33.5, 75, 34)
          ..cubicTo(85, 34.5, 93, 40, 96, 50),
        // Rẽ ngôi lệch: mái vuốt chéo một bên.
        HairFront.sidePart => Path()
          ..moveTo(4, 48)
          ..cubicTo(7, 37, 14, 30.5, 25, 29.5)
          ..cubicTo(44, 28.5, 64, 31, 79, 34.5)
          ..cubicTo(88, 36.5, 93, 41, 96, 49),
        HairFront.layer => Path()
          ..moveTo(4, 47)
          ..cubicTo(8, 38, 14, 33, 22, 32)
          ..lineTo(28, 36.5)
          ..lineTo(33, 32.5)
          ..lineTo(39, 37)
          ..lineTo(45, 33)
          ..lineTo(51, 38)
          ..lineTo(57, 33)
          ..lineTo(63, 37)
          ..lineTo(69, 32.5)
          ..lineTo(74, 36.5)
          ..lineTo(79, 32)
          ..cubicTo(87, 33, 92, 38, 96, 47),
        HairFront.bob => Path()
          ..moveTo(3, 68)
          ..lineTo(14, 68)
          ..cubicTo(14, 55, 15, 44, 18, 37)
          ..lineTo(82, 37)
          ..cubicTo(85, 44, 86, 55, 86, 68)
          ..lineTo(97, 68),
        // Mái bay: ngôi lệch, hai mảng mái cong phồng, đuôi mái tách lọn.
        HairFront.airy => Path()
          ..moveTo(4, 52)
          ..cubicTo(6, 42, 11, 37, 17, 40)
          ..cubicTo(26, 40, 35, 34, 39, 24)
          ..cubicTo(43, 33, 50, 38.5, 59, 39.5)
          ..quadraticBezierTo(55, 36, 55, 33)
          ..cubicTo(61, 38, 70, 41, 80, 41)
          ..quadraticBezierTo(77, 38, 77, 35.5)
          ..cubicTo(87, 38, 94, 44, 96, 53),
        // Layer rủ: rẽ giữa, hai lọn dài ôm má.
        HairFront.drape => Path()
          ..moveTo(0, 72)
          ..lineTo(13, 71)
          ..cubicTo(17, 60, 16, 48, 25, 40)
          ..cubicTo(35, 36, 45, 31, 49, 22)
          ..cubicTo(54, 31, 65, 36, 75, 40)
          ..cubicTo(84, 48, 83, 60, 87, 71)
          ..lineTo(100, 72),
        // Hime: mái cắt bằng + hai lọn má cắt ngang.
        HairFront.hime => Path()
          ..moveTo(0, 62)
          ..lineTo(18.5, 62)
          ..cubicTo(19, 53, 19.5, 45, 21, 37.5)
          ..lineTo(79, 37.5)
          ..cubicTo(80.5, 45, 81, 53, 81.5, 62)
          ..lineTo(100, 62),
        // Wolfcut: mái tỉa lởm chởm, mai dài nhọn.
        HairFront.wolfcut => Path()
          ..moveTo(0, 68)
          ..lineTo(11, 69)
          ..quadraticBezierTo(16, 62, 15.5, 54)
          ..lineTo(19.5, 58)
          ..cubicTo(19, 48, 21, 42, 25, 37)
          ..quadraticBezierTo(29, 41, 34, 42.5)
          ..quadraticBezierTo(33, 37, 36, 33)
          ..quadraticBezierTo(41, 40, 48, 42)
          ..quadraticBezierTo(47, 37, 50, 33)
          ..quadraticBezierTo(56, 40, 63, 41)
          ..quadraticBezierTo(62, 37, 65, 33)
          ..quadraticBezierTo(70, 38, 76, 39)
          ..cubicTo(80, 44, 81, 50, 80.5, 58)
          ..lineTo(84.5, 54)
          ..quadraticBezierTo(84, 62, 89, 69)
          ..lineTo(100, 68),
        // Bob lòa xòa: mái dày tỉa so le gần chạm mắt, lọn má nhọn.
        HairFront.shag => Path()
          ..moveTo(0, 66)
          ..lineTo(9, 75)
          ..quadraticBezierTo(17, 68, 17.5, 57)
          ..lineTo(21.5, 63)
          ..cubicTo(22, 54, 22, 47, 24, 41)
          ..lineTo(30, 45)
          ..lineTo(33, 38.5)
          ..lineTo(40, 45.5)
          ..lineTo(43, 38)
          ..lineTo(51, 45)
          ..lineTo(54, 37.5)
          ..lineTo(62, 44.5)
          ..lineTo(66, 38)
          ..lineTo(73, 44)
          ..lineTo(76, 40)
          ..cubicTo(78, 47, 78, 54, 78.5, 63)
          ..lineTo(82.5, 57)
          ..quadraticBezierTo(83, 68, 91, 75)
          ..lineTo(100, 66),
        // Mái thưa, hai lọn mai dài (lọn vẽ ở _tufts).
        HairFront.sideLocks => Path()
          ..moveTo(0, 52)
          ..lineTo(12, 50)
          ..cubicTo(15, 41, 22, 35, 32, 34)
          ..quadraticBezierTo(35, 38, 38, 42)
          ..quadraticBezierTo(39, 37, 42, 34)
          ..quadraticBezierTo(45, 39, 47, 43)
          ..quadraticBezierTo(48, 38, 51, 34)
          ..quadraticBezierTo(54, 38, 57, 42.5)
          ..quadraticBezierTo(58, 37, 61, 34)
          ..quadraticBezierTo(63, 37, 65, 40)
          ..quadraticBezierTo(66, 36, 68, 34)
          ..cubicTo(78, 35, 85, 41, 88, 50)
          ..lineTo(100, 52),
        HairFront.curly => Path()
          ..moveTo(4, 48)
          ..cubicTo(9, 38, 18, 32, 30, 32)
          ..lineTo(70, 32)
          ..cubicTo(82, 32, 91, 38, 96, 48),
        HairFront.thin => Path()
          ..moveTo(4, 47)
          ..cubicTo(9, 37, 18, 32, 30, 32)
          ..lineTo(39, 32.5)
          ..quadraticBezierTo(42.5, 35, 44, 38.5)
          ..quadraticBezierTo(45, 35, 47.5, 33.5)
          ..quadraticBezierTo(49.5, 36, 50.5, 39)
          ..quadraticBezierTo(51.8, 35.5, 53.5, 33.5)
          ..quadraticBezierTo(55.8, 36, 57, 38.5)
          ..quadraticBezierTo(58, 34.5, 61, 32.5)
          ..lineTo(70, 32)
          ..cubicTo(82, 32, 91, 37, 96, 47),
      };

  /// Chỏm tóc vuốt dựng nhọn nhô khỏi đỉnh đầu.
  List<Path> _tufts() => switch (s.hairFront) {
        HairFront.curly => _curls,
        HairFront.sideLocks => [
            for (final dx in [-1.0, 1.0])
              Path()
                ..moveTo(50 + dx * 46, 34)
                ..cubicTo(50 + dx * 51, 54, 50 + dx * 47, 76, 50 + dx * 39, 89)
                ..cubicTo(50 + dx * 40, 76, 50 + dx * 38, 62, 50 + dx * 35, 40)
                ..close(),
          ],
        HairFront.wolfcut => _wolfTufts,
        HairFront.spiky => _spikes,
        _ => const <Path>[],
      };

  /// Lọn xoăn tròn bồng quanh đỉnh đầu và trên trán.
  static final List<Path> _curls = [
    for (final (x, y, r) in const [
      (8.0, 36.0, 8.0),
      (14.0, 24.0, 9.5),
      (26.0, 15.0, 10.0),
      (41.0, 10.5, 10.0),
      (57.0, 10.0, 10.0),
      (73.0, 14.5, 10.0),
      (86.0, 24.0, 9.5),
      (92.0, 36.0, 8.0),
      (23.0, 32.0, 6.5),
      (35.0, 31.5, 6.5),
      (47.0, 33.0, 6.5),
      (59.0, 31.5, 6.5),
      (70.0, 32.5, 6.5),
      (80.0, 35.0, 6.0),
    ])
      _oval(x, y, r, r),
  ];

  /// Chỏm tỉa bồng của wolfcut, xòe hai bên.
  static final List<Path> _wolfTufts = [
    for (final (x, h, lean) in const [
      (30.0, 4.0, -6.0),
      (45.0, 6.5, -4.0),
      (59.0, 6.0, 5.0),
      (72.0, 3.5, 7.0),
    ])
      Path()
        ..moveTo(x - 8, 14)
        ..quadraticBezierTo(x - 3, 9 - h * 0.3, x + lean, 9 - h)
        ..quadraticBezierTo(x + 3, 9 - h * 0.2, x + 8, 14)
        ..close(),
  ];

  static final List<Path> _spikes = [
    // Chỏm to nhỏ không đều, hất chéo sang phải.
    for (final (x, h, lean) in const [
      (31.0, 6.0, 3.0),
      (43.0, 9.5, 4.5),
      (56.0, 11.0, 5.5),
      (68.0, 7.0, 5.0),
    ])
      Path()
        ..moveTo(x - 7.5, 12 + (x - 50).abs() * 0.15)
        ..quadraticBezierTo(x - 2, 10 - h * 0.45, x + lean, 10 - h)
        ..quadraticBezierTo(
            x + 3 + lean * 0.3, 9 - h * 0.25, x + 7, 12 + (x - 50).abs() * 0.15)
        ..close(),
  ];

  /// Kiểu tóc phồng ra ngoài đầu (lọn má, tóc xoăn): viền một lượt theo cả
  /// khối tóc thay vì theo đường đầu.
  bool get _spills => switch (s.hairFront) {
        HairFront.bob ||
        HairFront.hime ||
        HairFront.drape ||
        HairFront.wolfcut ||
        HairFront.shag ||
        HairFront.sideLocks ||
        HairFront.curly =>
          true,
        _ => false,
      };

  /// Khối tóc trước.
  Path _cap() {
    final above = Path.from(_hairline())
      ..lineTo(100, -5)
      ..lineTo(0, -5)
      ..close();
    final shell = _spills && s.hairFront != HairFront.curly
        ? head.transform(_affine(1.06, 1.08, 50 - 53, 44 - 47.52))
        : head;
    var cap = Path.combine(PathOperation.intersect, shell, above);
    for (final t in _tufts()) {
      cap = Path.combine(PathOperation.union, cap, t);
    }
    return cap;
  }

  void _hairFront() {
    final line = _hairline();
    final above = Path.from(line)
      ..lineTo(100, -5)
      ..lineTo(0, -5)
      ..close();
    final cap = _cap();
    final strand = _detail(_hair);
    void lock(double x0, double y0, double cx, double cy, double x1, double y1,
            {double width = 1.1}) =>
        _ink(
            Path()
              ..moveTo(x0, y0)
              ..quadraticBezierTo(cx, cy, x1, y1),
            seed: 108,
            width: width,
            color: strand);
    if (_spills) {
      _shape(cap, _hair, seed: 101);
      switch (s.hairFront) {
        case HairFront.hime:
          for (final x in [33.0, 44.0, 56.0, 67.0]) {
            lock(x, 28, x - 0.5, 32, x, 36);
          }
          lock(11, 44, 10, 52, 11, 59);
          lock(89, 44, 90, 52, 89, 59);
        case HairFront.shag:
          lock(44, 14, 38, 24, 36, 35);
          lock(52, 14, 53, 24, 50, 35);
          lock(60, 15, 66, 24, 69, 35);
          lock(27, 20, 17, 32, 14, 50);
          lock(73, 20, 83, 32, 86, 50);
        case HairFront.sideLocks:
          lock(48, 14, 43, 22, 42, 30);
          lock(55, 14, 58, 22, 58, 30);
          lock(10, 54, 10, 66, 12, 77);
          lock(90, 54, 90, 66, 88, 77);
        case HairFront.drape:
          lock(49, 22, 48, 16, 50, 11, width: 1.3);
          for (final dx in [-1.0, 1.0]) {
            lock(50 + dx * 5, 18, 50 + dx * 24, 24, 50 + dx * 34, 40);
            lock(50 + dx * 37, 44, 50 + dx * 41, 54, 50 + dx * 38, 66);
          }
        case HairFront.wolfcut:
          lock(47, 14, 40, 22, 36, 31);
          lock(54, 14, 60, 22, 65, 31);
          lock(32, 17, 20, 25, 15, 42);
          lock(68, 17, 80, 25, 85, 42);
        case HairFront.curly:
          for (final (x, y) in const [
            (20.0, 23.0),
            (34.0, 18.0),
            (50.0, 17.0),
            (66.0, 18.0),
            (80.0, 24.0),
            (42.0, 27.0),
            (59.0, 27.0),
          ]) {
            lock(x - 3.5, y, x, y - 5, x + 3, y + 0.5);
          }
        default:
          break;
      }
      return;
    }
    _fill(cap.shift(const Offset(0.2, 0.3)), _hair);
    // Viền: chân tóc + đường đầu phía trên (cắt trong vùng tóc).
    c.save();
    c.clipPath(above);
    _ink(head, seed: 72);
    c.restore();
    _ink(line, seed: 101);
    for (final t in _tufts()) {
      _ink(t, seed: 102);
    }
    switch (s.hairFront) {
      case HairFront.airy:
        lock(39, 24, 38, 17, 41, 11, width: 1.3);
        lock(44, 20, 56, 23, 67, 35);
        lock(47, 15, 68, 18, 82, 33);
        lock(34, 20, 28, 28, 18, 34);
      case HairFront.curtain:
        // Đường ngôi giữa + 2 nét lọn.
        _ink(
            Path()
              ..moveTo(50, 25)
              ..quadraticBezierTo(49.5, 18, 51, 11),
            seed: 104,
            width: 1.3,
            color: strand);
        for (final dx in [-1.0, 1.0]) {
          _ink(
              Path()
                ..moveTo(50 + dx * 4, 22)
                ..quadraticBezierTo(50 + dx * 14, 25, 50 + dx * 24, 30),
              seed: 105,
              width: 1.0,
              color: strand);
        }
      case HairFront.sidePart:
        // Ngôi lệch trái + nét vuốt chéo.
        _ink(
            Path()
              ..moveTo(30, 29.5)
              ..quadraticBezierTo(29, 20, 32, 12),
            seed: 106,
            width: 1.3,
            color: strand);
        for (final (y0, y1) in const [(17.0, 27.0), (23.0, 31.0)]) {
          _ink(
              Path()
                ..moveTo(36, y0)
                ..quadraticBezierTo(58, y0 + 1, 76, y1),
              seed: 107,
              width: 1.0,
              color: strand);
        }
      default:
        break;
    }
    if (s.hairFront == HairFront.buzz || s.hairFront == HairFront.spiky) {
      // Vài vệt tóc ngắn.
      for (final (x, y) in const [
        (30.0, 20.0),
        (44.0, 16.0),
        (60.0, 17.0),
        (72.0, 22.0)
      ]) {
        _ink(
            Path()
              ..moveTo(x, y)
              ..lineTo(x + 1.6, y + 2.4),
            seed: 103,
            width: 0.8);
      }
    }
  }

  // -------------------------------------------------------- Phụ kiện

  static Path _bowPath() => Path()
    ..moveTo(76, 15)
    ..lineTo(67, 9)
    ..quadraticBezierTo(65, 15, 67, 21)
    ..close()
    ..moveTo(76, 15)
    ..lineTo(85, 9)
    ..quadraticBezierTo(87, 15, 85, 21)
    ..close();

  void _accessories() {
    final pink = _accent;
    if (s.accessories.contains(Accessory.headphones)) _headphones();
    if (_has(Accessory.earphones)) {
      for (final dx in [-1.0, 1.0]) {
        _cord(Path()
          ..moveTo(50 + dx * 42, 51)
          ..quadraticBezierTo(50 + dx * 38, 68, 50 + dx * 22, 76));
        _shape(_oval(50 + dx * 42, 50, 2.3, 2.7), _accent,
            seed: 220, width: 1.3);
      }
    }
    if (_has(Accessory.hoops)) {
      for (final x in [7.5, 92.5]) {
        final ring = _oval(x, 60, 4, 4.8);
        c
          ..drawPath(ring, _stroke(_outline, 3.4))
          ..drawPath(ring, _stroke(_accent, 1.6));
      }
    }
    if (s.accessories.contains(Accessory.headband)) {
      final arc = Path()
        ..addArc(
            Rect.fromCenter(
                center: const Offset(50, 42), width: 82, height: 64),
            math.pi * 1.08,
            math.pi * 0.84);
      c.drawPath(_wobble(arc, 110), _stroke(_outline, 7));
      c.drawPath(arc, _stroke(pink, 4.4));
    }
    if (s.accessories.contains(Accessory.bow)) {
      _shape(_bowPath(), pink, seed: 111, width: 1.6);
      _shape(_oval(76, 15, 2.6, 2.6), pink, seed: 112, width: 1.4);
    }
    if (s.accessories.contains(Accessory.clawClip)) _clawClip();
    if (s.accessories.contains(Accessory.clip)) {
      c.save();
      c.translate(73, 30);
      c.rotate(-0.5);
      _shape(
          Path()
            ..addRRect(
                RRect.fromLTRBR(-6, -1.8, 6, 1.8, const Radius.circular(1.8))),
          pink,
          seed: 113,
          width: 1.3);
      c.restore();
    }
    if (s.accessories.contains(Accessory.thinGlasses)) _thinGlasses();
    if (s.accessories.contains(Accessory.sunglasses)) _sunglasses();
    if (s.accessories.contains(Accessory.glasses)) {
      for (final p in [_eyeL, _eyeR]) {
        final lens = _oval(p.dx, p.dy, 8, 7.6);
        _fill(lens, const Color(0x33FFFFFF));
        _ink(lens, seed: 114, width: 1.5);
        _ink(
            Path()
              ..moveTo(p.dx - 4, p.dy - 4.5)
              ..lineTo(p.dx - 2, p.dy - 5.6),
            seed: 115,
            width: 0.8);
      }
      _ink(
          Path()
            ..moveTo(41, 50)
            ..quadraticBezierTo(50, 46.5, 59, 50),
          seed: 116,
          width: 1.4);
    }
  }

  /// Kẹp càng cua kẹp bên thái dương phải.
  static Path _clawPath() => Path()
    ..moveTo(70, 22)
    ..quadraticBezierTo(74, 10, 86, 13)
    ..quadraticBezierTo(95, 18, 92, 30)
    ..lineTo(88, 25)
    ..lineTo(86.5, 30)
    ..lineTo(83, 23.5)
    ..lineTo(80.5, 28)
    ..lineTo(77.5, 21.5)
    ..lineTo(74.5, 26)
    ..close();

  void _clawClip() {
    _shape(_clawPath(), _accent, seed: 113, width: 1.7);
    _ink(
        Path()
          ..moveTo(76, 18)
          ..quadraticBezierTo(82, 14.5, 88, 19),
        seed: 114,
        width: 1.2,
        color: const Color(0xCCFFFFFF));
  }

  static Path _headphoneBand() => Path()
    ..addArc(
        Rect.fromCenter(center: const Offset(50, 47), width: 97, height: 88),
        math.pi * 1.04,
        math.pi * 0.92);

  static List<Path> _earCups() => [
        for (final x in [5.0, 95.0])
          Path()
            ..addRRect(RRect.fromRectAndRadius(
                Rect.fromCenter(center: Offset(x, 48), width: 12, height: 20),
                const Radius.circular(5.5))),
      ];

  void _headphones() {
    final band = _headphoneBand();
    c
      ..drawPath(_wobble(band, 117), _stroke(_outline, 6.4))
      ..drawPath(band, _stroke(_accent, 3));
    for (final (i, cup) in _earCups().indexed) {
      _shape(cup, _accent, seed: 118, width: 2);
      final x = i == 0 ? 7.5 : 92.5;
      _ink(
          Path()
            ..moveTo(x, 42)
            ..lineTo(x, 54),
          seed: 119,
          width: 1.1,
          color: _detail(_accent));
    }
  }

  void _thinGlasses() {
    for (final p in [_eyeL, _eyeR]) {
      final lens = Path()
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromCenter(center: p, width: 18, height: 13.5),
            const Radius.circular(5)));
      _fill(lens, const Color(0x40FFFFFF));
      _ink(lens, seed: 114, width: 1);
    }
    _ink(
        Path()
          ..moveTo(42, 50)
          ..quadraticBezierTo(50, 47, 58, 50),
        seed: 116,
        width: 1);
  }

  void _sunglasses() {
    for (final (p, dir) in [(_eyeL, -1.0), (_eyeR, 1.0)]) {
      // Mắt kính vuông bo, đuôi ngoài hơi xếch.
      final lens = Path()
        ..moveTo(p.dx - dir * 9, p.dy - 5)
        ..lineTo(p.dx + dir * 10.5, p.dy - 6.5)
        ..quadraticBezierTo(
            p.dx + dir * 11, p.dy + 6, p.dx + dir * 1, p.dy + 6.5)
        ..quadraticBezierTo(p.dx - dir * 8, p.dy + 6, p.dx - dir * 9, p.dy - 5)
        ..close();
      _shape(lens, const Color(0xFF35333B), seed: 114, width: 1.8);
      _ink(
          Path()
            ..moveTo(p.dx - 5, p.dy + 2)
            ..lineTo(p.dx, p.dy - 3.6),
          seed: 115,
          width: 1.4,
          color: const Color(0xCCFFFFFF));
      // Gọng về phía tai.
      _ink(
          Path()
            ..moveTo(p.dx + dir * 10.5, p.dy - 5)
            ..lineTo(p.dx + dir * 25, p.dy - 5.5),
          seed: 116,
          width: 1.6);
    }
    _ink(
        Path()
          ..moveTo(42, 47.5)
          ..quadraticBezierTo(50, 45, 58, 47.5),
        seed: 116,
        width: 2.2);
  }

  // ---------------------------------------------------------- Đạo cụ

  List<Path> _propSilhouette() => switch (s.prop) {
        Prop.pencil || Prop.pencilNotebook => [
            _pencilBody(),
            if (s.prop == Prop.pencilNotebook) _bookOutline(),
          ],
        Prop.ruler => [_rulerPath()],
        Prop.cup => [_cupBody()],
        Prop.highlighter => [_capsule(_markA, _markB, 4)],
        Prop.tote => [_toteBag()],
        Prop.shoppingBag => [_paperBag()],
        Prop.plush => _plushPaths(),
        Prop.phone => [_phonePath()],
        Prop.notebook => [_notebookPath()],
        Prop.memeBoard => [_boardPath()],
        Prop.none => const <Path>[],
      };

  /// Bút chì nghiêng từ (78, 106) lên (94, 60), dày 6.
  static const Offset _penA = Offset(78, 106);
  static const Offset _penB = Offset(94, 60);

  static Path _pencilBody() => _capsule(_penA, _penB, 3.2);

  void _pencil() {
    final d = _penB - _penA;
    final len = d.distance;
    final u = d / len;
    final n = Offset(-u.dy, u.dx) * 3.2;
    Path quad(double t0, double t1) {
      final a = _penA + u * (len * t0), b = _penA + u * (len * t1);
      return Path()
        ..moveTo(a.dx + n.dx, a.dy + n.dy)
        ..lineTo(b.dx + n.dx, b.dy + n.dy)
        ..lineTo(b.dx - n.dx, b.dy - n.dy)
        ..lineTo(a.dx - n.dx, a.dy - n.dy)
        ..close();
    }

    // Đầu gỗ + ngòi.
    final tip0 = _penA + u * (len * 0.14);
    final cone = Path()
      ..moveTo(tip0.dx + n.dx, tip0.dy + n.dy)
      ..lineTo(_penA.dx, _penA.dy)
      ..lineTo(tip0.dx - n.dx, tip0.dy - n.dy)
      ..close();
    _shape(cone, const Color(0xFFF1D9B5), seed: 120, width: 1.6);
    final lead = _penA + u * (len * 0.05);
    _fill(
        Path()
          ..moveTo(lead.dx + n.dx * 0.36, lead.dy + n.dy * 0.36)
          ..lineTo(_penA.dx, _penA.dy)
          ..lineTo(lead.dx - n.dx * 0.36, lead.dy - n.dy * 0.36)
          ..close(),
        _outline);
    _shape(quad(0.14, 0.8), CharacterPainter.pencilYellow,
        seed: 121, width: 1.8);
    _ink(
        Path()
          ..moveTo((_penA + u * (len * 0.16)).dx, (_penA + u * (len * 0.16)).dy)
          ..lineTo(
              (_penA + u * (len * 0.79)).dx, (_penA + u * (len * 0.79)).dy),
        seed: 122,
        width: 0.8);
    _shape(quad(0.8, 0.88), const Color(0xFFC9B7A8), seed: 123, width: 1.6);
    final top = Path.combine(
        PathOperation.intersect,
        _capsule(_penA + u * (len * 0.88), _penB, 3.2),
        _capsule(_penA, _penB, 3.2));
    _shape(top, CharacterPainter.eraserPink, seed: 124, width: 1.8);
  }

  /// Bút highlight ngắn, mập, đầu dạ vát.
  static const Offset _markA = Offset(80, 100);
  static const Offset _markB = Offset(89, 70);

  void _highlighter() {
    final d = _markB - _markA;
    final u = d / d.distance;
    const ink = Color(0xFFF9EC72);
    Path bar(double t0, double t1, double r) {
      final n = Offset(-u.dy, u.dx) * r;
      final a = _markA + d * t0, b = _markA + d * t1;
      return Path()
        ..moveTo(a.dx + n.dx, a.dy + n.dy)
        ..lineTo(b.dx + n.dx, b.dy + n.dy)
        ..lineTo(b.dx - n.dx, b.dy - n.dy)
        ..lineTo(a.dx - n.dx, a.dy - n.dy)
        ..close();
    }

    _shape(bar(0, 0.14, 1.8), ink, seed: 125, width: 1.4);
    _shape(bar(0.12, 0.3, 3), const Color(0xFFFFFFFF), seed: 126, width: 1.6);
    _shape(bar(0.3, 1, 4), ink, seed: 127, width: 2);
    _shape(bar(0.76, 1, 4), CharacterPainter.eraserPink, seed: 128, width: 1.6);
  }

  static Path _paperBag() => Path()
    ..moveTo(72, 96)
    ..lineTo(97, 96)
    ..lineTo(98.5, 117)
    ..lineTo(70.5, 117)
    ..close();

  void _shoppingBag() {
    _ink(
        Path()
          ..moveTo(78, 97)
          ..quadraticBezierTo(79, 88, 84.5, 87.5)
          ..quadraticBezierTo(90, 88, 91, 97),
        seed: 221,
        width: 1.6);
    _shape(_paperBag(), CharacterPainter.pencilYellow, seed: 222);
    // Mặt cười đỏ.
    _ink(_oval(84.5, 106.5, 5, 5), seed: 223, width: 1.3, color: _heartRed);
    for (final x in [82.8, 86.2]) {
      _fill(_oval(x, 105.2, 0.8, 1), _heartRed);
    }
    _ink(
        Path()
          ..moveTo(82, 107.6)
          ..quadraticBezierTo(84.5, 110, 87, 107.6),
        seed: 224,
        width: 1.1,
        color: _heartRed);
  }

  /// Thỏ bông ôm bên hông: 2 tai, thân, đầu.
  static List<Path> _plushPaths() => [
        _capsule(const Offset(81, 82), const Offset(79, 74), 3),
        _capsule(const Offset(89, 82), const Offset(92, 74.5), 3),
        _oval(85, 101, 8, 7),
        _oval(85, 88, 9, 7.6),
      ];

  void _plush() {
    for (final (i, p) in _plushPaths().indexed) {
      _shape(p, const Color(0xFFF7B9CB), seed: 225 + i, width: 1.9);
    }
    for (final x in [82.0, 88.5]) {
      _fill(_oval(x, 87.4, 1, 1.2), _outline);
    }
    _fill(_oval(85.2, 90.2, 2.4, 1.7), _white);
    _fill(_oval(85.2, 89.5, 0.9, 0.7), _heartRed);
  }

  static Path _phonePath() => Path()
    ..addRRect(RRect.fromLTRBR(77.5, 68, 90.5, 90, const Radius.circular(3)));

  /// Điện thoại: mặt lưng ốp hồng, cụm camera, tim nhỏ.
  void _phone() {
    _shape(_phonePath(), CharacterPainter.blush, seed: 267, width: 1.9);
    _shape(
        Path()
          ..addRRect(RRect.fromLTRBR(
              79.2, 69.8, 85.4, 76, const Radius.circular(1.6))),
        _ink2k,
        seed: 268,
        width: 0.8);
    for (final (x, y) in const [(81.0, 71.6), (83.7, 74.2)]) {
      _fill(_oval(x, y, 0.95, 0.95), _white);
    }
    _fill(_heart(84, 80, 2), _heartRed);
  }

  static Path _toteBag() => Path()
    ..moveTo(73, 97)
    ..lineTo(96, 97)
    ..lineTo(98, 111)
    ..quadraticBezierTo(98, 112.5, 96, 112.5)
    ..lineTo(73, 112.5)
    ..quadraticBezierTo(71, 112.5, 71, 111)
    ..close();

  void _tote() {
    for (final x in [78.0, 91.0]) {
      _ink(
          Path()
            ..moveTo(x, 98)
            ..quadraticBezierTo(x + (84.5 - x) * 0.3, 91, 84.5, 87),
          seed: 154,
          width: 1.8);
    }
    _shape(_toteBag(), _cream, seed: 155);
    _shape(_heart(84.5, 105, 3.2), CharacterPainter.eraserPink,
        seed: 156, width: 1.2);
  }

  static Path _bookOutline() => Path()
    ..addRRect(RRect.fromLTRBR(8, 88, 92, 109, const Radius.circular(3)));

  void _openBook() {
    // Bìa xanh dưới, 2 trang giấy cong trên — như ảnh mẫu.
    _shape(
        Path()
          ..moveTo(6, 97)
          ..lineTo(50, 101)
          ..lineTo(94, 97)
          ..lineTo(94, 108)
          ..lineTo(50, 111)
          ..lineTo(6, 108)
          ..close(),
        CharacterPainter.bookBlue,
        seed: 130);
    for (final dir in [-1.0, 1.0]) {
      final page = Path()
        ..moveTo(50, 92)
        ..quadraticBezierTo(50 + dir * 22, 85, 50 + dir * 42, 89)
        ..lineTo(50 + dir * 42, 104)
        ..quadraticBezierTo(50 + dir * 22, 100, 50, 106)
        ..close();
      _shape(page, CharacterPainter.paper, seed: 131);
      for (var k = 1; k <= 3; k++) {
        final y = 90.0 + k * 3.6;
        _ink(
            Path()
              ..moveTo(50 + dir * 6, y + 1)
              ..quadraticBezierTo(
                  50 + dir * 22, y - 5 + k * 0.4, 50 + dir * 38, y - 1),
            seed: 132 + k,
            width: 0.7);
      }
    }
  }

  static Path _rulerPath() {
    const a = Offset(72, 107), b = Offset(96, 58);
    final d = b - a;
    final u = d / d.distance;
    final n = Offset(-u.dy, u.dx) * 3.6;
    return Path()
      ..moveTo(a.dx + n.dx, a.dy + n.dy)
      ..lineTo(b.dx + n.dx, b.dy + n.dy)
      ..lineTo(b.dx - n.dx, b.dy - n.dy)
      ..lineTo(a.dx - n.dx, a.dy - n.dy)
      ..close();
  }

  void _ruler() {
    _shape(_rulerPath(), const Color(0xFFF6E3A8), seed: 140, width: 1.8);
    const a = Offset(72, 107), b = Offset(96, 58);
    final d = b - a;
    final u = d / d.distance;
    final n = Offset(-u.dy, u.dx);
    for (var k = 1; k < 12; k++) {
      final p = a + u * (d.distance * k / 12) + n * 3.6;
      final len = k.isEven ? 2.6 : 1.5;
      _ink(
          Path()
            ..moveTo(p.dx, p.dy)
            ..lineTo(p.dx - n.dx * len, p.dy - n.dy * len),
          seed: 141,
          width: 0.7);
    }
  }

  static Path _cupBody() => Path()
    ..addRRect(RRect.fromLTRBR(74, 78, 90, 95, const Radius.circular(3)));

  void _cup() {
    _shape(
        Path()
          ..addOval(Rect.fromCenter(
              center: const Offset(91, 86.5), width: 9, height: 10)),
        const Color(0x00000000),
        seed: 150,
        width: 2);
    _shape(_cupBody(), const Color(0xFFF6C6C0), seed: 151);
    _shape(_heart(82, 86.5, 2.6), const Color(0xFFFFFFFF), seed: 152, width: 1);
    for (final x in [78.0, 84.0]) {
      _ink(
          Path()
            ..moveTo(x, 75)
            ..cubicTo(x - 2, 72, x + 2, 70, x, 67),
          seed: 153,
          width: 1.1);
    }
  }

  static Path _notebookPath() => Path()
    ..addRRect(RRect.fromLTRBR(34, 79, 66, 104, const Radius.circular(2.5)));

  void _notebook() {
    _shape(_notebookPath(), CharacterPainter.bookBlue, seed: 160);
    _shape(
        Path()
          ..addRRect(
              RRect.fromLTRBR(41, 84, 61, 91, const Radius.circular(1.5))),
        CharacterPainter.paper,
        seed: 161,
        width: 1.2);
    for (var y = 82.0; y < 103; y += 4) {
      _shape(_oval(34, y, 1.3, 1.3), const Color(0xFFFFFFFF),
          seed: 162, width: 0.8);
    }
  }

  static Path _boardPath() {
    final (x, y, w, h) = CharacterGeometry.memeBoard;
    return Path()
      ..addRRect(RRect.fromLTRBR(x, y, x + w, y + h, const Radius.circular(3)));
  }

  void _memeBoard() {
    _shape(_boardPath(), CharacterPainter.paper, seed: 170);
    final text = s.memeText.trim();
    if (text.isEmpty) return;
    final (x, y, w, h) = CharacterGeometry.memeTextBody;
    final (family, fallback) = ElementRenderer.fontFamilyOf(TextFont.hand);
    TextPainter build(double fs) => TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontSize: fs,
              color: _outline,
              fontFamily: family,
              fontFamilyFallback: fallback,
              fontWeight: FontWeight.w700,
              height: 1.05,
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          maxLines: 2,
          ellipsis: '…',
        )..layout(maxWidth: w);
    var fs = h * 0.42;
    var tp = build(fs);
    while ((tp.height > h || tp.didExceedMaxLines) && fs > 4) {
      fs *= 0.88;
      tp = build(fs);
    }
    void paintText() {
      // Lật ngang: chữ phải đọc xuôi → lật ngược lại quanh tâm bảng.
      if (s.flip) {
        c
          ..save()
          ..translate(x + w / 2, 0)
          ..scale(-1, 1)
          ..translate(-(x + w / 2), 0);
      }
      tp.paint(c, Offset(x + (w - tp.width) / 2, y + (h - tp.height) / 2));
      if (s.flip) c.restore();
    }

    paintText();
  }

  void _prop() {
    switch (s.prop) {
      case Prop.none:
        break;
      case Prop.pencil:
        _pencil();
      case Prop.pencilNotebook:
        _openBook();
        _pencil();
      case Prop.ruler:
        _ruler();
      case Prop.cup:
        _cup();
      case Prop.notebook:
        _notebook();
      case Prop.memeBoard:
        _memeBoard();
      case Prop.highlighter:
        _highlighter();
      case Prop.tote:
        _tote();
      case Prop.shoppingBag:
        _shoppingBag();
      case Prop.plush:
        _plush();
      case Prop.phone:
        _phone();
    }
  }

  /// Bàn tay vẽ sau cùng: đè lên đạo cụ như đang cầm.
  void _handsLayer() {
    for (final a in [rig.left, rig.right]) {
      if (a.pocket) continue;
      final p = _o(a.hand);
      if (a.open) {
        _shape(_openHand(p), _skin, seed: 181, width: 1.8);
      } else {
        _shape(_oval(p.dx, p.dy, 4.4, 4.2), _skin, seed: 180, width: 2);
      }
    }
  }

  /// Bàn tay xòe: 4 ngón + ngón cái hướng về phía mặt.
  static Path _openHand(Offset p) {
    var hand = _oval(p.dx, p.dy, 4.6, 4.4);
    for (final (deg, len) in const [
      (-152.0, 8.0),
      (-118.0, 9.4),
      (-84.0, 9.6),
      (-50.0, 8.6),
      (4.0, 7.2),
    ]) {
      final tip = p + Offset.fromDirection(deg * math.pi / 180, len);
      hand = Path.combine(PathOperation.union, hand, _capsule(p, tip, 1.8));
    }
    return hand;
  }
}
