// TODO(material_ui): Flutter 3.50 deprecate material.dart — chuyển sang
// package:material_ui khi mở rộng nền tảng.
// ignore_for_file: deprecated_member_use
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';

import 'canvas/character_assets.dart';
import 'canvas/drawing_controller.dart';
import 'models/character_element.dart';
import 'storage/file_actions.dart';
import 'ui/algebra/algebra_actions.dart';
import 'ui/app_settings.dart';
import 'ui/board_viewport.dart';
import 'ui/classic/classic_frame.dart';
import 'ui/floating_shell.dart';
import 'ui/theme/noteti_theme.dart';

void main() => runApp(const NotetiApp());

class NotetiApp extends StatefulWidget {
  const NotetiApp({super.key, this.initialTheme});

  /// Theme lúc mở app (mặc định Pastel Retro).
  final NotetiThemeData? initialTheme;

  @override
  State<NotetiApp> createState() => _NotetiAppState();
}

class _NotetiAppState extends State<NotetiApp> {
  late final AppSettings _settings = AppSettings(theme: widget.initialTheme);

  /// [ThemeData] dựng 1 lần cho mỗi theme.
  final Map<String, ThemeData> _materialThemes = <String, ThemeData>{};

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) {
        final theme = _settings.theme;
        return MaterialApp(
          title: 'noteti',
          debugShowCheckedModeBanner: false,
          theme: _materialThemes.putIfAbsent(theme.id, theme.toMaterialTheme),
          // Đổi theme có thể đổi cả bố cục → chuyển tức thì, không nội suy.
          themeAnimationDuration: Duration.zero,
          home: BoardScreen(settings: _settings),
        );
      },
    );
  }
}

class BoardScreen extends StatefulWidget {
  const BoardScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  final DrawingController _controller = DrawingController();
  final FocusNode _boardFocus = FocusNode(debugLabel: 'board');
  late NotetiThemeData _theme = widget.settings.theme;
  late final FileActions _files =
      FileActions(controller: _controller, settings: widget.settings);
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _controller.textEdit.addListener(_onTextEditChanged);
    // Bấm đúp đồ thị hàm số → hộp thoại sửa.
    _controller.onEditAlgebra = _editAlgebra;
    widget.settings.addListener(_onSettingsChanged);
    // Ảnh PNG nhân vật vẽ tay: nạp sẵn để chèn vào là hiện ngay.
    CharacterAssets.instance.preload();
    _files
      ..confirm = _confirm
      ..notify = _notify
      ..init();
    // Đóng app / chuyển nền (Android) → ghi bản nháp ngay, không chờ debounce.
    _lifecycle = AppLifecycleListener(
      onExitRequested: () async {
        _controller.commitTextEdit();
        await _files.flushAutosave();
        return AppExitResponse.exit;
      },
      onHide: _files.flushAutosave,
    );
  }

  Future<void> _editAlgebra(int index) async {
    final e = _controller.elements[index];
    if (e is CharacterElement) {
      // Bấm đúp nhân vật → mở bảng Nhân vật ở chế độ sửa.
      _files.characterStudio.openEdit(index, e.spec);
      return;
    }
    await editAlgebraElement(context, _controller, index);
    _refocusBoard();
  }

  Future<bool> _confirm(String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tiếp tục'),
          ),
        ],
      ),
    );
    _refocusBoard();
    return ok ?? false;
  }

  void _notify(String message, {bool error = false}) {
    if (!mounted) return;
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? scheme.error : null,
        duration: Duration(seconds: error ? 6 : 2),
      ));
    _refocusBoard();
  }

  /// Gõ chữ xong → trả focus về bảng để phím tắt hoạt động lại.
  void _onTextEditChanged() {
    if (_controller.textEdit.value == null) _boardFocus.requestFocus();
  }

  /// Đổi theme dựng lại bố cục → bảng có thể mất focus.
  void _onSettingsChanged() {
    final theme = widget.settings.theme;
    if (identical(theme, _theme)) return;
    _theme = theme;
    _refocusBoard();
  }

  /// Sau thao tác menu (menu giữ focus khi mở) → trả focus về bảng.
  void _refocusBoard() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_controller.isEditingText) _boardFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _files.dispose();
    widget.settings.removeListener(_onSettingsChanged);
    _controller.textEdit.removeListener(_onTextEditChanged);
    _controller.dispose();
    _boardFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    final theme = settings.theme;
    final viewport = BoardViewport(
      controller: _controller,
      settings: settings,
      files: _files,
      focusNode: _boardFocus,
      theme: theme,
    );

    return Scaffold(
      backgroundColor: theme.layout == NotetiLayout.floating
          ? theme.board.desk
          : theme.frame,
      body: switch (theme.layout) {
        NotetiLayout.floating => FloatingShell(
            controller: _controller,
            settings: settings,
            files: _files,
            viewport: viewport,
          ),
        NotetiLayout.classicFrame => ClassicFrame(
            controller: _controller,
            settings: settings,
            files: _files,
            viewport: viewport,
            onMenuAction: _refocusBoard,
          ),
      },
    );
  }
}
