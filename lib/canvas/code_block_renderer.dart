import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../code/code_highlighter.dart';
import '../models/code_block.dart';
import '../models/text_node.dart';
import '../ui/board_theme.dart';
import 'element_renderer.dart';
import 'page_layout.dart';

/// Khối code đã layout (đơn vị = đơn vị trang × [scale]); tọa độ tương đối
/// so với góc trên-trái khung.
class CodeLayout {
  CodeLayout._({
    required this.scale,
    required this.width,
    required this.height,
    required this.header,
    required this.pad,
    required this.gutter,
    required this.lineHeight,
    required this.lines,
    required this.lineTops,
    required this.numbers,
    required this.label,
    required this.copy,
    required this.copyRect,
  });

  final double scale;
  final double width;
  final double height;

  /// Chiều cao thanh tiêu đề (tên ngôn ngữ + nút Copy).
  final double header;
  final double pad;

  /// Bề rộng cột số dòng (tới đường kẻ dọc).
  final double gutter;
  final double lineHeight;

  /// Mỗi dòng logic một TextPainter (dòng dài tự xuống dòng bên trong).
  final List<TextPainter> lines;
  final List<double> lineTops;
  final List<TextPainter> numbers;
  final TextPainter label;
  final TextPainter copy;
  final Rect copyRect;

  /// Góc trên-trái vùng code (sau cột số dòng).
  Offset get codeOrigin => Offset(gutter + pad, header + pad);

  /// Bề rộng xuống dòng của vùng code.
  double get codeWidth => width - gutter - 2 * pad;

  Size get size => Size(width, height);
}

class _Cached {
  _Cached(this.palette, this.layout);

  final CodePalette palette;
  final CodeLayout layout;
}

/// Vẽ [CodeBlockElement]: khung vuông, thanh tiêu đề, cột số dòng, code tô
/// màu cú pháp (màu theo theme — [CodePalette]).
abstract final class CodeBlockRenderer {
  /// Giãn dòng của code (cố định bằng strut → ô nhập khớp từng dòng).
  static const double lineHeightFactor = 1.35;

  static const String copyLabel = 'Copy';

  static final Expando<_Cached> _cache = Expando<_Cached>('code-layout');

  static (String, List<String>) get _mono =>
      ElementRenderer.fontFamilyOf(TextFont.mono);

  /// Kiểu chữ code (dùng chung cho canvas và ô nhập).
  static TextStyle codeStyle(double fontSize, Color color) {
    final (family, fallback) = _mono;
    return TextStyle(
      fontSize: fontSize,
      height: lineHeightFactor,
      color: color,
      fontFamily: family,
      fontFamilyFallback: fallback,
    );
  }

  /// Strut cố định chiều cao dòng = fontSize × [lineHeightFactor].
  static StrutStyle codeStrut(double fontSize) {
    final (family, fallback) = _mono;
    return StrutStyle(
      fontSize: fontSize,
      height: lineHeightFactor,
      fontFamily: family,
      fontFamilyFallback: fallback,
      forceStrutHeight: true,
    );
  }

  /// Bề ngang tối đa của khối code đặt tại [x] (tới lề phải trang).
  static double maxWidthAt(double x) =>
      PageLayout.pageWidth - ElementRenderer.textRightPadding - x;

  /// Layout khối code. [scale] ≠ 1: layout ở cỡ màn hình (ô nhập khi zoom).
  static CodeLayout layout({
    required String code,
    required CodeLanguage language,
    required double fontSize,
    required double x,
    double? boxWidth,
    CodePalette palette = CodePalette.light,
    double scale = 1,
    bool withCode = true,
  }) {
    final fs = fontSize * scale;
    final lh = fs * lineHeightFactor;
    final pad = fs * 0.5;
    final header = fs * 1.7;
    final style = codeStyle(fs, palette.text);
    final strut = codeStrut(fs);

    final charW = _charWidth(fs);
    final rawLines = code.split('\n');
    final digits = math.max(2, '${rawLines.length}'.length);
    final gutter = pad + digits * charW + pad;

    final labelStyle = codeStyle(fs * 0.75, palette.label)
        .copyWith(fontWeight: FontWeight.w600, height: 1);
    final label = _plain(language.label, labelStyle);
    final copy = _plain(copyLabel, labelStyle.copyWith(fontSize: fs * 0.7));
    final copyW = copy.width + fs * 0.9;

    final minWidth = math.max(gutter + 2 * pad + 8 * charW,
        pad + label.width + 2 * pad + copyW + pad);
    final maxWidth = math.max(minWidth, maxWidthAt(x) * scale);
    final fixed =
        boxWidth == null ? null : math.max(minWidth, boxWidth * scale);
    final wrap = (fixed ?? maxWidth) - gutter - 2 * pad;

    final tokens = tokenize(code, language.name);
    final lines = <TextPainter>[];
    final tops = <double>[];
    final numbers = <TextPainter>[];
    final numberStyle = style.copyWith(color: palette.lineNumber);
    var offset = 0;
    var tokenIndex = 0;
    var top = 0.0;
    var longest = 0.0;
    for (var i = 0; i < rawLines.length; i++) {
      final line = rawLines[i];
      while (tokenIndex < tokens.length && tokens[tokenIndex].end <= offset) {
        tokenIndex++;
      }
      final span = withCode
          ? highlightSpan(line, offset, tokens, palette, style,
              firstToken: tokenIndex)
          : TextSpan(text: line, style: style);
      final tp = TextPainter(
        text: line.isEmpty ? TextSpan(text: ' ', style: style) : span,
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
        strutStyle: strut,
        textWidthBasis: TextWidthBasis.longestLine,
      )..layout(maxWidth: math.max(charW, wrap));
      lines.add(tp);
      tops.add(top);
      final h = math.max(lh, tp.height);
      top += h;
      longest = math.max(longest, tp.width);
      numbers.add(TextPainter(
        text: TextSpan(text: '${i + 1}', style: numberStyle),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
        strutStyle: strut,
      )..layout());
      offset += line.length + 1;
    }

    final double width = fixed ??
        (gutter + 2 * pad + longest + fs * 0.5)
            .clamp(minWidth, maxWidth)
            .toDouble();
    final height = header + pad + top + pad;
    final copyH = header * 0.62;
    final copyRect = Rect.fromLTWH(
        width - pad * 0.8 - copyW, (header - copyH) / 2, copyW, copyH);
    return CodeLayout._(
      scale: scale,
      width: width,
      height: height,
      header: header,
      pad: pad,
      gutter: gutter,
      lineHeight: lh,
      lines: lines,
      lineTops: tops,
      numbers: numbers,
      label: label,
      copy: copy,
      copyRect: copyRect,
    );
  }

  /// Kích thước khối code (đơn vị trang) để lưu vào [CodeBlockElement].
  static Size measure(String code, CodeLanguage language, double fontSize,
      {required double x, double? boxWidth}) {
    final l = layout(
        code: code,
        language: language,
        fontSize: fontSize,
        x: x,
        boxWidth: boxWidth,
        withCode: false);
    return l.size;
  }

  /// [e] đo lại sau khi đổi vị trí / ngôn ngữ / cỡ chữ / khung / nội dung.
  static CodeBlockElement relayout(
    CodeBlockElement e, {
    double? x,
    double? y,
    String? code,
    CodeLanguage? language,
    double? fontSize,
    double? boxWidth,
  }) {
    final nx = x ?? e.x;
    final c = code ?? e.code;
    final lang = language ?? e.language;
    final fs = fontSize ?? e.fontSize;
    final box = boxWidth ?? e.boxWidth;
    final size = measure(c, lang, fs, x: nx, boxWidth: box);
    return e.copyWith(
      x: nx,
      y: y,
      code: c,
      language: lang,
      fontSize: fs,
      boxWidth: box,
      width: size.width,
      height: size.height,
    );
  }

  /// Nút [Copy] trên thanh tiêu đề (tọa độ trang).
  static Rect copyButtonRect(CodeBlockElement e) {
    final l = _cache[e]?.layout ??
        layout(
          code: e.code,
          language: e.language,
          fontSize: e.fontSize,
          x: e.x,
          boxWidth: e.boxWidth,
          withCode: false,
        );
    return l.copyRect.shift(Offset(e.x, e.y));
  }

  static CodeLayout _layoutOf(CodeBlockElement e, CodePalette palette) {
    final cached = _cache[e];
    if (cached != null && identical(cached.palette, palette)) {
      return cached.layout;
    }
    final l = layout(
      code: e.code,
      language: e.language,
      fontSize: e.fontSize,
      x: e.x,
      boxWidth: e.boxWidth,
      palette: palette,
    );
    _cache[e] = _Cached(palette, l);
    return l;
  }

  static void paint(Canvas canvas, CodeBlockElement e, CodePalette palette) {
    paintLayout(canvas, _layoutOf(e, palette), Offset(e.x, e.y), palette);
  }

  /// Vẽ khối code đã layout tại [origin]. [withCode] = false: chỉ vẽ khung,
  /// tiêu đề và số dòng (ô nhập vẽ chữ code đè lên khi sửa tại chỗ).
  static void paintLayout(
    Canvas canvas,
    CodeLayout l,
    Offset origin,
    CodePalette p, {
    bool withCode = true,
  }) {
    final frame = origin & l.size;
    final bw = p.borderWidth * l.scale;
    canvas
      ..save()
      ..clipRect(frame)
      ..drawRect(frame, Paint()..color = p.background)
      ..drawRect(Rect.fromLTWH(frame.left, frame.top, frame.width, l.header),
          Paint()..color = p.header)
      ..drawLine(
        Offset(frame.left, frame.top + l.header),
        Offset(frame.right, frame.top + l.header),
        Paint()
          ..color = p.gutter
          ..strokeWidth = math.max(1, bw * 0.75),
      )
      ..drawLine(
        Offset(frame.left + l.gutter, frame.top + l.header),
        Offset(frame.left + l.gutter, frame.bottom),
        Paint()
          ..color = p.gutter
          ..strokeWidth = math.max(1, bw * 0.75),
      );

    l.label.paint(
        canvas, origin + Offset(l.pad * 1.2, (l.header - l.label.height) / 2));
    final copyRect = l.copyRect.shift(origin);
    canvas.drawRect(
      copyRect,
      Paint()
        ..color = p.label.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, bw * 0.75),
    );
    l.copy.paint(
        canvas, copyRect.center - Offset(l.copy.width / 2, l.copy.height / 2));

    final codeTop = frame.top + l.header + l.pad;
    final numberRight = frame.left + l.gutter - l.pad;
    final codeLeft = frame.left + l.gutter + l.pad;
    for (var i = 0; i < l.lines.length; i++) {
      final top = codeTop + l.lineTops[i];
      if (top > frame.bottom) break;
      final n = l.numbers[i];
      n.paint(canvas, Offset(numberRight - n.width, top));
      if (withCode) l.lines[i].paint(canvas, Offset(codeLeft, top));
    }
    canvas
      ..restore()
      ..drawRect(
        frame.deflate(bw / 2),
        Paint()
          ..color = p.border
          ..style = PaintingStyle.stroke
          ..strokeWidth = bw,
      );
  }

  /// Màu của từng loại token.
  static Color colorOf(CodeTokenKind kind, CodePalette p) => switch (kind) {
        CodeTokenKind.keyword => p.keyword,
        CodeTokenKind.type => p.type,
        CodeTokenKind.string => p.string,
        CodeTokenKind.number => p.number,
        CodeTokenKind.preprocessor => p.preprocessor,
        CodeTokenKind.comment => p.comment,
      };

  /// Span tô màu cho đoạn [text] nằm ở vị trí [offset] trong mã nguồn có
  /// danh sách [tokens] (đã sắp xếp). [firstToken]: bỏ qua các token trước.
  static TextSpan highlightSpan(
    String text,
    int offset,
    List<CodeToken> tokens,
    CodePalette p,
    TextStyle base, {
    int firstToken = 0,
  }) {
    final end = offset + text.length;
    final children = <TextSpan>[];
    var pos = offset;
    for (var k = firstToken; k < tokens.length; k++) {
      final t = tokens[k];
      if (t.start >= end) break;
      if (t.end <= pos) continue;
      final s = math.max(t.start, pos);
      final e = math.min(t.end, end);
      if (s > pos) {
        children.add(TextSpan(text: text.substring(pos - offset, s - offset)));
      }
      final style = TextStyle(
        color: colorOf(t.kind, p),
        fontStyle: t.kind == CodeTokenKind.comment ? FontStyle.italic : null,
      );
      children.add(
          TextSpan(text: text.substring(s - offset, e - offset), style: style));
      pos = e;
    }
    if (pos < end) {
      children.add(TextSpan(text: text.substring(pos - offset)));
    }
    return TextSpan(style: base, children: children);
  }

  static final Map<double, double> _charWidths = <double, double>{};

  /// Bề rộng 1 ký tự monospace ở cỡ [fontSize].
  static double _charWidth(double fontSize) {
    final cached = _charWidths[fontSize];
    if (cached != null) return cached;
    final tp =
        _plain('0000000000', codeStyle(fontSize, const Color(0xFF000000)));
    final w = tp.width / 10;
    tp.dispose();
    if (_charWidths.length > 64) _charWidths.clear();
    return _charWidths[fontSize] = w;
  }

  static TextPainter _plain(String text, TextStyle style) => TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout();
}

/// Bộ điều khiển ô nhập dùng chung cho chữ và code: khi [language] khác
/// null thì tô màu cú pháp ngay trong lúc gõ.
class CodeTextController extends TextEditingController {
  CodeTextController({super.text});

  /// Ngôn ngữ đang sửa (null = chữ thường, không tô màu).
  CodeLanguage? language;

  /// Màu tô cú pháp (ô nhập gán theo theme hiện tại).
  CodePalette palette = CodePalette.light;

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final lang = language;
    if (lang == null || (withComposing && value.isComposingRangeValid)) {
      return super.buildTextSpan(
          context: context, style: style, withComposing: withComposing);
    }
    return CodeBlockRenderer.highlightSpan(
      text,
      0,
      tokenize(text, lang.name),
      palette,
      style ?? const TextStyle(),
    );
  }
}
