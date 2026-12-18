/// Nhận diện ngôn ngữ và tô màu cú pháp cho khối code — Dart thuần.
///
/// Chỉ hỗ trợ C, C++ và Python (đủ cho dạy học). Bộ tách token viết tay,
/// không cần thư viện ngoài, không đảm bảo đúng 100% ngữ pháp — chỉ cần đủ
/// tốt để tô màu trên bảng.
library;

/// Loại token được tô màu. Phần còn lại (toán tử, tên biến...) là chữ thường.
enum CodeTokenKind { keyword, type, string, number, preprocessor, comment }

/// Một đoạn [start, end) trong mã nguồn thuộc loại [kind].
class CodeToken {
  const CodeToken(this.start, this.end, this.kind);

  final int start;
  final int end;
  final CodeTokenKind kind;

  @override
  bool operator ==(Object other) =>
      other is CodeToken &&
      other.start == start &&
      other.end == end &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(start, end, kind);

  @override
  String toString() => 'CodeToken($start, $end, ${kind.name})';
}

// ---------------------------------------------------------------------------
// Nhận diện ngôn ngữ
// ---------------------------------------------------------------------------

final RegExp _cStrong = RegExp(
  r'^\s*#\s*(include\s*[<"]|define\s+\w)|'
  r'\busing\s+namespace\s+\w+\s*;|'
  r'\b(int|void)\s+main\s*\(',
  multiLine: true,
);

final List<RegExp> _cSignals = <RegExp>[
  RegExp(r'\bstd::|\bcout\s*<<|\bcin\s*>>|\bendl\b'),
  RegExp(r'\b(printf|scanf|puts|malloc|free)\s*\('),
  RegExp(
    r'^\s*(const\s+)?(unsigned\s+)?(int|long(\s+long)?|double|float|char|bool|'
    r'void|string|auto|size_t|vector\s*<[^>\n]*>)\s+[\w*&]+\s*(=|;|\(|\[|,)',
    multiLine: true,
  ),
  RegExp(r'\bfor\s*\([^;\n]*;[^;\n]*;[^)\n]*\)'),
  RegExp(r'^\s*return\b[^;\n]*;', multiLine: true),
  RegExp(r'\{\s*$|^\s*\}', multiLine: true),
  RegExp(r'^\s*//', multiLine: true),
  RegExp(r'\b(while|if)\s*\([^)\n]*\)\s*\{'),
];

final RegExp _pyStrong = RegExp(
  r'^\s*def\s+\w+\s*\([^)\n]*\)\s*(->\s*[^:\n]+)?:|'
  r'^\s*(import\s+[A-Za-z_][\w.]*(\s+as\s+\w+)?\s*$|'
  r'from\s+[\w.]+\s+import\s+[\w*(])|'
  r'\bif\s+__name__\s*==',
  multiLine: true,
);

final List<RegExp> _pySignals = <RegExp>[
  RegExp(r'\bprint\s*\('),
  RegExp(
    r'^\s*(if|elif|else|for|while|with|try|except|finally|class)\b[^\n;{}]*:'
    r'\s*(#.*)?$',
    multiLine: true,
  ),
  RegExp(r'^\s*for\s+\w+(\s*,\s*\w+)*\s+in\s+', multiLine: true),
  RegExp(r'\b(range|len|input|enumerate|int|str|float)\s*\('),
  RegExp(r'\b(True|False|None)\b|\belif\b'),
  RegExp(r'\bself\.\w'),
  RegExp(r'^\s*#(?!\s*(include|define|pragma|if|endif))', multiLine: true),
];

/// Dấu hiệu chỉ C++ mới có (không có thì C++ hay C đều được → mặc định C++).
final RegExp _cppOnly = RegExp(
  r'#\s*include\s*<(?![\w/]+\.h>)[\w/+.]+>|\bstd::|\bcout\b|\bcin\b|'
  r'\busing\s+namespace\b|\bclass\s+\w|\btemplate\s*<|\bvector\s*<|'
  r'\bnullptr\b|\bnamespace\b|\bstring\s+\w|\bauto\s+\w',
);

/// Dấu hiệu đặc trưng của C.
final RegExp _cOnly = RegExp(
  r'#\s*include\s*<[\w/]+\.h>|\b(printf|scanf|malloc|calloc|free|puts|'
  r'fgets)\s*\(',
);

/// Chữ cái tiếng Việt có dấu (kể cả đ). Code thật hầu như chỉ có dấu trong
/// chú thích / chuỗi; đề bài toán thì có dấu khắp nơi.
final RegExp _vietnamese = RegExp(
  '[àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ'
  'ÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬÈÉẺẼẸÊỀẾỂỄỆÌÍỈĨỊÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢÙÚỦŨỤƯỪỨỬỮỰỲÝỶỸỴĐ]',
);

final RegExp _commentsAndStrings = RegExp(
  r'//[^\n]*|/\*[\s\S]*?\*/|#[^\n]*|"""[\s\S]*?"""|'
  r"'''[\s\S]*?'''|"
  r'"(\\.|[^"\\\n])*"|'
  r"'(\\.|[^'\\\n])*'",
);

/// Đoán [text] là code C / C++ / Python hay không.
///
/// Trả về `'cpp'`, `'c'`, `'python'` hoặc `null` (văn bản thường). Rất
/// thận trọng để đề toán tiếng Việt không bị nhận nhầm là code:
/// - cần ít nhất một dấu hiệu rất mạnh (`#include`, `using namespace`,
///   `int main(`, `def f(...):`, dòng `import`, `if __name__`) hoặc ≥ 2
///   dấu hiệu khác loại;
/// - bỏ chú thích và chuỗi rồi đếm từ có dấu tiếng Việt: có nhiều từ tiếng
///   Việt mà không có dấu hiệu mạnh → không phải code; tiếng Việt chiếm
///   phần lớn → không phải code dù có dấu hiệu mạnh.
String? detectCodeLanguage(String text) {
  final src = text.replaceAll('\r\n', '\n').trim();
  if (src.isEmpty) return null;

  final cStrong = _cStrong.hasMatch(src);
  final pyStrong = _pyStrong.hasMatch(src);
  var cScore = _cSignals.where((r) => r.hasMatch(src)).length;
  var pyScore = _pySignals.where((r) => r.hasMatch(src)).length;

  // Đa số dòng kết thúc bằng ';' là dấu hiệu C riêng (đề toán hiếm khi vậy).
  final lines = src.split('\n').where((l) => l.trim().isNotEmpty).toList();
  if (lines.length >= 2) {
    final semi = lines.where((l) => l.trimRight().endsWith(';')).length;
    if (semi * 2 >= lines.length) cScore++;
    // Python: dòng kết thúc ':' rồi dòng sau thụt vào sâu hơn.
    for (var i = 0; i + 1 < lines.length; i++) {
      if (lines[i].trimRight().endsWith(':') &&
          _indent(lines[i + 1]) > _indent(lines[i])) {
        pyScore++;
        break;
      }
    }
  }

  // Bộ chặn tiếng Việt (chỉ xét phần ngoài chú thích / chuỗi).
  final bare = src.replaceAll(_commentsAndStrings, ' ');
  final words = bare.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final total = words.length;
  final viet = words.where(_vietnamese.hasMatch).length;
  if (viet >= 2 && !cStrong && !pyStrong) return null;
  if (total > 0 && viet * 4 > total) return null;

  final cOk = cStrong || cScore >= 2;
  final pyOk = pyStrong || pyScore >= 2;
  if (!cOk && !pyOk) return null;

  final String? family;
  if (cOk && pyOk) {
    final c = cScore + (cStrong ? 3 : 0);
    final p = pyScore + (pyStrong ? 3 : 0);
    family = c == p ? null : (c > p ? 'c' : 'python');
  } else {
    family = cOk ? 'c' : 'python';
  }
  if (family == null || family == 'python') return family;
  if (_cppOnly.hasMatch(src)) return 'cpp';
  if (_cOnly.hasMatch(src)) return 'c';
  return 'cpp';
}

int _indent(String line) {
  var n = 0;
  for (final ch in line.codeUnits) {
    if (ch == 0x20) {
      n++;
    } else if (ch == 0x09) {
      n += 4;
    } else {
      break;
    }
  }
  return n;
}

// ---------------------------------------------------------------------------
// Tách token
// ---------------------------------------------------------------------------

const Set<String> _cKeywords = <String>{
  'auto', 'break', 'case', 'const', 'continue', 'default', 'do', 'else', //
  'enum', 'extern', 'for', 'goto', 'if', 'inline', 'register', 'restrict',
  'return', 'sizeof', 'static', 'struct', 'switch', 'typedef', 'union',
  'volatile', 'while', 'NULL', 'true', 'false',
};

const Set<String> _cppKeywords = <String>{
  ..._cKeywords,
  'class', 'namespace', 'template', 'typename', 'public', 'private', //
  'protected', 'virtual', 'override', 'new', 'delete', 'this', 'using',
  'try', 'catch', 'throw', 'nullptr', 'operator', 'friend', 'const_cast',
  'static_cast', 'dynamic_cast', 'reinterpret_cast', 'constexpr', 'noexcept',
  'explicit', 'mutable', 'final',
};

const Set<String> _cTypes = <String>{
  'int', 'char', 'double', 'float', 'long', 'short', 'signed', 'unsigned', //
  'void', 'bool', 'size_t', 'int8_t', 'int16_t', 'int32_t', 'int64_t',
  'uint8_t', 'uint16_t', 'uint32_t', 'uint64_t', 'FILE',
};

const Set<String> _cppTypes = <String>{
  ..._cTypes,
  'string', 'vector', 'map', 'set', 'pair', 'queue', 'stack', 'deque', //
  'list', 'unordered_map', 'unordered_set', 'multiset', 'multimap',
  'priority_queue', 'array', 'tuple', 'std', 'll',
};

const Set<String> _pyKeywords = <String>{
  'and', 'as', 'assert', 'async', 'await', 'break', 'class', 'continue', //
  'def', 'del', 'elif', 'else', 'except', 'finally', 'for', 'from', 'global',
  'if', 'import', 'in', 'is', 'lambda', 'nonlocal', 'not', 'or', 'pass',
  'raise', 'return', 'try', 'while', 'with', 'yield', 'True', 'False', 'None',
  'self',
};

const Set<String> _pyBuiltins = <String>{
  'int', 'float', 'str', 'bool', 'list', 'dict', 'set', 'tuple', 'range', //
  'len', 'print', 'input', 'open', 'map', 'filter', 'sum', 'min', 'max',
  'abs', 'sorted', 'reversed', 'enumerate', 'zip', 'type', 'object', 'super',
  'isinstance', 'round', 'pow', 'divmod', 'chr', 'ord', 'any', 'all',
};

bool _isIdentStart(int c) =>
    (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) || c == 0x5F;

bool _isIdentPart(int c) => _isIdentStart(c) || _isDigit(c);

bool _isDigit(int c) => c >= 0x30 && c <= 0x39;

/// Tách [code] thành các token cần tô màu, theo thứ tự, không chồng nhau.
/// [language]: `'c'`, `'cpp'` hoặc `'python'` (khác → như C++).
List<CodeToken> tokenize(String code, String language) =>
    language == 'python' ? _tokenizePython(code) : _tokenizeC(code, language);

List<CodeToken> _tokenizeC(String s, String language) {
  final keywords = language == 'c' ? _cKeywords : _cppKeywords;
  final types = language == 'c' ? _cTypes : _cppTypes;
  final out = <CodeToken>[];
  final n = s.length;
  var i = 0;
  var lineStart = true; // chỉ có khoảng trắng từ đầu dòng tới i
  while (i < n) {
    final c = s.codeUnitAt(i);
    if (c == 0x0A) {
      lineStart = true;
      i++;
      continue;
    }
    if (c == 0x20 || c == 0x09 || c == 0x0D) {
      i++;
      continue;
    }
    final atLineStart = lineStart;
    lineStart = false;
    // Chú thích
    if (c == 0x2F && i + 1 < n) {
      final d = s.codeUnitAt(i + 1);
      if (d == 0x2F) {
        final end = _lineEnd(s, i);
        out.add(CodeToken(i, end, CodeTokenKind.comment));
        i = end;
        continue;
      }
      if (d == 0x2A) {
        final close = s.indexOf('*/', i + 2);
        final end = close < 0 ? n : close + 2;
        out.add(CodeToken(i, end, CodeTokenKind.comment));
        i = end;
        continue;
      }
    }
    // Chỉ thị tiền xử lý: cả dòng (trừ chú thích // ở cuối).
    if (c == 0x23 && atLineStart) {
      var end = _lineEnd(s, i);
      final cmt = s.indexOf('//', i);
      if (cmt >= 0 && cmt < end) end = cmt;
      out.add(CodeToken(i, end, CodeTokenKind.preprocessor));
      i = end;
      continue;
    }
    // Chuỗi / ký tự
    if (c == 0x22 || c == 0x27) {
      final end = _quoted(s, i, c);
      out.add(CodeToken(i, end, CodeTokenKind.string));
      i = end;
      continue;
    }
    if (_isDigit(c) ||
        (c == 0x2E && i + 1 < n && _isDigit(s.codeUnitAt(i + 1)))) {
      final end = _number(s, i);
      out.add(CodeToken(i, end, CodeTokenKind.number));
      i = end;
      continue;
    }
    if (_isIdentStart(c)) {
      var end = i + 1;
      while (end < n && _isIdentPart(s.codeUnitAt(end))) {
        end++;
      }
      final word = s.substring(i, end);
      if (keywords.contains(word)) {
        out.add(CodeToken(i, end, CodeTokenKind.keyword));
      } else if (types.contains(word)) {
        out.add(CodeToken(i, end, CodeTokenKind.type));
      }
      i = end;
      continue;
    }
    i++;
  }
  return out;
}

List<CodeToken> _tokenizePython(String s) {
  final out = <CodeToken>[];
  final n = s.length;
  var i = 0;
  var lineStart = true;
  while (i < n) {
    final c = s.codeUnitAt(i);
    if (c == 0x0A) {
      lineStart = true;
      i++;
      continue;
    }
    if (c == 0x20 || c == 0x09 || c == 0x0D) {
      i++;
      continue;
    }
    final atLineStart = lineStart;
    lineStart = false;
    if (c == 0x23) {
      final end = _lineEnd(s, i);
      out.add(CodeToken(i, end, CodeTokenKind.comment));
      i = end;
      continue;
    }
    // Decorator @ten.thuoc_tinh
    if (c == 0x40 && atLineStart) {
      var end = i + 1;
      while (end < n &&
          (_isIdentPart(s.codeUnitAt(end)) || s.codeUnitAt(end) == 0x2E)) {
        end++;
      }
      out.add(CodeToken(i, end, CodeTokenKind.preprocessor));
      i = end;
      continue;
    }
    if (c == 0x22 || c == 0x27) {
      final end = _pyString(s, i, i);
      out.add(CodeToken(i, end, CodeTokenKind.string));
      i = end;
      continue;
    }
    if (_isDigit(c) ||
        (c == 0x2E && i + 1 < n && _isDigit(s.codeUnitAt(i + 1)))) {
      final end = _number(s, i);
      out.add(CodeToken(i, end, CodeTokenKind.number));
      i = end;
      continue;
    }
    if (_isIdentStart(c)) {
      var end = i + 1;
      while (end < n && _isIdentPart(s.codeUnitAt(end))) {
        end++;
      }
      // Tiền tố chuỗi: r"..", f'..', rb"..."
      if (end - i <= 2 && end < n) {
        final q = s.codeUnitAt(end);
        if ((q == 0x22 || q == 0x27) &&
            RegExp(r'^[rRbBuUfF]{1,2}$').hasMatch(s.substring(i, end))) {
          final close = _pyString(s, i, end);
          out.add(CodeToken(i, close, CodeTokenKind.string));
          i = close;
          continue;
        }
      }
      final word = s.substring(i, end);
      if (_pyKeywords.contains(word)) {
        out.add(CodeToken(i, end, CodeTokenKind.keyword));
      } else if (_pyBuiltins.contains(word)) {
        out.add(CodeToken(i, end, CodeTokenKind.type));
      }
      i = end;
      continue;
    }
    i++;
  }
  return out;
}

int _lineEnd(String s, int from) {
  final nl = s.indexOf('\n', from);
  return nl < 0 ? s.length : nl;
}

/// Chuỗi một dòng bắt đầu ở [i] với dấu nháy [q]; có ký tự thoát `\`.
int _quoted(String s, int i, int q) {
  final n = s.length;
  var j = i + 1;
  while (j < n) {
    final c = s.codeUnitAt(j);
    if (c == 0x5C) {
      j += 2;
      continue;
    }
    if (c == q) return j + 1;
    if (c == 0x0A) return j;
    j++;
  }
  return n;
}

/// Chuỗi Python bắt đầu ở [start] (tính cả tiền tố); dấu nháy ở [quoteAt].
int _pyString(String s, int start, int quoteAt) {
  final q = s.codeUnitAt(quoteAt);
  final triple = String.fromCharCodes(<int>[q, q, q]);
  if (s.startsWith(triple, quoteAt)) {
    final close = s.indexOf(triple, quoteAt + 3);
    return close < 0 ? s.length : close + 3;
  }
  return _quoted(s, quoteAt, q);
}

int _number(String s, int i) {
  final n = s.length;
  var j = i;
  while (j < n) {
    final c = s.codeUnitAt(j);
    if (_isIdentPart(c) || c == 0x2E || c == 0x27) {
      j++;
    } else if ((c == 0x2B || c == 0x2D) &&
        j > i &&
        (s.codeUnitAt(j - 1) | 0x20) == 0x65 &&
        !s.startsWith('0x', i)) {
      j++; // số mũ 1e-5
    } else {
      break;
    }
  }
  return j;
}
