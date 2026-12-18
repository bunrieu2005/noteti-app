import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/code/code_highlighter.dart';

/// Các token dạng (đoạn chữ, loại) để so sánh dễ đọc.
List<(String, CodeTokenKind)> _tok(String code, String lang) => [
      for (final t in tokenize(code, lang))
        (code.substring(t.start, t.end), t.kind),
    ];

void main() {
  group('detectCodeLanguage: code thật', () {
    test('C++ có #include <iostream>', () {
      expect(
        detectCodeLanguage('#include <iostream>\n'
            'using namespace std;\n'
            'int main() {\n'
            '    cout << "Hello";\n'
            '    return 0;\n'
            '}'),
        'cpp',
      );
    });

    test('C++ bits/stdc++ + vector', () {
      expect(
        detectCodeLanguage('#include <bits/stdc++.h>\n'
            'vector<int> a(n);\n'
            'for (int i = 0; i < n; i++) cin >> a[i];'),
        'cpp',
      );
    });

    test('C có stdio.h / printf', () {
      expect(
        detectCodeLanguage('#include <stdio.h>\n'
            'int main(void) {\n'
            '    int n;\n'
            '    scanf("%d", &n);\n'
            '    printf("%d\\n", n * 2);\n'
            '    return 0;\n'
            '}'),
        'c',
      );
    });

    test('đoạn C-family không có #include → mặc định C++', () {
      expect(
        detectCodeLanguage('int s = 0;\n'
            'for (int i = 1; i <= n; i++) {\n'
            '    s += i;\n'
            '}'),
        'cpp',
      );
    });

    test('Python: hàm def', () {
      expect(
        detectCodeLanguage('def tong(a, b):\n    return a + b'),
        'python',
      );
    });

    test('Python: vòng for + print', () {
      expect(
        detectCodeLanguage('for i in range(10):\n    print(i)'),
        'python',
      );
    });

    test('Python: import', () {
      expect(detectCodeLanguage('import math\nprint(math.sqrt(2))'), 'python');
    });

    test('chú thích / chuỗi tiếng Việt không chặn nhận diện', () {
      expect(
        detectCodeLanguage('# Tính tổng các số từ 1 đến n\n'
            'n = int(input("Nhập n: "))\n'
            'tong = 0\n'
            'for i in range(1, n + 1):\n'
            '    tong += i\n'
            'print("Tổng là", tong)'),
        'python',
      );
      expect(
        detectCodeLanguage('#include <iostream>\n'
            '// Đếm số chẵn trong mảng\n'
            'int main() {\n'
            '    int dem = 0; // biến đếm\n'
            '    return 0;\n'
            '}'),
        'cpp',
      );
    });

    test('xuống dòng Windows (\\r\\n) vẫn nhận', () {
      expect(detectCodeLanguage('def f(x):\r\n    return x * 2\r\n'), 'python');
    });
  });

  group('detectCodeLanguage: KHÔNG phải code', () {
    const notCode = <String>[
      '',
      'Xin chào các em',
      'Hello world',
      'x = 5',
      '1 + 1 = 2',
      'print("hello")', // 1 dấu hiệu yếu → vẫn là chữ
      'Bài 1: Cho hàm số f(x) = x^2 + 2x + 1. Tìm giá trị nhỏ nhất của f(x).',
      'Cho dãy số a[i] = 2i + 1;\nTính tổng S = a[1] + a[2] + ... + a[n];',
      'Giải phương trình: x^2 - 5x + 6 = 0\n'
          '    Ta có: Δ = 25 - 24 = 1 > 0\n'
          '    Vậy phương trình có 2 nghiệm phân biệt.',
      'Viết chương trình nhập vào số nguyên n (1 ≤ n ≤ 10^6).\n'
          'In ra tổng các chữ số của n.',
      'Nếu a > b thì:\n    in ra a;\nngược lại:\n    in ra b;',
      'Ví dụ:\nInput: 5\nOutput: 15',
      'Let f(x) = x^2;\nFind f(2);',
      'Câu 2 (2 điểm): for each x in A, chứng minh rằng f(x) >= 0;',
    ];
    for (final text in notCode) {
      test('"${text.split('\n').first}"', () {
        expect(detectCodeLanguage(text), isNull);
      });
    }
  });

  group('tokenize C / C++', () {
    test('kiểu, số, chú thích dòng', () {
      expect(_tok('int x = 42; // hi', 'cpp'), [
        ('int', CodeTokenKind.type),
        ('42', CodeTokenKind.number),
        ('// hi', CodeTokenKind.comment),
      ]);
    });

    test('tiền xử lý cả dòng, chuỗi có ký tự thoát, từ khóa', () {
      expect(_tok('#include <iostream>\nreturn "a\\"b";', 'cpp'), [
        ('#include <iostream>', CodeTokenKind.preprocessor),
        ('return', CodeTokenKind.keyword),
        ('"a\\"b"', CodeTokenKind.string),
      ]);
    });

    test('chú thích khối nhiều dòng, ký tự, số thực', () {
      expect(_tok("/* a\n b */ char c = 'x'; 3.14f", 'c'), [
        ('/* a\n b */', CodeTokenKind.comment),
        ('char', CodeTokenKind.type),
        ("'x'", CodeTokenKind.string),
        ('3.14f', CodeTokenKind.number),
      ]);
    });

    test('# giữa dòng không phải tiền xử lý; tên biến thường không tô', () {
      expect(_tok('a # b', 'cpp'), isEmpty);
      expect(_tok('cout << tong', 'cpp'), isEmpty);
    });

    test('C không coi "class" / "string" là từ khóa C++', () {
      expect(_tok('class string', 'c'), isEmpty);
      expect(_tok('class string', 'cpp'), [
        ('class', CodeTokenKind.keyword),
        ('string', CodeTokenKind.type),
      ]);
    });
  });

  group('tokenize Python', () {
    test('def, return, chuỗi, chú thích', () {
      expect(_tok('def f(): return "x" # c', 'python'), [
        ('def', CodeTokenKind.keyword),
        ('return', CodeTokenKind.keyword),
        ('"x"', CodeTokenKind.string),
        ('# c', CodeTokenKind.comment),
      ]);
    });

    test('hàm dựng sẵn, True/None, số', () {
      expect(_tok('print(len(a), True, None, 1e-3)', 'python'), [
        ('print', CodeTokenKind.type),
        ('len', CodeTokenKind.type),
        ('True', CodeTokenKind.keyword),
        ('None', CodeTokenKind.keyword),
        ('1e-3', CodeTokenKind.number),
      ]);
    });

    test('f-string, chuỗi 3 nháy nhiều dòng, decorator', () {
      expect(_tok('@cache\nx = f"{a}"\n"""doc\nmore"""', 'python'), [
        ('@cache', CodeTokenKind.preprocessor),
        ('f"{a}"', CodeTokenKind.string),
        ('"""doc\nmore"""', CodeTokenKind.string),
      ]);
    });

    test('token không chồng nhau và theo thứ tự', () {
      const code = 'for i in range(3):\n    s = "a#b"  # cmt\n';
      final tokens = tokenize(code, 'python');
      for (var i = 1; i < tokens.length; i++) {
        expect(tokens[i].start, greaterThanOrEqualTo(tokens[i - 1].end));
      }
      expect(_tok(code, 'python').map((t) => t.$1),
          ['for', 'in', 'range', '3', '"a#b"', '# cmt']);
    });
  });
}
