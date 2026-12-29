/// Công thức dạng chữ kiểu TeX rút gọn → cây nút để dàn trang & vẽ.
///
/// Hỗ trợ: `\frac{a}{b}`, `\sqrt{a}`, `\overline{A}` (= `\bar{A}`), mũ
/// `^{..}` / `^2`, chỉ số `_{..}` / `_n`, nhóm `{..}`, `\text{chữ đứng}` và
/// các ký hiệu `\pi \alpha \Omega \cap \cup \infty \le \ge \ne \pm \cdot
/// \times \in \Rightarrow \to \Delta \sum \int \emptyset \notin \subset`…
///
/// Chữ cái Latin ngoài `\text{}` in nghiêng (biến), trừ tên hàm (sin, cos, ln,
/// log, lim…) in đứng như sách.
library;

sealed class MathNode {
  const MathNode();
}

/// Chuỗi ký tự cùng kiểu.
final class MText extends MathNode {
  const MText(this.text, {this.italic = false});
  final String text;
  final bool italic;
}

final class MRow extends MathNode {
  const MRow(this.children);
  final List<MathNode> children;
}

final class MFrac extends MathNode {
  const MFrac(this.num, this.den);
  final MathNode num;
  final MathNode den;
}

final class MSqrt extends MathNode {
  const MSqrt(this.body);
  final MathNode body;
}

final class MOverline extends MathNode {
  const MOverline(this.body);
  final MathNode body;
}

/// Cơ số kèm mũ và/hoặc chỉ số.
final class MScript extends MathNode {
  const MScript(this.base, {this.sup, this.sub});
  final MathNode base;
  final MathNode? sup;
  final MathNode? sub;
}

const Map<String, String> mathSymbols = {
  'alpha': 'α',
  'beta': 'β',
  'gamma': 'γ',
  'delta': 'δ',
  'Delta': 'Δ',
  'varepsilon': 'ε',
  'epsilon': 'ε',
  'theta': 'θ',
  'lambda': 'λ',
  'mu': 'μ',
  'pi': 'π',
  'sigma': 'σ',
  'varphi': 'φ',
  'phi': 'φ',
  'omega': 'ω',
  'Omega': 'Ω',
  'cap': '∩',
  'cup': '∪',
  'infty': '∞',
  'le': '≤',
  'leq': '≤',
  'ge': '≥',
  'geq': '≥',
  'ne': '≠',
  'neq': '≠',
  'pm': '±',
  'mp': '∓',
  'cdot': '·',
  'times': '×',
  'div': '÷',
  'in': '∈',
  'notin': '∉',
  'subset': '⊂',
  'emptyset': '∅',
  'Rightarrow': '⇒',
  'Leftrightarrow': '⇔',
  'to': '→',
  'sum': '∑',
  'int': '∫',
  'approx': '≈',
  'circ': '°',
  'prime': '′',
  'ldots': '…',
  'quad': '  ',
  ',': ' ',
  ' ': ' ',
  '{': '{',
  '}': '}',
  '|': '‖',
};

/// Tên hàm in đứng.
const Set<String> uprightWords = {
  'sin', 'cos', 'tan', 'cot', 'tg', 'cotg', 'ln', 'log', 'lim', 'exp', //
  'max', 'min', 'arcsin', 'arccos', 'arctan',
};

/// Phân tích [source] (không bao giờ ném lỗi: ngoặc thiếu coi như đóng ở cuối).
MathNode parseMath(String source) => _MathParser(source).parseRow(null);

class _MathParser {
  _MathParser(this.s);
  final String s;
  var i = 0;

  /// Đọc tới [close] (hoặc hết chuỗi).
  MathNode parseRow(String? close) {
    final items = <MathNode>[];
    final buf = StringBuffer();
    void flushText() {
      if (buf.isEmpty) return;
      items.addAll(_styleText(buf.toString()));
      buf.clear();
    }

    while (i < s.length) {
      final ch = s[i];
      if (close != null && ch == close) {
        i++;
        break;
      }
      if (ch == '^' || ch == '_') {
        flushText();
        i++;
        final arg = _argument();
        final base = items.isEmpty ? const MText('') : items.removeLast();
        items
            .add(_attach(base, ch == '^' ? arg : null, ch == '_' ? arg : null));
      } else if (ch == '{') {
        flushText();
        i++;
        items.add(parseRow('}'));
      } else if (ch == '\\') {
        flushText();
        items.add(_command());
      } else {
        buf.write(ch);
        i++;
      }
    }
    flushText();
    return items.length == 1 ? items.single : MRow(items);
  }

  MathNode _attach(MathNode base, MathNode? sup, MathNode? sub) {
    if (base is MScript) {
      return MScript(base.base, sup: sup ?? base.sup, sub: sub ?? base.sub);
    }
    // Mũ gắn vào ký tự cuối của chuỗi (ab^2 → a, b²).
    if (base is MText && base.text.length > 1) {
      final head = MText(base.text.substring(0, base.text.length - 1),
          italic: base.italic);
      final last =
          MText(base.text.substring(base.text.length - 1), italic: base.italic);
      return MRow([head, MScript(last, sup: sup, sub: sub)]);
    }
    return MScript(base, sup: sup, sub: sub);
  }

  /// Đối số của ^ _ \frac…: {nhóm}, \lệnh hoặc 1 ký tự.
  MathNode _argument() {
    while (i < s.length && s[i] == ' ') {
      i++;
    }
    if (i >= s.length) return const MText('');
    final ch = s[i];
    if (ch == '{') {
      i++;
      return parseRow('}');
    }
    if (ch == '\\') return _command();
    i++;
    return _styleText(ch).single;
  }

  MathNode _command() {
    i++; // '\'
    if (i >= s.length) return const MText('\\');
    final start = i;
    final isLetter = RegExp(r'[A-Za-z]');
    if (isLetter.hasMatch(s[i])) {
      while (i < s.length && isLetter.hasMatch(s[i])) {
        i++;
      }
    } else {
      i++;
    }
    final name = s.substring(start, i);
    switch (name) {
      case 'frac':
      case 'dfrac':
        final a = _argument();
        final b = _argument();
        return MFrac(a, b);
      case 'sqrt':
        return MSqrt(_argument());
      case 'overline':
      case 'bar':
        return MOverline(_argument());
      case 'text':
      case 'mathrm':
        final arg = _rawGroup();
        return MText(arg);
      default:
        final sym = mathSymbols[name];
        if (sym != null) return MText(sym);
        if (uprightWords.contains(name)) return MText(name);
        return MText('\\$name');
    }
  }

  /// Nội dung {…} nguyên văn (cho \text).
  String _rawGroup() {
    if (i >= s.length || s[i] != '{') return '';
    i++;
    final start = i;
    var depth = 1;
    while (i < s.length) {
      if (s[i] == '{') depth++;
      if (s[i] == '}') {
        depth--;
        if (depth == 0) break;
      }
      i++;
    }
    final out = s.substring(start, i);
    if (i < s.length) i++;
    return out;
  }
}

final RegExp _latinRun = RegExp(r'[A-Za-z]+');

/// Tách chuỗi: chữ Latin (biến) nghiêng, tên hàm & phần còn lại đứng.
List<MathNode> _styleText(String raw) {
  // Dấu trừ / nhân kiểu toán.
  final text = raw.replaceAll('-', '−').replaceAll('*', '·');
  final out = <MathNode>[];
  var last = 0;
  for (final m in _latinRun.allMatches(text)) {
    if (m.start > last) out.add(MText(text.substring(last, m.start)));
    final word = m.group(0)!;
    out.add(MText(word, italic: !_isUpright(word)));
    last = m.end;
  }
  if (last < text.length) out.add(MText(text.substring(last)));
  return out.isEmpty ? [const MText('')] : out;
}

bool _isUpright(String word) => uprightWords.contains(word);
