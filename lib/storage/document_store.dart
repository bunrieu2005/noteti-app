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

  /// Thư mục mở sẵn trong hộp thoại Lưu khi chưa có thư mục nào trước đó:
  /// Downloads. Windows Defender "Controlled Folder Access" (nếu bật) chặn
  /// app chưa được cho phép ghi vào Documents / Pictures / Desktop — hộp
  /// thoại Lưu khi đó báo nhầm "File not found" — nhưng không chặn Downloads.
  static Future<String?> defaultSaveDirectory() async {
    try {
      return (await getDownloadsDirectory())?.path;
    } catch (_) {
      return null; // nền tảng không hỗ trợ → để hệ điều hành tự chọn
    }
  }

  /// [path] nếu đã có một trong các đuôi [extensions] (không phân biệt hoa
  /// thường), nếu không thì nối thêm đuôi đầu tiên — vd người dùng xóa mất
  /// ".png" khi gõ tên, hoặc gõ "bai.v2".
  static String withExtension(String path, List<String> extensions) {
    final lower = path.toLowerCase();
    for (final ext in extensions) {
      if (lower.endsWith('.${ext.toLowerCase()}')) return path;
    }
    return '$path.${extensions.first}';
  }

  /// Đảm bảo file vừa lưu tại [uri] có đuôi hợp lệ: đổi tên nếu thiếu.
  /// Tên mới đã có file khác → giữ nguyên tên cũ (không ghi đè ngầm).
  static Future<Uri> ensureExtension(Uri uri, List<String> extensions) async {
    if (uri.scheme != 'file') return uri;
    final path = uri.toFilePath();
    final fixed = withExtension(path, extensions);
    if (fixed == path || await File(fixed).exists()) return uri;
    await File(path).rename(fixed);
    return Uri.file(fixed);
  }

  /// Lỗi do Windows từ chối quyền ghi (vd Controlled Folder Access).
  static bool isAccessDenied(Object error) =>
      error is FileSystemException &&
      (error.osError?.errorCode == 5 || // ERROR_ACCESS_DENIED (Windows)
          error.osError?.errorCode == 13); // EACCES (Android / Linux)

  /// Bản nháp hỏng → đổi tên (không xóa) để người dùng còn cứu được.
  static Future<void> quarantine(File file) async {
    final target =
        File('${file.parent.path}${Platform.pathSeparator}$corruptName');
    if (await target.exists()) await target.delete();
    await file.rename(target.path);
  }
}
