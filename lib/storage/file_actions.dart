import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../canvas/drawing_controller.dart';
import '../ui/app_settings.dart';
import '../ui/theme/themes.dart';
import 'document_codec.dart';
import 'document_store.dart';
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
    controller.camera.addListener(_scheduleAutosave);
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
      notify('Bản nháp lần trước bị hỏng nên đã được cất sang '
          '"${DocumentStore.corruptName}".', error: true);
    }
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    controller.revision.removeListener(_onContentChanged);
    controller.camera.removeListener(_scheduleAutosave);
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
        controller.loadElements(const []);
        controller.camera.setView(Offset.zero, 1);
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
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Lưu bảng',
      fileName: _suggestedName('noteti'),
      bytes: bytes,
      mimeType: 'application/json',
      windowsOptions: const WindowsOptions(saveExtensions: extensions),
    );
    if (uri == null) return;
    _markSaved(uri);
  }

  /// Xuất PNG: toàn bộ nội dung hoặc đúng vùng đang nhìn.
  Future<void> exportPng(ExportArea area) => _guard(() async {
        controller.commitTextEdit();
        final png = await PngExporter.export(
          elements: controller.elements,
          camera: controller.camera,
          palette: settings.theme.board,
          background: settings.background,
          showIndices: settings.showIndices,
          area: area,
        );
        if (png == null) {
          notify('Bảng đang trống — chưa có gì để xuất.');
          return;
        }
        final uri = await FilePicker.saveFile(
          dialogTitle: 'Xuất ảnh PNG',
          fileName: _suggestedName('png'),
          bytes: png,
          mimeType: 'image/png',
          windowsOptions: const WindowsOptions(saveExtensions: <String>['png']),
        );
        if (uri != null) notify('Đã xuất "${uri.pathSegments.last}".');
      });

  // ------------------------------------------------------ Nội bộ

  NotetiDocument _snapshot({Map<String, Object?>? session}) {
    final cam = controller.camera;
    return NotetiDocument(
      elements: List.of(controller.elements),
      themeId: settings.theme.id,
      background: settings.background,
      showIndices: settings.showIndices,
      cameraX: cam.offset.dx,
      cameraY: cam.offset.dy,
      cameraScale: cam.scale,
      session: session,
    );
  }

  void _apply(NotetiDocument doc) {
    _applying = true;
    try {
      controller.loadElements(doc.elements);
      controller.camera
          .setView(Offset(doc.cameraX, doc.cameraY), doc.cameraScale);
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
    if (!_dirty || controller.elements.isEmpty) return true;
    return confirm('Bảng hiện tại có thay đổi chưa lưu. '
        'Bỏ các thay đổi đó và tiếp tục?');
  }

  String _suggestedName(String ext) {
    final f = _file;
    if (f != null) {
      final name = f.pathSegments.last;
      final dot = name.lastIndexOf('.');
      return '${dot > 0 ? name.substring(0, dot) : name}.$ext';
    }
    return 'bang-noteti.$ext';
  }

  /// Chạy 1 lệnh File: chặn bấm chồng lệnh, bắt mọi lỗi → thông báo gọn.
  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } catch (e) {
      notify('Thao tác file thất bại: $e', error: true);
    } finally {
      _busy = false;
    }
  }
}
