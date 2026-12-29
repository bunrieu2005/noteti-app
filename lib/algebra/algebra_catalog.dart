/// Danh mục nhánh Đại số của bảng "Toán": 3 tab con, mỗi tab gồm công cụ
/// tương tác, thẻ công thức, máy tính nhanh (+ các mẫu hình tĩnh cũ gắn
/// [AlgebraTab] trong StampCatalog).
library;

import '../geometry/math_stamps/catalog.dart' show foldVietnamese;

enum AlgebraTab {
  probability('Xác suất & Tổ hợp'),
  functions('Hàm số & Đồ thị'),
  setsTrig('Tập hợp, Lượng giác & Công thức');

  const AlgebraTab(this.title);
  final String title;
}

/// Khu trong một tab (thứ tự hiển thị).
enum AlgebraSection {
  interactive('Tương tác — bấm / bấm đúp để chỉnh ngay trên trang'),
  cards('Thẻ công thức — thả ra trang khi giảng'),
  tools('Tính nhanh'),
  templates('Mẫu tĩnh (tự viết tay)');

  const AlgebraSection(this.title);
  final String title;
}

/// Một công cụ Đại số. [id] cố định (ánh xạ sang hành động / kiểu phần tử).
class AlgebraToolDef {
  const AlgebraToolDef(
    this.id,
    this.name,
    this.tab,
    this.section, {
    this.keywords = '',
  });

  final String id;
  final String name;
  final AlgebraTab tab;
  final AlgebraSection section;
  final String keywords;
}

abstract final class AlgebraCatalog {
  static const List<AlgebraToolDef> all = <AlgebraToolDef>[
    // ------------------------------------------- Xác suất & Tổ hợp
    AlgebraToolDef('prob-tree', 'Sơ đồ cây xác suất & Bayes',
        AlgebraTab.probability, AlgebraSection.interactive,
        keywords: 'nhánh toàn phần có điều kiện biến cố nhà máy lô hàng'),
    AlgebraToolDef('contingency', 'Bảng chéo 2×2 (có điều kiện)',
        AlgebraTab.probability, AlgebraSection.interactive,
        keywords: 'bảng tần số dương tính âm tính bệnh tổng P(A|B)'),
    AlgebraToolDef('venn', 'Sơ đồ Venn tô miền (2 / 3 tập)',
        AlgebraTab.probability, AlgebraSection.interactive,
        keywords: 'tập hợp giao hợp hiệu phần bù biến cố omega'),
    AlgebraToolDef('slot-box', 'Dãy ô quy tắc nhân / lập số',
        AlgebraTab.probability, AlgebraSection.interactive,
        keywords: 'chữ số đếm số cách chọn tổ hợp'),
    AlgebraToolDef('urn', 'Mô hình hộp bi (1 / 2 hộp)', AlgebraTab.probability,
        AlgebraSection.interactive,
        keywords: 'bi đỏ xanh vàng trắng chuyển bi rút bi'),
    AlgebraToolDef('dice', 'Lưới 2 xúc xắc 6×6', AlgebraTab.probability,
        AlgebraSection.interactive,
        keywords: 'gieo hai con súc sắc 36 kết quả thuận lợi'),
    AlgebraToolDef('card-probability', 'Thẻ công thức Xác suất',
        AlgebraTab.probability, AlgebraSection.cards,
        keywords: 'bayes toàn phần điều kiện cộng nhân chỉnh hợp tổ hợp'),
    AlgebraToolDef('calc-combinatorics', 'Máy tính n!, C(n, k), A(n, k)',
        AlgebraTab.probability, AlgebraSection.tools,
        keywords: 'giai thừa tổ hợp chỉnh hợp hoán vị'),

    // --------------------------------------------- Hàm số & Đồ thị
    AlgebraToolDef('graph', 'Đồ thị hàm số y = f(x)', AlgebraTab.functions,
        AlgebraSection.interactive,
        keywords: 'vẽ đồ thị tiệm cận diện tích hình phẳng tích phân f g '
            'giao điểm parabol bậc ba hữu tỉ'),
    AlgebraToolDef('variation-live', 'Bảng biến thiên (bấm đổi dấu)',
        AlgebraTab.functions, AlgebraSection.interactive,
        keywords: "bbt đạo hàm y' cực trị đồng biến nghịch biến mũi tên"),
    AlgebraToolDef('sign-live', 'Bảng xét dấu (bấm đổi dấu)',
        AlgebraTab.functions, AlgebraSection.interactive,
        keywords: 'xét dấu nghiệm tam thức bất phương trình'),

    // ------------------------------ Tập hợp, Lượng giác & Công thức
    AlgebraToolDef('number-line-live', 'Trục số (bấm đổi ngoặc, gạch bỏ)',
        AlgebraTab.setsTrig, AlgebraSection.interactive,
        keywords: 'tập hợp khoảng đoạn nửa khoảng bất phương trình nghiệm '
            'giao hợp ngoặc'),
    AlgebraToolDef('solver', 'Giải nhanh: phương trình, hệ, cấp số',
        AlgebraTab.setsTrig, AlgebraSection.tools,
        keywords: 'giải phương trình bậc hai bậc ba delta hệ hai ẩn cramer '
            'cấp số cộng cấp số nhân tổng'),
    AlgebraToolDef('card-trig', 'Thẻ công thức Lượng giác', AlgebraTab.setsTrig,
        AlgebraSection.cards,
        keywords: 'sin cos tan công thức cộng nhân đôi'),
    AlgebraToolDef('card-calculus', 'Thẻ Đạo hàm & Nguyên hàm',
        AlgebraTab.setsTrig, AlgebraSection.cards,
        keywords: 'đạo hàm nguyên hàm tích phân'),
    AlgebraToolDef('card-explog', 'Thẻ công thức Mũ & Lôgarit',
        AlgebraTab.setsTrig, AlgebraSection.cards,
        keywords: 'mũ logarit log lũy thừa'),
    AlgebraToolDef('card-sequences', 'Thẻ Cấp số cộng & Cấp số nhân',
        AlgebraTab.setsTrig, AlgebraSection.cards,
        keywords: 'csc csn dãy số tổng'),
  ];

  static final Map<String, AlgebraToolDef> _byId = {
    for (final d in all) d.id: d,
  };

  static AlgebraToolDef? byId(String id) => _byId[id];

  static List<AlgebraToolDef> inTab(AlgebraTab tab) => [
        for (final d in all)
          if (d.tab == tab) d
      ];

  /// Lọc như StampCatalog.search: mọi từ phải khớp tên / từ khóa / tab; gõ
  /// không dấu thì so khớp bỏ dấu.
  static List<AlgebraToolDef> search(String query) {
    final words = query.toLowerCase().split(RegExp(r'\s+'))
      ..removeWhere((w) => w.isEmpty);
    if (words.isEmpty) return all;
    return [
      for (final d in all)
        if (words.every((w) => _matches(d, w))) d,
    ];
  }

  static bool _matches(AlgebraToolDef d, String word) {
    final hay = '${d.name} ${d.keywords} ${d.tab.title} đại số'.toLowerCase();
    if (hay.contains(word)) return true;
    return foldVietnamese(word) == word && foldVietnamese(hay).contains(word);
  }
}
