/// Nội dung các "Thẻ công thức" (cú pháp xem `math_markup.dart`). [id] lưu
/// trong file — KHÔNG đổi.
library;

class FormulaCardDef {
  const FormulaCardDef(this.id, this.title, this.lines, {this.keywords = ''});
  final String id;
  final String title;
  final List<String> lines;
  final String keywords;
}

const List<FormulaCardDef> formulaCards = <FormulaCardDef>[
  FormulaCardDef(
      'probability',
      'Xác suất',
      [
        r'\text{Cổ điển: } P(A) = \frac{n(A)}{n(\Omega)}',
        r'\text{Biến cố đối: } P(\overline{A}) = 1 - P(A)',
        r'\text{Quy tắc cộng: } P(A \cup B) = P(A) + P(B) - P(AB)',
        r'\text{Quy tắc nhân (A, B độc lập): } P(AB) = P(A) \cdot P(B)',
        r'\text{Có điều kiện: } P(A|B) = \frac{P(AB)}{P(B)}',
        r'\text{Toàn phần: } P(B) = P(A)P(B|A) + P(\overline{A})P(B|\overline{A})',
        r'\text{Bayes: } P(A|B) = \frac{P(A) \cdot P(B|A)}{P(B)}',
        r'P_n = n! \quad A_n^k = \frac{n!}{(n-k)!} \quad C_n^k = \frac{n!}{k!(n-k)!}',
      ],
      keywords: 'bayes toàn phần điều kiện cộng nhân tổ hợp chỉnh hợp hoán vị'),
  FormulaCardDef(
      'trig',
      'Lượng giác',
      [
        r'\sin^2 x + \cos^2 x = 1 \quad 1 + \tan^2 x = \frac{1}{\cos^2 x}',
        r'\cos(a \pm b) = \cos a \cos b \mp \sin a \sin b',
        r'\sin(a \pm b) = \sin a \cos b \pm \cos a \sin b',
        r'\sin 2a = 2\sin a \cos a',
        r'\cos 2a = \cos^2 a - \sin^2 a = 1 - 2\sin^2 a = 2\cos^2 a - 1',
        r'\sin x = \sin\alpha \Leftrightarrow x = \alpha + k2\pi \text{ hoặc } x = \pi - \alpha + k2\pi',
        r'\cos x = \cos\alpha \Leftrightarrow x = \pm\alpha + k2\pi',
        r'\tan x = \tan\alpha \Leftrightarrow x = \alpha + k\pi',
      ],
      keywords: 'sin cos tan công thức cộng nhân đôi phương trình lượng giác'),
  FormulaCardDef(
      'calculus',
      'Đạo hàm & Nguyên hàm',
      [
        r"(x^n)' = n x^{n-1} \quad (\sqrt{x})' = \frac{1}{2\sqrt{x}}",
        r"(\sin x)' = \cos x \quad (\cos x)' = -\sin x",
        r"(e^x)' = e^x \quad (\ln x)' = \frac{1}{x}",
        r"(uv)' = u'v + uv' \quad (\frac{u}{v})' = \frac{u'v - uv'}{v^2}",
        r'\int x^n dx = \frac{x^{n+1}}{n+1} + C \quad (n \ne -1)',
        r'\int \frac{1}{x} dx = \ln|x| + C \quad \int e^x dx = e^x + C',
        r'\int \sin x dx = -\cos x + C \quad \int \cos x dx = \sin x + C',
        r'\int_a^b f(x) dx = F(b) - F(a)',
      ],
      keywords: 'đạo hàm nguyên hàm tích phân giải tích'),
  FormulaCardDef(
      'explog',
      'Mũ & Lôgarit',
      [
        r'a^m \cdot a^n = a^{m+n} \quad \frac{a^m}{a^n} = a^{m-n} \quad (a^m)^n = a^{mn}',
        r'\log_a b = c \Leftrightarrow a^c = b \quad (0 < a \ne 1, b > 0)',
        r'\log_a (bc) = \log_a b + \log_a c',
        r'\log_a \frac{b}{c} = \log_a b - \log_a c \quad \log_a b^n = n \log_a b',
        r'\log_a b = \frac{\log_c b}{\log_c a}',
        r"(a^x)' = a^x \ln a \quad (\log_a x)' = \frac{1}{x \ln a}",
      ],
      keywords: 'mũ logarit log lôgarít lũy thừa'),
  FormulaCardDef(
      'sequences',
      'Cấp số cộng & Cấp số nhân',
      [
        r'\text{CSC: } u_n = u_1 + (n-1)d',
        r'S_n = \frac{n(u_1 + u_n)}{2} = \frac{n[2u_1 + (n-1)d]}{2}',
        r'\text{CSN: } u_n = u_1 \cdot q^{n-1}',
        r'S_n = u_1 \frac{1 - q^n}{1 - q} \quad (q \ne 1)',
        r'\text{CSN lùi vô hạn: } S = \frac{u_1}{1 - q} \quad (|q| < 1)',
      ],
      keywords: 'cấp số cộng nhân dãy số csc csn tổng'),
];

FormulaCardDef? formulaCardById(String id) {
  for (final c in formulaCards) {
    if (c.id == id) return c;
  }
  return null;
}
