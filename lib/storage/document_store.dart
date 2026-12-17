import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Đọc / ghi file cục bộ. Không hardcode đường dẫn: thư mục nháp lấy từ
/// path_provider (Windows: %APPDATA%\...\noteti, Android: thư mục riêng của app).
abstract final class DocumentStore {
  static const String autosaveName = 'autosave.noteti';
  static const String corruptName = 'autosave.corrupt.noteti';

  /// File bản nháp tự động.
  static Future<File> autosaveFile() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}$autosaveName');
  }

  /// Ghi an toàn: ghi ra file tạm rồi đổi tên đè lên file đích, để mất điện
  /// / crash giữa chừng không làm hỏng file cũ.
  static Future<void> writeAtomic(File target, String content) async {
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsString(content, flush: true);
    await tmp.rename(target.path);
  }

  /// Bản nháp hỏng → đổi tên (không xóa) để người dùng còn cứu được.
  static Future<void> quarantine(File file) async {
    final target =
        File('${file.parent.path}${Platform.pathSeparator}$corruptName');
    if (await target.exists()) await target.delete();
    await file.rename(target.path);
  }
}
