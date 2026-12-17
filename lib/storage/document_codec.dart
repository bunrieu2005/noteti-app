import 'dart:convert';

import '../models/array_element.dart';
import '../models/element.dart';
import '../models/shape.dart';
import '../models/stroke.dart';
import '../models/stroke_point.dart';
import '../models/text_node.dart';
import '../ui/app_settings.dart';

/// Toàn bộ nội dung một bảng: phần tử + cấu hình hiển thị + camera.
///
/// Định dạng file (.noteti / .json):
/// ```json
/// { "format": "noteti", "version": 1,
///   "settings": { "theme": "pastel-retro", "background": "dots", "showIndices": true },
///   "camera": { "x": 0, "y": 0, "scale": 1 },
///   "elements": [ { "type": "stroke", ... }, ... ] }
/// ```
class NotetiDocument {
  const NotetiDocument({
    required this.elements,
    this.themeId,
    this.background,
    this.showIndices,
    this.cameraX = 0,
    this.cameraY = 0,
    this.cameraScale = 1,
    this.session,
  });

  final List<CanvasElement> elements;
  final String? themeId;
  final BoardBackground? background;
  final bool? showIndices;
  final double cameraX;
  final double cameraY;
  final double cameraScale;

  /// Thông tin phiên (chỉ dùng cho bản nháp tự động: file đang mở, dirty...).
  final Map<String, Object?>? session;
}

const String _format = 'noteti';
const int currentVersion = 1;

/// Mã hóa thành JSON. Tọa độ làm tròn 2 chữ số thập phân để file nhỏ gọn.
String encodeDocument(NotetiDocument doc) => jsonEncode(<String, Object?>{
      'format': _format,
      'version': currentVersion,
      'settings': <String, Object?>{
        if (doc.themeId != null) 'theme': doc.themeId,
        if (doc.background != null) 'background': doc.background!.name,
        if (doc.showIndices != null) 'showIndices': doc.showIndices,
      },
      'camera': <String, Object?>{
        'x': _r(doc.cameraX),
        'y': _r(doc.cameraY),
        'scale': _r(doc.cameraScale, 1e4),
      },
      if (doc.session != null) 'session': doc.session,
      'elements': [for (final e in doc.elements) _encodeElement(e)],
    });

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
  final camera = map['camera'] == null
      ? const <String, Object?>{}
      : _asMap(map['camera'], 'camera');
  final rawElements = _list(map, 'elements');

  final elements = <CanvasElement>[];
  for (var i = 0; i < rawElements.length; i++) {
    try {
      elements.add(_decodeElement(_asMap(rawElements[i], 'phần tử')));
    } on FormatException catch (e) {
      throw FormatException('phần tử #${i + 1}: ${e.message}');
    }
  }

  final bgName = settings['background'];
  final scale = camera['scale'];
  return NotetiDocument(
    elements: elements,
    themeId: settings['theme'] is String ? settings['theme'] as String : null,
    background: bgName is String
        ? BoardBackground.values.where((b) => b.name == bgName).firstOrNull
        : null,
    showIndices: settings['showIndices'] is bool
        ? settings['showIndices'] as bool
        : null,
    cameraX: camera['x'] is num ? (camera['x'] as num).toDouble() : 0,
    cameraY: camera['y'] is num ? (camera['y'] as num).toDouble() : 0,
    cameraScale: scale is num && scale > 0 ? scale.toDouble() : 1,
    session: map['session'] is Map<String, Object?>
        ? map['session'] as Map<String, Object?>
        : null,
  );
}

// ------------------------------------------------------------ Phần tử

Map<String, Object?> _encodeElement(CanvasElement e) {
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
    };
  }
  if (e is TextElement) {
    return <String, Object?>{
      'type': 'text',
      'x': _r(e.x),
      'y': _r(e.y),
      'text': e.text,
      'fontSize': _r(e.fontSize),
      'color': e.color,
      'width': _r(e.width),
      'height': _r(e.height),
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
  throw ArgumentError('Không hỗ trợ lưu phần tử ${e.runtimeType}');
}

CanvasElement _decodeElement(Map<String, Object?> m) {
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
            v is String ? v : throw const FormatException('giá trị ô phải là chữ'),
        ],
        color: _int(m, 'color'),
        strokeWidth: _positive(m, 'strokeWidth'),
      );
    default:
      throw FormatException('loại phần tử "$type" không hợp lệ');
  }
}

// ------------------------------------------------------- Kiểm tra kiểu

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
