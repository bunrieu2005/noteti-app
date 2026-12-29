import '../../algebra/algebra_catalog.dart';
import 'analytic.dart';
import 'basic.dart';
import 'figure.dart';
import 'plane.dart';
import 'solids.dart';

/// Các nhóm (tab) nhánh Hình học của bảng "Toán" — "Hình cơ bản" đứng đầu.
///
/// Tên enum không được lưu trong file (.noteti chỉ lưu id mẫu) nên đổi thứ
/// tự / tên hiển thị thoải mái.
enum StampGroup {
  /// Hình phẳng trơn không nhãn: chọn xong kéo vẽ trực tiếp trên trang.
  basic('Hình cơ bản'),
  pyramid('Chóp & Tứ diện'),
  prism('Lăng trụ & Hộp'),
  revolution('Khối tròn xoay'),
  plane('Phẳng & Conic'),

  /// Trước là "Tọa độ & Giải tích"; phần Giải tích / Tập hợp / Xác suất đã
  /// chuyển sang nhánh Đại số ([StampDef.algebra]).
  analytic('Vectơ & Tọa độ');

  const StampGroup(this.title);

  final String title;
}

/// Một mẫu hình trong thư viện.
///
/// [id] được lưu trong file .noteti — KHÔNG đổi id của mẫu đã phát hành.
class StampDef {
  const StampDef(
    this.id,
    this.name,
    this.group,
    this._build, {
    this.basic = false,
    this.keywords = '',
    this.lockAspect = false,
    this.shiftAspect,
    this.algebra,
    this.hidden = false,
  });

  final String id;
  final String name;
  final StampGroup group;

  /// Hình cơ bản (câu hỏi nhận biết) — xếp hàng đầu trong tab.
  final bool basic;

  /// Từ khóa tìm kiếm thêm (ký hiệu, tên gọi khác).
  final String keywords;

  /// Kéo vẽ (nhóm Hình cơ bản): luôn giữ tỉ lệ thiết kế (hình vuông, tròn,
  /// tam giác đều, đa giác đều).
  final bool lockAspect;

  /// Kéo vẽ + giữ Shift: ép về tỉ lệ rộng / cao này (null = tỉ lệ thiết kế),
  /// vd chữ nhật → vuông, elip → tròn, tam giác cân → đều.
  final double? shiftAspect;

  /// Mẫu tĩnh thuộc nhánh Đại số (hiện ở tab này thay cho [group]).
  final AlgebraTab? algebra;

  /// Đã có bản tương tác thay thế → ẩn khỏi bảng chọn / tìm kiếm, nhưng vẫn
  /// giữ để file cũ có mẫu này mở ra bình thường.
  final bool hidden;

  /// Tên nhóm hiển thị (tab Đại số hoặc Hình học).
  String get sectionTitle => algebra?.title ?? group.title;

  /// Mẫu kéo vẽ trực tiếp trên trang (thay vì chèn giữa màn hình).
  bool get drawable => group == StampGroup.basic;

  /// Tỉ lệ rộng / cao khi kéo vẽ: null = tự do.
  double? dragAspect({required bool shift}) => lockAspect
      ? figure.aspect
      : (shift ? shiftAspect ?? figure.aspect : null);
  final StampFigure Function() _build;

  static final Map<String, StampFigure> _figures = <String, StampFigure>{};

  /// Hình đã dựng (dựng 1 lần, dùng chung cho mọi phần tử cùng mẫu).
  StampFigure get figure => _figures[id] ??= _build();
}

/// Danh mục mẫu hình + tìm kiếm.
abstract final class StampCatalog {
  static const List<StampDef> all = <StampDef>[
    // ----------------------------------------- Nhóm 0: Hình cơ bản
    StampDef('basic-square', 'Hình vuông', StampGroup.basic, basicSquare,
        basic: true, lockAspect: true),
    StampDef(
        'basic-rectangle', 'Hình chữ nhật', StampGroup.basic, basicRectangle,
        basic: true, shiftAspect: 1),
    StampDef('basic-circle', 'Hình tròn', StampGroup.basic, basicCircle,
        basic: true, lockAspect: true, keywords: 'đường tròn'),
    StampDef('basic-ellipse', 'Hình elip', StampGroup.basic, basicEllipse,
        basic: true, shiftAspect: 1, keywords: 'ellipse bầu dục'),
    StampDef(
        'basic-triangle', 'Tam giác thường', StampGroup.basic, basicTriangle,
        basic: true),
    StampDef('basic-triangle-right', 'Tam giác vuông', StampGroup.basic,
        basicRightTriangle,
        basic: true, shiftAspect: 1),
    StampDef('basic-triangle-isosceles', 'Tam giác cân', StampGroup.basic,
        basicIsoscelesTriangle,
        basic: true, shiftAspect: 1.1547005383792515),
    StampDef('basic-triangle-equilateral', 'Tam giác đều', StampGroup.basic,
        basicEquilateralTriangle,
        basic: true, lockAspect: true),
    StampDef('basic-trapezoid', 'Hình thang thường', StampGroup.basic,
        basicTrapezoid,
        basic: true),
    StampDef('basic-trapezoid-isosceles', 'Hình thang cân', StampGroup.basic,
        basicIsoscelesTrapezoid,
        basic: true),
    StampDef('basic-trapezoid-right', 'Hình thang vuông', StampGroup.basic,
        basicRightTrapezoid,
        basic: true),
    StampDef('basic-parallelogram', 'Hình bình hành', StampGroup.basic,
        basicParallelogram,
        basic: true),
    StampDef('basic-rhombus', 'Hình thoi', StampGroup.basic, basicRhombus,
        basic: true),
    StampDef('basic-pentagon', 'Ngũ giác đều', StampGroup.basic, basicPentagon,
        basic: true, lockAspect: true),
    StampDef('basic-hexagon', 'Lục giác đều', StampGroup.basic, basicHexagon,
        basic: true, lockAspect: true),

    // ----------------------------------------- Nhóm 1: Chóp & Tứ diện
    StampDef('tetra', 'Tứ diện thường (trơn)', StampGroup.pyramid, tetraPlain,
        basic: true, keywords: 'ABCD khung'),
    StampDef(
        'pyr3', 'Chóp tam giác trơn S.ABC', StampGroup.pyramid, pyramid3Plain,
        basic: true),
    StampDef(
        'pyr4', 'Chóp tứ giác trơn S.ABCD', StampGroup.pyramid, pyramid4Plain,
        basic: true),
    StampDef('pyr3-height', 'Chóp tam giác có đường cao SH', StampGroup.pyramid,
        pyramid3Height,
        keywords: 'thường vuông góc'),
    StampDef('pyr3-regular', 'Chóp tam giác đều S.ABC', StampGroup.pyramid,
        pyramid3Regular,
        keywords: 'trung điểm M trung tuyến trọng tâm SH vuông góc'),
    StampDef('tetra-right', 'Tứ diện vuông tại O (OA, OB, OC đôi một ⊥)',
        StampGroup.pyramid, tetraRightAtO,
        keywords: 'OABC góc vuông tam diện'),
    StampDef('pyr4-parallelogram', 'Chóp S.ABCD đáy hình bình hành',
        StampGroup.pyramid, pyramid4Parallelogram,
        keywords: 'thường giao điểm hai đường chéo O SO'),
    StampDef('pyr4-regular', 'Chóp tứ giác đều S.ABCD', StampGroup.pyramid,
        pyramid4Regular,
        keywords: 'SO vuông góc trung điểm M BC đường chéo'),
    StampDef('pyr3-sa', 'Chóp S.ABC có SA ⊥ (ABC)', StampGroup.pyramid,
        pyramid3SaPerp,
        keywords: 'cạnh bên vuông góc đáy tam giác'),
    StampDef('pyr4-sa-square', 'Chóp S.ABCD, SA ⊥ đáy hình vuông',
        StampGroup.pyramid, pyramid4SaPerpSquare,
        keywords: 'cạnh bên vuông góc'),
    StampDef('pyr4-sa-rect', 'Chóp S.ABCD, SA ⊥ đáy hình chữ nhật',
        StampGroup.pyramid, pyramid4SaPerpRect,
        keywords: 'cạnh bên vuông góc'),
    StampDef('pyr4-sa-trapezoid', 'Chóp S.ABCD, SA ⊥ đáy hình thang vuông',
        StampGroup.pyramid, pyramid4SaPerpTrapezoid,
        keywords: 'cạnh bên vuông góc vuông tại A B'),
    StampDef('frustum3', 'Chóp cụt tam giác đều', StampGroup.pyramid, frustum3,
        keywords: "ABC.A'B'C' OO'"),
    StampDef('frustum4', 'Chóp cụt tứ giác đều', StampGroup.pyramid, frustum4,
        keywords: "ABCD.A'B'C'D' OO'"),

    // ----------------------------------------- Nhóm 2: Lăng trụ & Hộp
    StampDef('prism3', 'Lăng trụ tam giác trơn', StampGroup.prism, prism3Plain,
        basic: true, keywords: "ABC.A'B'C'"),
    StampDef('box', 'Hình hộp chữ nhật trơn', StampGroup.prism, boxPlain,
        basic: true, keywords: "ABCD.A'B'C'D'"),
    StampDef('cube', 'Hình lập phương trơn', StampGroup.prism, cubePlain,
        basic: true, keywords: "ABCD.A'B'C'D'"),
    StampDef('prism3-right', "Lăng trụ đứng tam giác ABC.A'B'C'",
        StampGroup.prism, prism3Right,
        keywords: 'góc vuông cạnh bên vuông góc đáy'),
    StampDef('prism3-oblique', "Lăng trụ xiên tam giác có đường cao A'H",
        StampGroup.prism, prism3Oblique,
        keywords: "ABC.A'B'C' hình chiếu"),
    StampDef('box-diagonals', 'Hình hộp chữ nhật + 2 đường chéo chính',
        StampGroup.prism, boxDiagonals,
        keywords: "AC' BD' ABCD.A'B'C'D'"),
    StampDef('cube-diagonals', 'Hình lập phương + đường chéo mặt',
        StampGroup.prism, cubeFaceDiagonals,
        keywords: "A'C' AB' cạnh bằng nhau ABCD.A'B'C'D'"),

    // ----------------------------------------- Nhóm 3: Khối tròn xoay
    StampDef('cone', 'Hình nón trơn', StampGroup.revolution, conePlain,
        basic: true),
    StampDef('cylinder', 'Hình trụ trơn', StampGroup.revolution, cylinderPlain,
        basic: true),
    StampDef('sphere', 'Hình cầu trơn', StampGroup.revolution, spherePlain,
        basic: true, keywords: 'mặt cầu'),
    StampDef('hemisphere', 'Nửa mặt cầu (bán cầu)', StampGroup.revolution,
        hemisphere,
        basic: true),
    StampDef('cone-detail', 'Hình nón: đường cao SO, r, l',
        StampGroup.revolution, coneDetail,
        keywords: 'đường sinh bán kính góc vuông h'),
    StampDef('frustum-cone', 'Hình nón cụt (h, r₁, r₂)', StampGroup.revolution,
        frustumCone,
        keywords: 'r1 r2 chiều cao'),
    StampDef(
        'cylinder-detail',
        "Hình trụ: trục OO' = h, r, thiết diện qua trục",
        StampGroup.revolution,
        cylinderDetail,
        keywords: 'mặt cắt chữ nhật bán kính'),
    StampDef('sphere-detail', 'Mặt cầu: tâm O, bán kính R',
        StampGroup.revolution, sphereDetail,
        keywords: 'hình cầu đường tròn lớn xích đạo'),
    StampDef('sphere-section', 'Mặt cầu + thiết diện phẳng (OH = d, r)',
        StampGroup.revolution, sphereSection,
        keywords: 'hình cầu đường tròn giao tuyến khoảng cách'),

    // ------------- Nhóm Vectơ & Tọa độ (+ mẫu tĩnh đã chuyển sang Đại số)
    StampDef('numline-open', 'Trục số: khoảng (a; b)', StampGroup.analytic,
        numberLineOpen,
        algebra: AlgebraTab.setsTrig,
        basic: true,
        keywords: 'bất phương trình nghiệm ngoặc tròn gạch bỏ'),
    StampDef('numline-closed', 'Trục số: đoạn [a; b]', StampGroup.analytic,
        numberLineClosed,
        algebra: AlgebraTab.setsTrig,
        basic: true,
        keywords: 'bất phương trình nghiệm ngoặc vuông gạch bỏ'),
    StampDef('numline-halfopen', 'Trục số: nửa khoảng [a; b)',
        StampGroup.analytic, numberLineHalfOpen,
        algebra: AlgebraTab.setsTrig,
        basic: true,
        keywords: 'bất phương trình nghiệm gạch bỏ'),
    StampDef('numline-ray', 'Trục số: nửa khoảng (−∞; a]', StampGroup.analytic,
        numberLineRay,
        algebra: AlgebraTab.setsTrig,
        basic: true,
        keywords: 'bất phương trình nghiệm vô cực gạch bỏ'),
    // Thay bằng Sơ đồ Venn tương tác (tab Xác suất & Tổ hợp).
    StampDef('venn2', 'Sơ đồ Venn 2 tập hợp A, B', StampGroup.analytic, venn2,
        algebra: AlgebraTab.probability,
        hidden: true,
        basic: true,
        keywords: 'tập hợp giao hợp xác suất biến cố'),
    StampDef(
        'sign-table', 'Bảng xét dấu x | f(x)', StampGroup.analytic, signTable,
        algebra: AlgebraTab.functions,
        basic: true,
        keywords: 'dấu nhị thức tam thức'),
    StampDef(
        'axes-oxy', 'Hệ trục Oxy đơn giản', StampGroup.analytic, axesSimple,
        basic: true, keywords: 'tọa độ mặt phẳng'),
    StampDef('vector-ab', 'Vectơ AB (điểm đầu, điểm cuối, độ dài)',
        StampGroup.analytic, vectorAB,
        basic: true, keywords: 'vecto mũi tên'),
    StampDef('vector-sum', 'Hai vectơ chung gốc — quy tắc hình bình hành',
        StampGroup.analytic, vectorSum,
        basic: true, keywords: 'vecto tổng cộng'),
    StampDef('axes-oxy-full', 'Hệ trục Oxy đầy đủ (lưới, vạch chia)',
        StampGroup.analytic, axesFull,
        keywords: 'tọa độ đồ thị lưới'),
    StampDef('axes-oxyz', 'Hệ trục tọa độ không gian Oxyz', StampGroup.analytic,
        axesOxyz,
        keywords: 'tọa độ không gian 3D'),
    StampDef(
        'trig-circle', 'Đường tròn lượng giác', StampGroup.analytic, trigCircle,
        algebra: AlgebraTab.setsTrig,
        keywords: 'cos sin góc đặc biệt pi radian'),
    StampDef('variation-table', "Bảng biến thiên x | y' | y",
        StampGroup.analytic, variationTable,
        algebra: AlgebraTab.functions,
        keywords: 'cực đại cực tiểu đạo hàm đồng biến nghịch biến'),
    // Thay bằng Sơ đồ cây xác suất & Bayes tương tác.
    StampDef(
        'prob-tree', 'Sơ đồ cây xác suất', StampGroup.analytic, probabilityTree,
        algebra: AlgebraTab.probability,
        hidden: true,
        keywords: 'biến cố nhánh xác suất có điều kiện'),

    // ----------------------------------------- Nhóm 5: Phẳng & Conic
    StampDef('segment', 'Đoạn thẳng AB có trung điểm M', StampGroup.plane,
        segmentMidpoint,
        basic: true, keywords: 'vạch chia bằng nhau'),
    StampDef('lines-parallel', 'Hai đường thẳng song song', StampGroup.plane,
        parallelLines,
        basic: true),
    StampDef('lines-intersect', 'Hai đường thẳng cắt nhau', StampGroup.plane,
        intersectingLines,
        basic: true),
    StampDef('lines-perp', 'Hai đường thẳng vuông góc', StampGroup.plane,
        perpendicularLines,
        basic: true),
    StampDef('angle-acute', 'Góc nhọn xOy', StampGroup.plane, angleAcute,
        basic: true),
    StampDef('angle-right', 'Góc vuông xOy', StampGroup.plane, angleRight,
        basic: true),
    StampDef('angle-obtuse', 'Góc tù xOy', StampGroup.plane, angleObtuse,
        basic: true),
    StampDef('triangle', 'Tam giác thường ABC', StampGroup.plane, trianglePlain,
        basic: true),
    StampDef('square', 'Hình vuông ABCD', StampGroup.plane, squarePlain,
        basic: true),
    StampDef(
        'rectangle', 'Hình chữ nhật ABCD', StampGroup.plane, rectanglePlain,
        basic: true),
    StampDef('circle', 'Đường tròn trơn (O)', StampGroup.plane, circlePlain,
        basic: true),
    StampDef('sector', 'Hình quạt tròn (cung AB)', StampGroup.plane, sector,
        basic: true, keywords: 'cung tròn'),
    StampDef('pentagon', 'Ngũ giác đều', StampGroup.plane, pentagonRegular,
        basic: true),
    StampDef('circle-detail', 'Đường tròn: tâm O, đường kính AB, dây CD',
        StampGroup.plane, circleDetail,
        keywords: 'bán kính R khoảng cách OH dây cung'),
    StampDef('circle-tangents', 'Đường tròn + 2 tiếp tuyến MA, MB',
        StampGroup.plane, circleTangents,
        keywords: 'tiếp tuyến cắt nhau góc vuông'),
    StampDef('triangle-right', 'Tam giác vuông + đường cao AH',
        StampGroup.plane, triangleRight,
        keywords: 'góc vuông hệ thức lượng'),
    StampDef('triangle-isosceles', 'Tam giác cân + đường cao', StampGroup.plane,
        triangleIsosceles,
        keywords: 'vạch bằng nhau AH'),
    StampDef('triangle-equilateral', 'Tam giác đều, tâm G', StampGroup.plane,
        triangleEquilateral,
        keywords: 'trọng tâm trung tuyến O'),
    StampDef(
        'parallelogram', 'Hình bình hành ABCD', StampGroup.plane, parallelogram,
        keywords: 'đường chéo O'),
    StampDef('rhombus', 'Hình thoi (2 đường chéo ⊥)', StampGroup.plane, rhombus,
        keywords: 'đường chéo vuông góc'),
    StampDef('trapezoid-isosceles', 'Hình thang cân', StampGroup.plane,
        trapezoidIsosceles),
    StampDef('trapezoid-right', 'Hình thang vuông', StampGroup.plane,
        trapezoidRight),
    StampDef('hexagon', 'Lục giác đều', StampGroup.plane, hexagonRegular),
    StampDef(
        'ellipse', 'Elip (F₁, F₂, trục 2a, 2b)', StampGroup.plane, ellipseConic,
        keywords: 'conic tiêu điểm F1 F2 trục lớn trục bé'),
    StampDef('hyperbola', 'Hypebol (tiệm cận, F₁, F₂)', StampGroup.plane,
        hyperbolaConic,
        keywords: 'hyperbol conic tiêu điểm F1 F2 tiệm cận'),
    StampDef('parabola', 'Parabol y² = 2px (F, đường chuẩn)', StampGroup.plane,
        parabolaConic,
        keywords: 'conic tiêu điểm đường chuẩn y2'),
  ];

  static final Map<String, StampDef> _byId = {for (final d in all) d.id: d};

  static StampDef? byId(String id) => _byId[id];

  /// Mẫu hiện trong bảng chọn (bỏ mẫu ẩn).
  static Iterable<StampDef> get visible => all.where((d) => !d.hidden);

  /// Mẫu của tab Hình học [group] (trừ mẫu đã chuyển sang Đại số): hình cơ
  /// bản trước, giữ thứ tự khai báo.
  static List<StampDef> inGroup(StampGroup group) {
    final defs =
        visible.where((d) => d.group == group && d.algebra == null).toList();
    return [...defs.where((d) => d.basic), ...defs.where((d) => !d.basic)];
  }

  /// Mẫu tĩnh của tab Đại số [tab].
  static List<StampDef> inAlgebra(AlgebraTab tab) => [
        for (final d in visible)
          if (d.algebra == tab) d
      ];

  /// Lọc theo tên / từ khóa / tên nhóm / "cơ bản" — mọi từ trong [query]
  /// đều phải khớp.
  ///
  /// Gõ có dấu → so khớp đúng dấu ("trơn" không khớp "tròn"); gõ không dấu
  /// → so khớp bỏ dấu ("tron" khớp cả hai).
  static List<StampDef> search(String query) {
    final words = query.toLowerCase().split(RegExp(r'\s+'))
      ..removeWhere((w) => w.isEmpty);
    if (words.isEmpty) return visible.toList();
    return [
      for (final d in visible)
        if (words.every((w) => _matches(d, w))) d,
    ];
  }

  static bool _matches(StampDef d, String word) {
    final hay = '${d.name} ${d.keywords} ${d.sectionTitle} '
            '${d.algebra == null ? 'hình học' : 'đại số'} '
            '${d.basic ? 'cơ bản' : 'chi tiết'}'
        .toLowerCase();
    if (hay.contains(word)) return true;
    final folded = foldVietnamese(word);
    // Chỉ so khớp bỏ dấu khi người dùng gõ không dấu.
    return folded == word && foldVietnamese(hay).contains(word);
  }
}

const String _from = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡ'
    'ùúụủũưừứựửữỳýỵỷỹđ';
const String _to = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooo'
    'uuuuuuuuuuuyyyyyd';

/// Bỏ dấu tiếng Việt (chữ thường): "Hình trơn" → "hinh tron".
String foldVietnamese(String s) {
  final out = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final ch = String.fromCharCode(r);
    final i = _from.indexOf(ch);
    out.write(i < 0 ? ch : _to[i]);
  }
  return out.toString();
}
