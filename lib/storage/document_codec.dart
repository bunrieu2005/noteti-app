import 'dart:convert';
import 'dart:typed_data';

import '../canvas/page_layout.dart';
import '../character/corner_character.dart';
import '../geometry/element_transform.dart';
import '../models/algebra/algebra_element.dart';
import '../models/array_element.dart';
import '../models/code_block.dart';
import '../models/element.dart';
import '../models/image_element.dart';
import '../models/math_stamp.dart';
import '../models/page_document.dart';
import '../models/shape.dart';
import '../models/sim/sim_array.dart';
import '../models/sim/sim_element.dart';
import '../models/sim/sim_graph.dart';
import '../models/sim/sim_linked_list.dart';
import '../models/sim/sim_matrix.dart';
import '../models/sim/sim_stack_queue.dart';
import '../models/sim/sim_var.dart';
import '../models/stroke.dart';
import '../models/stroke_point.dart';
import '../models/text_node.dart';
import '../ui/app_settings.dart';
import 'algebra_codec.dart';

/// Toàn bộ nội dung một cuốn vở: các trang + cấu hình hiển thị.
///
/// Định dạng file (.noteti / .json), v3:
/// ```json
/// { "format": "noteti", "version": 3,
///   "settings": { "theme": "pastel-retro", "background": "dots", "showIndices": true,
///                 "corner": { "spec": {…}, "position": "bottom-right", … } },
///   "activePage": 0,
///   "pages": [ { "id": "p…", "elements": [ { "type": "stroke", ... },
///                { "type": "image", "image": "i…", "x": 0, "y": 0, ... },
///                { "type": "stamp", "stamp": "pyr4-regular", "x": 0, "y": 0,
///                  "width": 300, "height": 320, "color": …, "strokeWidth": 2,
///                  "labels": true, "construction": true } ] } ],
///   "images": { "i…": "<base64 PNG/JPEG/WebP>" } }
/// ```
/// Dữ liệu ảnh nằm trong bảng "images" dùng chung (mỗi ảnh lưu 1 lần dù được
/// tham chiếu nhiều chỗ); v2 giống v3 nhưng không có ảnh.
/// File v1 (bảng vô hạn, chỉ có "elements") được gói vào Trang 1: nội dung
/// dời về góc trang và thu nhỏ đều nếu lớn hơn khung trang.
class NotetiDocument {
  const NotetiDocument({
    required this.pages,
    this.activePage = 0,
    this.themeId,
    this.background,
    this.showIndices,
    this.corner,
    this.session,
  });

  /// Luôn có ít nhất 1 trang khi giải mã.
  final List<PageDocument> pages;
  final int activePage;
  final String? themeId;
  final BoardBackground? background;
  final bool? showIndices;

  /// Nhân vật trang trí ở góc bảng (null = file không ghi).
  final CornerCharacter? corner;

  /// Thông tin phiên (chỉ dùng cho bản nháp tự động: file đang mở, dirty...).
  final Map<String, Object?>? session;
}

const String _format = 'noteti';
const int currentVersion = 3;

/// Base64 đã tính của từng mảng bytes ảnh — bản nháp tự động ghi lại liên
/// tục nên không mã hóa lại ảnh mỗi lần lưu.
final Expando<String> _base64Cache = Expando<String>('noteti.base64');

String _base64Of(Uint8List bytes) =>
    _base64Cache[bytes] ??= base64Encode(bytes);

/// Mã hóa thành JSON. Tọa độ làm tròn 2 chữ số thập phân để file nhỏ gọn.
String encodeDocument(NotetiDocument doc) {
  final images = <String, String>{};
  for (final p in doc.pages) {
    for (final e in p.elements) {
      if (e is ImageElement) {
        images.putIfAbsent(e.imageId, () => _base64Of(e.bytes));
      }
    }
  }
  return jsonEncode(<String, Object?>{
    'format': _format,
    'version': currentVersion,
    'settings': <String, Object?>{
      if (doc.themeId != null) 'theme': doc.themeId,
      if (doc.background != null) 'background': doc.background!.name,
      if (doc.showIndices != null) 'showIndices': doc.showIndices,
      if (doc.corner != null) 'corner': doc.corner!.toJson(),
    },
    'activePage': doc.activePage,
    if (doc.session != null) 'session': doc.session,
    'pages': [
      for (final p in doc.pages)
        <String, Object?>{
          'id': p.id,
          'elements': [for (final e in p.elements) _encodeElement(e)],
        },
    ],
    if (images.isNotEmpty) 'images': images,
  });
}

/// Giải mã JSON. Ném [FormatException] với thông điệp dễ hiểu nếu file hỏng
/// hoặc sai định dạng — không bao giờ trả về dữ liệu nửa vời.
NotetiDocument decodeDocument(String source) {
  final Object? root;
  try {
    root = jsonDecode(source);
  } on FormatException {
    throw const FormatException('nội dung không phải JSON hợp lệ');
  }
  final map = _asMap(root, 'tài liệu');
  if (map['format'] != _format) {
    throw const FormatException('không phải file bảng noteti');
  }
  final version = _int(map, 'version');
  if (version > currentVersion) {
    throw FormatException(
        'file tạo bởi phiên bản noteti mới hơn (định dạng v$version)');
  }

  final settings = map['settings'] == null
      ? const <String, Object?>{}
      : _asMap(map['settings'], 'settings');

  final images = _decodeImages(map);

  final List<PageDocument> pages;
  if (map.containsKey('pages')) {
    final rawPages = _list(map, 'pages');
    pages = <PageDocument>[];
    final ids = <String>{};
    for (var p = 0; p < rawPages.length; p++) {
      final page = _asMap(rawPages[p], 'trang ${p + 1}');
      final elements =
          _decodeElements(page, images, prefix: 'trang ${p + 1}, ');
      // Id thiếu / trùng → cấp id mới, không coi là lỗi.
      final rawId = page['id'];
      final id =
          rawId is String && rawId.isNotEmpty && ids.add(rawId) ? rawId : null;
      pages.add(PageDocument(id: id, elements: elements));
    }
    if (pages.isEmpty) pages.add(PageDocument());
  } else {
    // v1: bảng vô hạn → gói toàn bộ vào Trang 1.
    final elements = _decodeElements(map, images);
    pages = <PageDocument>[
      PageDocument(
        elements: fitIntoBox(
          elements,
          width: PageLayout.pageWidth,
          height: PageLayout.pageHeight,
        ),
      ),
    ];
  }

  final bgName = settings['background'];
  final active = map['activePage'];
  return NotetiDocument(
    pages: pages,
    activePage: active is int ? active.clamp(0, pages.length - 1) : 0,
    themeId: settings['theme'] is String ? settings['theme'] as String : null,
    background: bgName is String
        ? BoardBackground.values.where((b) => b.name == bgName).firstOrNull
        : null,
    showIndices: settings['showIndices'] is bool
        ? settings['showIndices'] as bool
        : null,
    corner: CornerCharacter.fromJson(settings['corner']),
    session: map['session'] is Map<String, Object?>
        ? map['session'] as Map<String, Object?>
        : null,
  );
}

/// Bảng ảnh: id → bytes (mỗi ảnh giải base64 đúng 1 lần, các phần tử cùng
/// id dùng chung 1 mảng bytes).
Map<String, Uint8List> _decodeImages(Map<String, Object?> map) {
  final raw = map['images'];
  if (raw == null) return const <String, Uint8List>{};
  final table = _asMap(raw, 'bảng ảnh');
  final images = <String, Uint8List>{};
  for (final MapEntry(:key, :value) in table.entries) {
    if (value is! String) {
      throw FormatException('dữ liệu ảnh "$key" phải là chữ base64');
    }
    try {
      final bytes = base64Decode(value);
      // Gắn sẵn base64 gốc → lưu lại không phải mã hóa lại.
      _base64Cache[bytes] = value;
      images[key] = bytes;
    } on FormatException {
      throw FormatException('dữ liệu ảnh "$key" không phải base64 hợp lệ');
    }
  }
  return images;
}

List<CanvasElement> _decodeElements(
    Map<String, Object?> m, Map<String, Uint8List> images,
    {String prefix = ''}) {
  final List<Object?> raw;
  try {
    raw = _list(m, 'elements');
  } on FormatException catch (e) {
    throw FormatException('$prefix${e.message}');
  }
  final elements = <CanvasElement>[];
  for (var i = 0; i < raw.length; i++) {
    try {
      final map = _asMap(raw[i], 'phần tử');
      elements.add(_withSimName(_decodeElement(map, images), map));
    } on FormatException catch (e) {
      throw FormatException('${prefix}phần tử #${i + 1}: ${e.message}');
    }
  }
  return elements;
}

// ------------------------------------------------------------ Phần tử

Map<String, Object?> _encodeElement(CanvasElement e) {
  final map = _encodeElementBody(e);
  // Tên đối tượng mô phỏng (mảng a, bảng dp, ngăn xếp S...).
  if (e is SimElement && e.name.isNotEmpty) map['name'] = e.name;
  return map;
}

/// Đọc tên đối tượng mô phỏng (thiếu / sai kiểu → không tên).
CanvasElement _withSimName(CanvasElement e, Map<String, Object?> m) {
  final name = m['name'];
  return e is SimElement && name is String && name.isNotEmpty
      ? e.withName(name)
      : e;
}

Map<String, Object?> _encodeElementBody(CanvasElement e) {
  if (e is AlgebraElement) return encodeAlgebra(e);
  if (e is Stroke) {
    final stride = e.pressureSensitive;
    return <String, Object?>{
      'type': 'stroke',
      'color': e.color,
      'width': _r(e.width),
      if (stride) 'pressure': true,
      // Mảng phẳng [x, y, (p), x, y, (p), ...] — gọn hơn nhiều so với object.
      'points': <num>[
        for (final p in e.points) ...[
          _r(p.x),
          _r(p.y),
          if (stride) _r(p.pressure, 1e3),
        ],
      ],
    };
  }
  if (e is ShapeElement) {
    return <String, Object?>{
      'type': 'shape',
      'kind': e.kind.name,
      'x1': _r(e.x1),
      'y1': _r(e.y1),
      'x2': _r(e.x2),
      'y2': _r(e.y2),
      'color': e.color,
      'width': _r(e.width),
      if (e.dashed) 'dashed': true,
      if (e.startArrow) 'startArrow': true,
    };
  }
  if (e is TextElement) {
    return <String, Object?>{
      'type': 'text',
      'x': _r(e.x),
      'y': _r(e.y),
      'text': e.text,
      'fontSize': _r(e.fontSize),
      'font': e.font.name,
      if (e.boxWidth != null) 'boxWidth': _r(e.boxWidth!),
      'color': e.color,
      'width': _r(e.width),
      'height': _r(e.height),
    };
  }
  if (e is CodeBlockElement) {
    return <String, Object?>{
      'type': 'code',
      'x': _r(e.x),
      'y': _r(e.y),
      'code': e.code,
      'language': e.language.name,
      'fontSize': _r(e.fontSize),
      if (e.boxWidth != null) 'boxWidth': _r(e.boxWidth!),
      'width': _r(e.width),
      'height': _r(e.height),
    };
  }
  if (e is SimArray) {
    return <String, Object?>{
      'type': 'sim-array',
      'x': _r(e.x),
      'y': _r(e.y),
      'cell': _r(e.cell),
      'values': e.values,
      if (e.marks.any((m) => m != CellMark.none))
        'marks': [for (final m in e.marks) m.name],
      if (e.pointers.isNotEmpty)
        'pointers': [
          for (final p in e.pointers)
            <String, Object?>{
              'label': p.label,
              'index': p.index,
              if (p.above) 'above': true,
            },
        ],
    };
  }
  if (e is SimVar) {
    // Tên biến lưu chung ở khóa "name".
    return <String, Object?>{
      'type': 'sim-var',
      'x': _r(e.x),
      'y': _r(e.y),
      'cell': _r(e.cell),
      'value': e.value,
      if (e.mark != CellMark.none) 'mark': e.mark.name,
    };
  }
  if (e is SimMatrix) {
    return <String, Object?>{
      'type': 'sim-matrix',
      'x': _r(e.x),
      'y': _r(e.y),
      'cell': _r(e.cell),
      'rows': e.rows,
      'cols': e.cols,
      'values': e.values,
      if (e.marks.any((m) => m != CellMark.none))
        'marks': [for (final m in e.marks) m.name],
    };
  }
  if (e is SimGraph) {
    return <String, Object?>{
      'type': 'graph',
      'x': _r(e.x),
      'y': _r(e.y),
      'cell': _r(e.cell),
      'width': _r(e.width),
      'height': _r(e.height),
      'vertices': [
        for (final v in e.vertices)
          <String, Object?>{
            'label': v.label,
            'x': _r(v.fx, 10000),
            'y': _r(v.fy, 10000),
            if (v.mark != CellMark.none) 'mark': v.mark.name,
          },
      ],
      'edges': [
        for (final d in e.edges)
          <String, Object?>{
            'from': d.from,
            'to': d.to,
            if (d.weight.isNotEmpty) 'weight': d.weight,
          },
      ],
      if (e.directed) 'directed': true,
      if (e.weighted) 'weighted': true,
      if (e.letters) 'letters': true,
    };
  }
  if (e is SimContainer || e is SimLinkedList) {
    final sim = e as SimElement;
    final out = switch (e) {
      SimStack st => st.lastOut,
      SimQueue q => q.lastOut,
      _ => null,
    };
    return <String, Object?>{
      'type': switch (e) {
        SimStack() => 'stack',
        SimQueue() => 'queue',
        _ => 'list',
      },
      'x': _r(sim.x),
      'y': _r(sim.y),
      'cell': _r(sim.cell),
      'values': sim.cellValues,
      if (sim.hasMarks) 'marks': [for (final m in sim.cellMarks) m.name],
      if (out != null) 'lastOut': out,
    };
  }
  if (e is ArrayElement) {
    return <String, Object?>{
      'type': 'array',
      'x': _r(e.x),
      'y': _r(e.y),
      'cellWidth': _r(e.cellWidth),
      'height': _r(e.height),
      'values': e.values,
      'color': e.color,
      'strokeWidth': _r(e.strokeWidth),
    };
  }
  if (e is MathStampElement) {
    return <String, Object?>{
      'type': 'stamp',
      'stamp': e.stampId,
      'x': _r(e.x),
      'y': _r(e.y),
      'width': _r(e.width),
      'height': _r(e.height),
      'color': e.color,
      'strokeWidth': _r(e.strokeWidth),
      'labels': e.showLabels,
      'construction': e.showConstruction,
      if (e.dashed) 'dashed': true,
    };
  }
  if (e is ImageElement) {
    return <String, Object?>{
      'type': 'image',
      'image': e.imageId,
      'x': _r(e.x),
      'y': _r(e.y),
      'width': _r(e.width),
      'height': _r(e.height),
      if (e.quarterTurns != 0) 'rotation': e.quarterTurns,
    };
  }
  throw ArgumentError('Không hỗ trợ lưu phần tử ${e.runtimeType}');
}

CanvasElement _decodeElement(
    Map<String, Object?> m, Map<String, Uint8List> images) {
  final type = m['type'];
  switch (type) {
    case 'stroke':
      final pressure = m['pressure'] == true;
      final stride = pressure ? 3 : 2;
      final flat = _list(m, 'points');
      if (flat.isEmpty || flat.length % stride != 0) {
        throw const FormatException('danh sách điểm của nét không hợp lệ');
      }
      final points = <StrokePoint>[
        for (var i = 0; i < flat.length; i += stride)
          StrokePoint(
            _asNum(flat[i], 'points'),
            _asNum(flat[i + 1], 'points'),
            pressure ? _asNum(flat[i + 2], 'points') : 0.5,
          ),
      ];
      return Stroke(
        points: points,
        color: _int(m, 'color'),
        width: _positive(m, 'width'),
        pressureSensitive: pressure,
      );
    case 'shape':
      final kindName = _str(m, 'kind');
      final kind =
          ShapeKind.values.where((k) => k.name == kindName).firstOrNull;
      if (kind == null) {
        throw FormatException('loại hình "$kindName" không hợp lệ');
      }
      return ShapeElement(
        kind: kind,
        x1: _num(m, 'x1'),
        y1: _num(m, 'y1'),
        x2: _num(m, 'x2'),
        y2: _num(m, 'y2'),
        color: _int(m, 'color'),
        width: _positive(m, 'width'),
        dashed: m['dashed'] == true,
        startArrow: m['startArrow'] == true,
      );
    case 'text':
      return TextElement(
        x: _num(m, 'x'),
        y: _num(m, 'y'),
        text: _str(m, 'text'),
        fontSize: _positive(m, 'fontSize'),
        color: _int(m, 'color'),
        width: _num(m, 'width'),
        height: _num(m, 'height'),
        // File cũ không có "font" → chữ thường; tên lạ → chữ thường.
        font: TextFont.byName(m['font']),
        boxWidth: m['boxWidth'] == null ? null : _positive(m, 'boxWidth'),
      );
    case 'code':
      // Kích thước đo lại khi mở (DrawingController.loadPages).
      return CodeBlockElement(
        x: _num(m, 'x'),
        y: _num(m, 'y'),
        code: _str(m, 'code'),
        language: CodeLanguage.byName(m['language']),
        fontSize: _positive(m, 'fontSize'),
        width: _num(m, 'width'),
        height: _num(m, 'height'),
        boxWidth: m['boxWidth'] == null ? null : _positive(m, 'boxWidth'),
      );
    case 'sim-array':
      final values = _strings(m, 'values');
      if (values.isEmpty) {
        throw const FormatException('mảng phải có ít nhất 1 ô');
      }
      return SimArray(
        x: _num(m, 'x'),
        y: _num(m, 'y'),
        cell: SimElement.clampCell(_positive(m, 'cell')),
        values: values.take(SimArray.maxLength).toList(),
        marks: _marks(m),
        pointers: [
          for (final raw in (m['pointers'] as List<Object?>?) ?? const [])
            () {
              final p = _asMap(raw, 'con trỏ');
              return SimPointer(_str(p, 'label'), _int(p, 'index'),
                  above: p['above'] == true);
            }(),
        ],
      );
    case 'sim-var':
      return SimVar(
        x: _num(m, 'x'),
        y: _num(m, 'y'),
        cell: SimElement.clampCell(_positive(m, 'cell')),
        value: m['value'] is String ? m['value'] as String : '',
        mark: CellMark.byName(m['mark']),
      );
    case 'sim-matrix':
      final rows = _int(m, 'rows');
      final cols = _int(m, 'cols');
      if (rows < 1 ||
          cols < 1 ||
          rows > SimMatrix.maxRows ||
          cols > SimMatrix.maxCols) {
        throw FormatException('kích thước bảng $rows×$cols không hợp lệ');
      }
      return SimMatrix(
        x: _num(m, 'x'),
        y: _num(m, 'y'),
        rows: rows,
        cols: cols,
        cell: SimElement.clampCell(_positive(m, 'cell')),
        values: _strings(m, 'values'),
        marks: _marks(m),
      );
    case 'stack' || 'queue':
      final items = _strings(m, 'values');
      if (items.length > SimContainer.maxLength) {
        throw const FormatException('ngăn xếp / hàng đợi quá dài');
      }
      final cell = SimElement.clampCell(_positive(m, 'cell'));
      final lastOut = m['lastOut'] is String ? m['lastOut'] as String : null;
      return type == 'stack'
          ? SimStack(
              x: _num(m, 'x'),
              y: _num(m, 'y'),
              cell: cell,
              items: items,
              marks: _marks(m),
              lastOut: lastOut)
          : SimQueue(
              x: _num(m, 'x'),
              y: _num(m, 'y'),
              cell: cell,
              items: items,
              marks: _marks(m),
              lastOut: lastOut);
    case 'list':
      return SimLinkedList(
        x: _num(m, 'x'),
        y: _num(m, 'y'),
        cell: SimElement.clampCell(_positive(m, 'cell')),
        values: _strings(m, 'values'),
        marks: _marks(m),
      );
    case 'graph':
      final vertices = [
        for (final raw in _list(m, 'vertices'))
          () {
            final v = _asMap(raw, 'đỉnh');
            return SimVertex(_str(v, 'label'), _num(v, 'x').clamp(0.0, 1.0),
                _num(v, 'y').clamp(0.0, 1.0),
                mark: CellMark.byName(v['mark']));
          }(),
      ];
      if (vertices.length > SimGraph.maxVertices) {
        throw const FormatException('đồ thị quá nhiều đỉnh');
      }
      return SimGraph(
        x: _num(m, 'x'),
        y: _num(m, 'y'),
        cell: SimElement.clampCell(_positive(m, 'cell')),
        width: _positive(m, 'width'),
        height: _positive(m, 'height'),
        vertices: vertices,
        edges: [
          for (final raw in _list(m, 'edges'))
            () {
              final d = _asMap(raw, 'cạnh');
              final w = d['weight'];
              return SimEdge(
                  _int(d, 'from'), _int(d, 'to'), w is String ? w : '');
            }(),
        ],
        directed: m['directed'] == true,
        weighted: m['weighted'] == true,
        letters: m['letters'] == true,
      );
    case 'array':
      final values = _list(m, 'values');
      if (values.isEmpty) {
        throw const FormatException('Array phải có ít nhất 1 ô');
      }
      return ArrayElement(
        x: _num(m, 'x'),
        y: _num(m, 'y'),
        cellWidth: _positive(m, 'cellWidth'),
        height: _positive(m, 'height'),
        values: [
          for (final v in values)
            v is String
                ? v
                : throw const FormatException('giá trị ô phải là chữ'),
        ],
        color: _int(m, 'color'),
        strokeWidth: _positive(m, 'strokeWidth'),
      );
    case 'image':
      final id = _str(m, 'image');
      final bytes = images[id];
      if (bytes == null) {
        throw FormatException('thiếu dữ liệu ảnh "$id"');
      }
      return ImageElement(
        imageId: id,
        bytes: bytes,
        x: _num(m, 'x'),
        y: _num(m, 'y'),
        width: _positive(m, 'width'),
        height: _positive(m, 'height'),
        quarterTurns: m['rotation'] is int ? (m['rotation'] as int) % 4 : 0,
      );
    case 'algebra':
      return decodeAlgebra(m);
    case 'stamp':
      // Id mẫu lạ (file từ bản mới hơn) vẫn giữ nguyên — hiển thị khung chờ
      // và lưu lại đúng như cũ, không làm mất dữ liệu.
      final id = _str(m, 'stamp');
      if (id.isEmpty) throw const FormatException('thiếu mã mẫu hình');
      return MathStampElement(
        stampId: id,
        x: _num(m, 'x'),
        y: _num(m, 'y'),
        width: _positive(m, 'width'),
        height: _positive(m, 'height'),
        color: _int(m, 'color'),
        strokeWidth: _positive(m, 'strokeWidth'),
        showLabels: m['labels'] != false,
        showConstruction: m['construction'] != false,
        dashed: m['dashed'] == true,
      );
    default:
      throw FormatException('loại phần tử "$type" không hợp lệ');
  }
}

// ------------------------------------------------------- Kiểm tra kiểu

List<String> _strings(Map<String, Object?> m, String key) => [
      for (final v in _list(m, key))
        v is String ? v : throw FormatException('"$key" phải là danh sách chữ'),
    ];

/// Màu trạng thái các ô (thiếu → tất cả bình thường; tên lạ → bình thường).
List<CellMark> _marks(Map<String, Object?> m) {
  final raw = m['marks'];
  if (raw is! List) return const <CellMark>[];
  return [for (final v in raw) CellMark.byName(v)];
}

double _r(double v, [double factor = 100]) =>
    (v * factor).roundToDouble() / factor;

Map<String, Object?> _asMap(Object? v, String what) {
  if (v is Map<String, Object?>) return v;
  throw FormatException('$what phải là một object JSON');
}

Object? _field(Map<String, Object?> m, String key) {
  if (!m.containsKey(key)) throw FormatException('thiếu trường "$key"');
  return m[key];
}

double _asNum(Object? v, String key) {
  if (v is num && v.isFinite) return v.toDouble();
  throw FormatException('trường "$key" phải là số');
}

double _num(Map<String, Object?> m, String key) => _asNum(_field(m, key), key);

double _positive(Map<String, Object?> m, String key) {
  final v = _num(m, key);
  if (v <= 0) throw FormatException('trường "$key" phải lớn hơn 0');
  return v;
}

int _int(Map<String, Object?> m, String key) {
  final v = _field(m, key);
  if (v is int) return v;
  throw FormatException('trường "$key" phải là số nguyên');
}

String _str(Map<String, Object?> m, String key) {
  final v = _field(m, key);
  if (v is String) return v;
  throw FormatException('trường "$key" phải là chữ');
}

List<Object?> _list(Map<String, Object?> m, String key) {
  final v = _field(m, key);
  if (v is List<Object?>) return v;
  throw FormatException('trường "$key" phải là danh sách');
}
