import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noteti/storage/document_store.dart';

void main() {
  group('withExtension: tự nối đuôi khi người dùng xóa mất', () {
    test('đã có đuôi đúng (không phân biệt hoa thường) → giữ nguyên', () {
      expect(DocumentStore.withExtension(r'C:\a\bai.png', ['png']),
          r'C:\a\bai.png');
      expect(DocumentStore.withExtension(r'C:\a\BAI.PNG', ['png']),
          r'C:\a\BAI.PNG');
      expect(DocumentStore.withExtension('/a/x.json', ['noteti', 'json']),
          '/a/x.json');
    });

    test('thiếu đuôi / đuôi lạ → nối đuôi đầu tiên', () {
      expect(
          DocumentStore.withExtension(r'C:\a\bai', ['png']), r'C:\a\bai.png');
      expect(DocumentStore.withExtension(r'C:\a\bai.v2', ['png']),
          r'C:\a\bai.v2.png');
      expect(DocumentStore.withExtension('/a/x', ['noteti', 'json']),
          '/a/x.noteti');
    });
  });

  group('ensureExtension', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('noteti_ext'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('file thiếu đuôi được đổi tên thành .png', () async {
      final f = File('${dir.path}${Platform.pathSeparator}bai')
        ..writeAsBytesSync([1, 2, 3]);
      final uri = await DocumentStore.ensureExtension(f.uri, ['png']);
      expect(uri.toFilePath(), '${f.path}.png');
      expect(File('${f.path}.png').readAsBytesSync(), [1, 2, 3]);
      expect(f.existsSync(), isFalse);
    });

    test('tên mới đã có file khác → không ghi đè, giữ tên cũ', () async {
      final f = File('${dir.path}${Platform.pathSeparator}bai')
        ..writeAsStringSync('moi');
      File('${f.path}.png').writeAsStringSync('cu');
      final uri = await DocumentStore.ensureExtension(f.uri, ['png']);
      expect(uri.toFilePath(), f.path);
      expect(File('${f.path}.png').readAsStringSync(), 'cu');
    });
  });

  test('nhận diện lỗi bị Windows từ chối quyền ghi', () {
    expect(
        DocumentStore.isAccessDenied(const FileSystemException(
            'x', 'p', OSError('Access is denied.', 5))),
        isTrue);
    expect(
        DocumentStore.isAccessDenied(
            const FileSystemException('x', 'p', OSError('Not found', 2))),
        isFalse);
    expect(DocumentStore.isAccessDenied(StateError('x')), isFalse);
  });
}
