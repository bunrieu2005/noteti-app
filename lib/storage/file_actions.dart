import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Offset, Rect;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../canvas/drawing_controller.dart';
import '../canvas/image_cache.dart';
import '../canvas/page_layout.dart';
import '../geometry/image_geometry.dart';
import '../models/image_element.dart';
import '../models/page_document.dart';
import '../ui/app_settings.dart';
import '../ui/theme/themes.dart';
import 'document_codec.dart';
import 'document_store.dart';
import 'image_importer.dart';
import 'png_exporter.dart';

/// Hỏi xác nhận (true = tiếp tục).
typedef ConfirmCallback = Future<bool> Function(String message);

/// Hiện thông báo ngắn.
typedef NotifyCallback = void Function(String message, {bool error});

/// Điều phối File: Bảng mới / Mở / Lưu / Lưu thành / Xuất PNG + bản nháp
/// tự động. Không phụ thuộc widget — UI chỉ cấp [confirm] và [notify].
class FileActions extends ChangeNotifier {
  FileActions({required this.controller, required this.settings});

  static const Duration autosaveDelay = Duration(milliseconds: 1500);
  static const List<String> extensions = <String>['noteti', 'json'];

  final DrawingController controller;
  final AppSettings settings;

  ConfirmCallback confirm = (_) async => true;
  NotifyCallback notify = (_, {error = false}) {};

  Uri? _file;
  bool _dirty = false;
  bool _applying = false;
  bool _busy = false;
  File? _autosave;
  Timer? _autosaveTimer;

  /// File đang mở (null = bảng chưa lưu lần nào).
  Uri? get file => _file;

  /// Có thay đổi chưa lưu ra file.
  bool get dirty => _dirty;

  /// Tên hiển thị: "bai-giang.noteti" hoặc "Bảng chưa đặt tên", kèm "•" nếu
  /// có thay đổi chưa lưu.
  String get title {
    final f = _file;
    final name = f == null ? 'Bảng chưa đặt tên' : f.pathSegments.last;
    return _dirty ? '$name •' : name;
  }

  // ------------------------------------------------------ Khởi động

  /// Lắng nghe thay đổi và khôi phục bản nháp lần trước.
  Future<void> init() async {
    controller.revision.addListener(_onContentChanged);
    settings.addListener(_scheduleAutosave);
    try {
      _autosave = await DocumentStore.autosaveFile();
    } catch (e) {
      debugPrint('noteti: không dùng được bản nháp tự động: $e');
      return;
    }
    await _restoreAutosave();
  }

  Future<void> _restoreAutosave() async {
    final f = _autosave;
    if (f == null || !await f.exists()) return;
    try {
      final doc = decodeDocument(await f.readAsString());
      _apply(doc);
      final session = doc.session;
      final path = session?['file'];
      _file = path is String ? Uri.tryParse(path) : null;
      _dirty = session?['dirty'] == true;
      notifyListeners();
    } catch (e) {
      // Bản nháp hỏng: giữ lại để cứu, bắt đầu với bảng trống.
      try {
        await DocumentStore.quarantine(f);
      } catch (_) {}
      notify(
          'Bản nháp lần trước bị hỏng nên đã được cất sang '
          '"${DocumentStore.corruptName}".',
          error: true);
    }
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    controller.revision.removeListener(_onContentChanged);
    settings.removeListener(_scheduleAutosave);
    super.dispose();
  }

  // ------------------------------------------------------ Bản nháp

  void _onContentChanged() {
    if (_applying) return;
    if (!_dirty) {
      _dirty = true;
      notifyListeners();
    }
    _scheduleAutosave();
  }

  void _scheduleAutosave() {
    if (_applying || _autosave == null) return;
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(autosaveDelay, flushAutosave);
  }

  /// Ghi bản nháp ngay (gọi khi đóng app).
  Future<void> flushAutosave() async {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    final f = _autosave;
    if (f == null) return;
    try {
      await DocumentStore.writeAtomic(
        f,
        encodeDocument(_snapshot(session: <String, Object?>{
          if (_file != null) 'file': _file.toString(),
          'dirty': _dirty,
        })),
      );
    } catch (e) {
      debugPrint('noteti: lỗi ghi bản nháp: $e');
    }
  }

  // ------------------------------------------------------ Lệnh File

  /// Bảng mới (hỏi trước nếu có thay đổi chưa lưu).
  Future<void> newBoard() => _guard(() async {
        if (!await _confirmDiscard()) return;
        _applying = true;
        controller.loadPages([PageDocument()]);
        controller.camera.showPage(0);
        _applying = false;
        _file = null;
        _dirty = false;
        notifyListeners();
        _scheduleAutosave();
      });

  /// Mở file .noteti / .json. File hỏng → báo lỗi, giữ nguyên bảng hiện tại.
  Future<void> open() => _guard(() async {
        if (!await _confirmDiscard()) return;
        final picked = await FilePicker.pickFile(
          dialogTitle: 'Mở bảng noteti',
          type: FileType.custom,
          allowedExtensions: extensions,
        );
        if (picked == null) return;

        final NotetiDocument doc;
        try {
          doc = decodeDocument(utf8.decode(await picked.readAsBytes()));
        } on FormatException catch (e) {
          notify('Không mở được "${picked.name}": ${e.message}.', error: true);
          return;
        }
        _apply(doc);
        _file = picked.uri;
        _dirty = false;
        notifyListeners();
        _scheduleAutosave();
        notify('Đã mở "${picked.name}".');
      });

  /// Lưu vào file đang mở; chưa có file → hỏi nơi lưu.
  Future<void> save() => _guard(() async {
        final f = _file;
        if (f == null || f.scheme != 'file') {
          await _saveAs();
          return;
        }
        controller.commitTextEdit();
        await DocumentStore.writeAtomic(
            File(f.toFilePath()), encodeDocument(_snapshot()));
        _markSaved(f);
      });

  Future<void> saveAs() => _guard(_saveAs);

  Future<void> _saveAs() async {
    controller.commitTextEdit();
    final bytes = Uint8List.fromList(utf8.encode(encodeDocument(_snapshot())));
    final picked = await FilePicker.saveFile(
      dialogTitle: 'Lưu bảng',
      fileName: _suggestedName('noteti'),
      initialDirectory: await _initialDirectory(),
      bytes: bytes,
      mimeType: 'application/json',
      windowsOptions: const WindowsOptions(saveExtensions: extensions),
    );
    if (picked == null) return;
    final uri = await DocumentStore.ensureExtension(picked, extensions);
    _rememberDirectory(uri);
    _markSaved(uri);
  }

  /// Xuất PNG trang đang chọn: cả khung trang, hoặc chỉ vùng có nét.
  Future<void> exportPng(ExportArea area) => _guard(() async {
        controller.commitTextEdit();
        final page = controller.activePageIndex;
        final png = await PngExporter.export(
          elements: controller.elements,
          palette: settings.theme.board,
          background: settings.background,
          showIndices: settings.showIndices,
          area: area,
        );
        if (png == null) {
          notify('Trang ${page + 1} đang trống — chưa có gì để xuất.');
          return;
        }
        final suffix = controller.pageCount > 1 ? '-trang-${page + 1}' : '';
        // Hộp thoại LƯU (IFileSaveDialog) của Windows: lọc *.png, tự thêm
        // đuôi .png khi gõ tên không đuôi. (allowedExtensions / type của
        // saveFile đã bị file_picker 13 bỏ — thay bằng saveExtensions.)
        final picked = await FilePicker.saveFile(
          dialogTitle: 'Xuất ảnh PNG',
          fileName: _suggestedName('png', suffix: suffix),
          initialDirectory: await _initialDirectory(),
          bytes: png,
          mimeType: 'image/png',
          windowsOptions: const WindowsOptions(saveExtensions: _pngExtensions),
        );
        if (picked == null) return;
        // Lưới an toàn: tên vẫn thiếu đuôi (vd gõ "bai.v2") → đổi thành .png.
        final uri = await DocumentStore.ensureExtension(picked, _pngExtensions);
        _rememberDirectory(uri);
        notify('Đã xuất "${uri.pathSegments.last}".');
      });

  static const List<String> _pngExtensions = <String>['png'];

  // ------------------------------------------------------ Ảnh

  /// Ctrl+V: dán ảnh trong clipboard vào giữa vùng đang nhìn của trang
  /// hiện tại.
  Future<void> pasteImage() => _guard(() async {
        final bytes = await ImageImporter.readClipboard();
        if (bytes == null) {
          notify('Clipboard chưa có ảnh — chụp màn hình bằng Win+Shift+S '
              'rồi bấm Ctrl+V.');
          return;
        }
        await _insertImageBytes(bytes, 'ảnh trong clipboard');
      });

  /// File → Chèn ảnh…: chọn file .png / .jpg / .jpeg / .webp.
  Future<void> insertImageFile() => _guard(() async {
        final picked = await FilePicker.pickFile(
          dialogTitle: 'Chèn ảnh',
          type: FileType.custom,
          allowedExtensions: ImageImporter.extensions,
        );
        if (picked == null) return;
        await _insertImageBytes(await picked.readAsBytes(), '"${picked.name}"');
      });

  Future<void> _insertImageBytes(Uint8List bytes, String what) async {
    final PreparedImage prepared;
    try {
      prepared = await ImageImporter.prepare(bytes);
    } on FormatException {
      notify('Không đọc được $what — chỉ hỗ trợ PNG, JPEG, WebP.', error: true);
      return;
    }
    controller.commitTextEdit();
    controller.overview = false;
    final page = controller.activePageIndex;
    final center = _visibleCenterOf(page);
    final box = placeImage(
      pixelWidth: prepared.width.toDouble(),
      pixelHeight: prepared.height.toDouble(),
      pageWidth: PageLayout.pageWidth,
      pageHeight: PageLayout.pageHeight,
      centerX: center.dx,
      centerY: center.dy,
    );
    final id = ImageElement.newImageId();
    ImageDecodeCache.put(id, prepared.image);
    controller.insertImage(ImageElement(
      imageId: id,
      bytes: prepared.bytes,
      x: box.x,
      y: box.y,
      width: box.width,
      height: box.height,
    ));
  }

  /// Tâm phần trang [page] đang hiện trên màn hình (tọa độ trang); trang
  /// khuất hẳn → tâm trang.
  Offset _visibleCenterOf(int page) {
    final cam = controller.camera;
    final pageRect = PageLayout.pageRect(page);
    final visible = cam.viewport.isEmpty
        ? Rect.zero
        : cam.visibleWorld(cam.viewport).intersect(pageRect);
    final center = visible.width > 0 && visible.height > 0
        ? visible.center
        : pageRect.center;
    return center - PageLayout.origin(page);
  }

  // ------------------------------------------------------ Trang

  /// Xóa trang [index] (không hoàn tác được) — hỏi trước nếu trang có nét.
  Future<void> deletePage(int index) async {
    if (controller.pageCount < 2 || index >= controller.pageCount) return;
    if (!controller.pages[index].isEmpty &&
        !await confirm('Xóa trang ${index + 1}? Nội dung trên trang sẽ mất '
            'và không thể hoàn tác.')) {
      return;
    }
    controller.deletePage(index);
  }

  Future<void> deleteActivePage() => deletePage(controller.activePageIndex);

  // ------------------------------------------------------ Nội bộ

  NotetiDocument _snapshot({Map<String, Object?>? session}) {
    return NotetiDocument(
      pages: [
        for (final p in controller.pages)
          PageDocument(id: p.id, elements: List.of(p.elements)),
      ],
      activePage: controller.activePageIndex,
      themeId: settings.theme.id,
      background: settings.background,
      showIndices: settings.showIndices,
      session: session,
    );
  }

  void _apply(NotetiDocument doc) {
    _applying = true;
    try {
      controller.loadPages(doc.pages, activePage: doc.activePage);
      controller.camera.showPage(controller.activePageIndex);
      final themeId = doc.themeId;
      if (themeId != null) settings.theme = NotetiThemes.byId(themeId);
      final bg = doc.background;
      if (bg != null) settings.background = bg;
      final idx = doc.showIndices;
      if (idx != null && idx != settings.showIndices) settings.toggleIndices();
    } finally {
      _applying = false;
    }
  }

  void _markSaved(Uri uri) {
    _file = uri;
    _dirty = false;
    notifyListeners();
    _scheduleAutosave();
    notify('Đã lưu "${uri.pathSegments.last}".');
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty || controller.pages.every((p) => p.isEmpty)) return true;
    return confirm('Bảng hiện tại có thay đổi chưa lưu. '
        'Bỏ các thay đổi đó và tiếp tục?');
  }

  /// Thư mục lưu / xuất thành công gần nhất (trong phiên).
  String? _lastDirectory;

  /// Thư mục mở sẵn trong hộp thoại Lưu: lần lưu / xuất trước → thư mục của
  /// file đang mở → Downloads (xem [DocumentStore.defaultSaveDirectory]).
  Future<String?> _initialDirectory() async {
    final last = _lastDirectory;
    if (last != null && await Directory(last).exists()) return last;
    final f = _file;
    if (f != null && f.scheme == 'file') {
      final dir = File(f.toFilePath()).parent;
      if (await dir.exists()) return dir.path;
    }
    return DocumentStore.defaultSaveDirectory();
  }

  void _rememberDirectory(Uri uri) {
    if (uri.scheme == 'file') {
      _lastDirectory = File(uri.toFilePath()).parent.path;
    }
  }

  String _suggestedName(String ext, {String suffix = ''}) {
    final f = _file;
    if (f != null) {
      final name = f.pathSegments.last;
      final dot = name.lastIndexOf('.');
      return '${dot > 0 ? name.substring(0, dot) : name}$suffix.$ext';
    }
    return 'bang-noteti$suffix.$ext';
  }

  /// Chạy 1 lệnh File: chặn bấm chồng lệnh, bắt mọi lỗi → thông báo gọn.
  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } catch (e) {
      if (DocumentStore.isAccessDenied(e)) {
        notify(
            'Windows không cho noteti ghi vào thư mục này (có thể do '
            '"Controlled folder access" của Windows Security). Hãy chọn thư '
            'mục khác như Downloads, hoặc cho phép noteti trong Windows '
            'Security → Ransomware protection.',
            error: true);
      } else {
        notify('Thao tác file thất bại: $e', error: true);
      }
    } finally {
      _busy = false;
    }
  }
}
